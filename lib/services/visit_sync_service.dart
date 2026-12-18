import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/visit.dart';
import 'visit_storage.dart';
import 'visit_sync_client.dart';

/// Exponential backoff configuration for failed visit syncs.
class RetryPolicy {
  const RetryPolicy({
    this.maxAutoRetries = 3,
    this.baseDelay = const Duration(seconds: 2),
    this.maxDelay = const Duration(seconds: 16),
  });

  final int maxAutoRetries;
  final Duration baseDelay;
  final Duration maxDelay;

  /// Returns the delay before [retryNumber] (1-based).
  Duration delayForRetry(int retryNumber) {
    if (retryNumber <= 1) {
      return baseDelay <= maxDelay ? baseDelay : maxDelay;
    }
    final multiplier = 1 << min(retryNumber - 1, 20);
    final rawMs = baseDelay.inMilliseconds * multiplier;
    return Duration(milliseconds: min(rawMs, maxDelay.inMilliseconds));
  }
}

/// Manages local persistence, sync state, and exponential-backoff retries for visits.
class VisitController extends ChangeNotifier {
  VisitController({
    required this._storage,
    required this._syncClient,
    this._retryPolicy = const RetryPolicy(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final VisitStorage _storage;
  final VisitSyncClient _syncClient;
  final RetryPolicy _retryPolicy;
  final DateTime Function() _now;

  final List<Visit> _visits = [];
  final Set<String> _inFlightIds = {};
  final Map<String, Timer> _retryTimers = {};
  final Map<String, int> _autoRetriesUsed = {};

  Future<void> _persistQueue = Future<void>.value();
  bool _initialized = false;
  bool _disposed = false;
  int _idSequence = 0;

  bool get isInitialized => _initialized;
  VisitSyncClient get syncClient => _syncClient;
  RetryPolicy get retryPolicy => _retryPolicy;

  List<Visit> get allVisits => List.unmodifiable(_visits);

  List<Visit> get todaysVisits {
    final today = _now();
    final filtered = _visits.where((v) => v.isSameDay(today)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(filtered);
  }

  int get pendingOrFailedCount => todaysVisits
      .where((v) => v.syncStatus == SyncStatus.pending || v.syncStatus == SyncStatus.failed)
      .length;

  int get syncedCount =>
      todaysVisits.where((v) => v.syncStatus == SyncStatus.synced).length;

  /// Loads saved visits from local storage and resumes syncing any unsynced visits.
  Future<void> initialize() async {
    final loaded = await _storage.loadVisits();
    if (_disposed) return;

    _visits
      ..clear()
      ..addAll(loaded);
    _initialized = true;
    _notify();

    await syncUnsyncedVisits();
  }

  /// Saves a new visit locally and starts syncing it immediately.
  Future<Visit> logVisit({
    required String shopName,
    required VisitOutcome outcome,
    String note = '',
    String? photoPath,
  }) async {
    final createdAt = _now();
    final visit = Visit(
      id: generateVisitId(createdAt),
      shopName: shopName.trim(),
      outcome: outcome,
      note: note.trim(),
      photoPath: photoPath,
      createdAt: createdAt,
      syncStatus: SyncStatus.pending,
    );

    _visits.insert(0, visit);
    await _persist();
    _notify();

    unawaited(syncVisit(visit.id));
    return visit;
  }

  String generateVisitId([DateTime? timestamp]) {
    final ts = (timestamp ?? _now()).microsecondsSinceEpoch;
    _idSequence += 1;
    return 'visit_${ts}_$_idSequence';
  }

  /// Retries all visits that are currently pending or failed.
  Future<void> syncUnsyncedVisits({bool resetRetryBudget = false}) async {
    final targets = _visits
        .where((v) =>
            v.syncStatus == SyncStatus.pending || v.syncStatus == SyncStatus.failed)
        .map((v) => v.id)
        .toList();

    for (final id in targets) {
      if (resetRetryBudget) {
        _autoRetriesUsed[id] = 0;
      }
      unawaited(syncVisit(id));
    }
  }

  /// Manually retries a single failed or pending visit immediately.
  Future<void> retryVisit(String visitId) {
    _autoRetriesUsed[visitId] = 0;
    return syncVisit(visitId);
  }

  /// Attempts to upload [visitId] to the sync client and schedules retries on failure.
  Future<void> syncVisit(String visitId) async {
    if (_disposed || _inFlightIds.contains(visitId)) {
      return;
    }

    final initialIndex = _indexOf(visitId);
    if (initialIndex == -1) return;

    final current = _visits[initialIndex];
    if (current.syncStatus == SyncStatus.synced) return;

    _retryTimers.remove(visitId)?.cancel();
    _inFlightIds.add(visitId);

    _replaceAt(
      initialIndex,
      current.copyWith(
        syncStatus: SyncStatus.syncing,
        clearNextRetryAt: true,
      ),
    );
    _notify();

    try {
      final receipt = await _syncClient.uploadVisit(_visits[_indexOf(visitId)]);
      if (_disposed) return;

      final idx = _indexOf(visitId);
      if (idx != -1) {
        _autoRetriesUsed.remove(visitId);
        _replaceAt(
          idx,
          _visits[idx].copyWith(
            syncStatus: SyncStatus.synced,
            syncAttempts: _visits[idx].syncAttempts + 1,
            syncedAt: receipt.syncedAt,
            remoteId: receipt.remoteId,
            clearLastError: true,
            clearNextRetryAt: true,
          ),
        );
        await _persist();
        _notify();
      }
    } catch (error) {
      if (_disposed) return;

      final idx = _indexOf(visitId);
      if (idx != -1) {
        final retriesUsed = _autoRetriesUsed[visitId] ?? 0;
        final canAutoRetry = retriesUsed < _retryPolicy.maxAutoRetries;
        DateTime? nextRetryAt;

        if (canAutoRetry) {
          final nextRetryNumber = retriesUsed + 1;
          _autoRetriesUsed[visitId] = nextRetryNumber;
          final delay = _retryPolicy.delayForRetry(nextRetryNumber);
          nextRetryAt = _now().add(delay);
          _scheduleRetry(visitId, delay);
        }

        _replaceAt(
          idx,
          _visits[idx].copyWith(
            syncStatus: SyncStatus.failed,
            syncAttempts: _visits[idx].syncAttempts + 1,
            lastError: error.toString(),
            nextRetryAt: nextRetryAt,
            clearNextRetryAt: !canAutoRetry,
          ),
        );
        await _persist();
        _notify();
      }
    } finally {
      _inFlightIds.remove(visitId);
    }
  }

  void _scheduleRetry(String visitId, Duration delay) {
    _retryTimers.remove(visitId)?.cancel();
    if (_disposed) return;

    _retryTimers[visitId] = Timer(delay, () {
      _retryTimers.remove(visitId);
      if (!_disposed) {
        unawaited(syncVisit(visitId));
      }
    });
  }

  int _indexOf(String visitId) => _visits.indexWhere((v) => v.id == visitId);

  void _replaceAt(int index, Visit updated) {
    _visits[index] = updated;
  }

  Future<void> _persist() {
    final snapshot = List<Visit>.unmodifiable(_visits);
    _persistQueue = _persistQueue.then((_) => _storage.saveVisits(snapshot));
    return _persistQueue;
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _retryTimers.values) {
      timer.cancel();
    }
    _retryTimers.clear();
    super.dispose();
  }
}
