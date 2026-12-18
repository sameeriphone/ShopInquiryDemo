import '../models/visit.dart';

/// Server acknowledgment returned when a visit sync succeeds.
class SyncReceipt {
  const SyncReceipt({
    required this.remoteId,
    required this.syncedAt,
  });

  final String remoteId;
  final DateTime syncedAt;
}

/// Error raised when a visit upload fails.
class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Contract for syncing a visit to a remote API or local stub.
abstract class VisitSyncClient {
  Future<SyncReceipt> uploadVisit(Visit visit);
}

/// Network simulation modes for the local stub endpoint.
enum StubNetworkMode {
  online('Online', 'Local stub accepting uploads'),
  flaky('Flaky', 'Fails first attempt, succeeds on retry'),
  offline('Offline', 'Simulates unreachable endpoint');

  const StubNetworkMode(this.label, this.description);

  final String label;
  final String description;
}

/// Local stub endpoint mimicking an HTTP API with configurable failure modes.
class StubVisitSyncClient implements VisitSyncClient {
  StubVisitSyncClient({
    this.latency = const Duration(milliseconds: 550),
    this.mode = StubNetworkMode.online,
  });

  final Duration latency;
  StubNetworkMode mode;
  final Map<String, int> _attemptsByVisitId = {};

  StubNetworkMode cycleMode() {
    final nextIndex = (mode.index + 1) % StubNetworkMode.values.length;
    mode = StubNetworkMode.values[nextIndex];
    return mode;
  }

  @override
  Future<SyncReceipt> uploadVisit(Visit visit) async {
    await Future<void>.delayed(latency);

    final attempt = (_attemptsByVisitId[visit.id] ?? 0) + 1;
    _attemptsByVisitId[visit.id] = attempt;

    switch (mode) {
      case StubNetworkMode.offline:
        throw const SyncException('Network unavailable (stub offline)');
      case StubNetworkMode.flaky:
        if (attempt.isOdd) {
          throw const SyncException('503 Temporary server timeout (stub)');
        }
      case StubNetworkMode.online:
        break;
    }

    return SyncReceipt(
      remoteId: 'srv_${visit.id}',
      syncedAt: DateTime.now(),
    );
  }
}
