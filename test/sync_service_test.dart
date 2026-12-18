import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_demo/models/visit.dart';
import 'package:shopapp_demo/services/visit_storage.dart';
import 'package:shopapp_demo/services/visit_sync_client.dart';
import 'package:shopapp_demo/services/visit_sync_service.dart';

class _FakeSyncClient implements VisitSyncClient {
  _FakeSyncClient({
    this.failuresBeforeSuccess = 0,
    this.alwaysFail = false,
    this.delay = Duration.zero,
  });

  int failuresBeforeSuccess;
  bool alwaysFail;
  Duration delay;
  int uploadCalls = 0;

  @override
  Future<SyncReceipt> uploadVisit(Visit visit) async {
    uploadCalls += 1;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (alwaysFail) {
      throw const SyncException('Simulated offline failure');
    }
    if (failuresBeforeSuccess > 0) {
      failuresBeforeSuccess -= 1;
      throw const SyncException('Simulated transient 503');
    }
    return SyncReceipt(
      remoteId: 'remote_${visit.id}',
      syncedAt: DateTime(2026, 12, 18, 10, 30),
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('RetryPolicy computes exponential backoff clamped to maxDelay', () {
    const policy = RetryPolicy(
      maxAutoRetries: 4,
      baseDelay: Duration(seconds: 2),
      maxDelay: Duration(seconds: 10),
    );

    expect(policy.delayForRetry(1), const Duration(seconds: 2));
    expect(policy.delayForRetry(2), const Duration(seconds: 4));
    expect(policy.delayForRetry(3), const Duration(seconds: 8));
    expect(policy.delayForRetry(4), const Duration(seconds: 10));
  });

  test('logVisit persists locally and syncs immediately when client succeeds', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesVisitStorage(preferences: prefs);
    final client = _FakeSyncClient();
    final controller = VisitController(
      storage: storage,
      syncClient: client,
      now: () => DateTime(2026, 12, 18, 9, 15),
    );
    addTearDown(controller.dispose);

    await controller.initialize();
    final saved = await controller.logVisit(
      shopName: 'Corner Mart',
      outcome: VisitOutcome.orderPlaced,
      note: 'Ordered 12 cases',
    );

    // Let async upload complete.
    await Future<void>.delayed(Duration.zero);

    expect(client.uploadCalls, 1);
    final visits = controller.todaysVisits;
    expect(visits, hasLength(1));
    expect(visits.first.id, saved.id);
    expect(visits.first.syncStatus, SyncStatus.synced);
    expect(visits.first.remoteId, 'remote_${saved.id}');

    // Verify saved to SharedPreferences across reload.
    final reloaded = await storage.loadVisits();
    expect(reloaded, hasLength(1));
    expect(reloaded.first.syncStatus, SyncStatus.synced);
    expect(reloaded.first.shopName, 'Corner Mart');
  });

  test('automatically retries failed sync with backoff until it succeeds', () {
    fakeAsync((async) {
      SharedPreferencesVisitStorage? storage;
      SharedPreferences.getInstance().then((prefs) {
        storage = SharedPreferencesVisitStorage(preferences: prefs);
      });
      async.flushMicrotasks();

      final client = _FakeSyncClient(failuresBeforeSuccess: 2);
      final controller = VisitController(
        storage: storage!,
        syncClient: client,
        retryPolicy: const RetryPolicy(
          maxAutoRetries: 3,
          baseDelay: Duration(seconds: 2),
          maxDelay: Duration(seconds: 16),
        ),
        now: () => DateTime(2026, 12, 18, 10, 0),
      );

      controller.initialize();
      async.flushMicrotasks();

      controller.logVisit(
        shopName: 'Bluebird Bakery',
        outcome: VisitOutcome.followUp,
        note: 'Owner out until noon',
      );
      async.flushMicrotasks();

      // Initial attempt failed -> scheduled retry #1 in 2s.
      expect(client.uploadCalls, 1);
      expect(controller.todaysVisits.first.syncStatus, SyncStatus.failed);
      expect(controller.todaysVisits.first.syncAttempts, 1);
      expect(controller.todaysVisits.first.nextRetryAt, isNotNull);

      // Advance 2s -> retry #1 runs and fails -> scheduled retry #2 in 4s.
      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(client.uploadCalls, 2);
      expect(controller.todaysVisits.first.syncStatus, SyncStatus.failed);
      expect(controller.todaysVisits.first.syncAttempts, 2);

      // Advance 3s -> not yet.
      async.elapse(const Duration(seconds: 3));
      expect(client.uploadCalls, 2);

      // Advance 1s (total 4s) -> retry #2 runs and succeeds!
      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(client.uploadCalls, 3);
      expect(controller.todaysVisits.first.syncStatus, SyncStatus.synced);
      expect(controller.todaysVisits.first.lastError, isNull);
      expect(controller.todaysVisits.first.nextRetryAt, isNull);

      controller.dispose();
    });
  });

  test('stops auto-retrying after maxAutoRetries and supports manual retry', () {
    fakeAsync((async) {
      SharedPreferencesVisitStorage? storage;
      SharedPreferences.getInstance().then((prefs) {
        storage = SharedPreferencesVisitStorage(preferences: prefs);
      });
      async.flushMicrotasks();

      final client = _FakeSyncClient(alwaysFail: true);
      final controller = VisitController(
        storage: storage!,
        syncClient: client,
        retryPolicy: const RetryPolicy(
          maxAutoRetries: 2,
          baseDelay: Duration(seconds: 1),
          maxDelay: Duration(seconds: 8),
        ),
        now: () => DateTime(2026, 12, 18, 11, 0),
      );

      controller.initialize();
      async.flushMicrotasks();

      controller.logVisit(
        shopName: 'Sunrise Grocers',
        outcome: VisitOutcome.interested,
      );
      async.flushMicrotasks();
      expect(client.uploadCalls, 1);

      // Retry #1 (1s) and Retry #2 (2s) both fail.
      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(client.uploadCalls, 2);

      async.elapse(const Duration(seconds: 2));
      async.flushMicrotasks();
      expect(client.uploadCalls, 3);

      // No further automatic retries should happen.
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(client.uploadCalls, 3);
      expect(controller.todaysVisits.first.syncStatus, SyncStatus.failed);
      expect(controller.todaysVisits.first.nextRetryAt, isNull);

      // Network recovers -> manual retry succeeds.
      client.alwaysFail = false;
      controller.retryVisit(controller.todaysVisits.first.id);
      async.flushMicrotasks();
      expect(client.uploadCalls, 4);
      expect(controller.todaysVisits.first.syncStatus, SyncStatus.synced);

      controller.dispose();
    });
  });

  test('recovers and syncs unsynced visits after simulated app restart', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesVisitStorage(preferences: prefs);

    // Seed storage with one yesterday visit, one failed today visit, and one interrupted syncing visit.
    await storage.saveVisits([
      Visit(
        id: 'old_visit',
        shopName: 'Yesterday Shop',
        outcome: VisitOutcome.closed,
        note: '',
        createdAt: DateTime(2026, 12, 17, 15, 0),
        syncStatus: SyncStatus.synced,
      ),
      Visit(
        id: 'failed_today',
        shopName: 'Harbor Market',
        outcome: VisitOutcome.orderPlaced,
        note: 'Left invoice',
        createdAt: DateTime(2026, 12, 18, 8, 30),
        syncStatus: SyncStatus.failed,
        syncAttempts: 2,
        lastError: 'Offline',
      ),
      Visit(
        id: 'interrupted_today',
        shopName: 'Oak Street Mini Mart',
        outcome: VisitOutcome.interested,
        note: 'Needs catalog',
        createdAt: DateTime(2026, 12, 18, 9, 45),
        syncStatus: SyncStatus.syncing,
      ),
    ]);

    final client = _FakeSyncClient();
    final restartedController = VisitController(
      storage: storage,
      syncClient: client,
      now: () => DateTime(2026, 12, 18, 12, 0),
    );
    addTearDown(restartedController.dispose);

    await restartedController.initialize();
    await Future<void>.delayed(Duration.zero);

    // Only today's 2 visits appear on Today's Visits, and both synced on restart.
    expect(restartedController.allVisits, hasLength(3));
    expect(restartedController.todaysVisits, hasLength(2));
    expect(client.uploadCalls, 2);
    expect(
      restartedController.todaysVisits.every((v) => v.syncStatus == SyncStatus.synced),
      isTrue,
    );
  });

  test('deduplicates concurrent syncVisit calls for the same visit', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesVisitStorage(preferences: prefs);
    final client = _FakeSyncClient(delay: const Duration(milliseconds: 50));
    final controller = VisitController(
      storage: storage,
      syncClient: client,
      now: () => DateTime(2026, 12, 18, 14, 0),
    );
    addTearDown(controller.dispose);

    await controller.initialize();
    final visit = await controller.logVisit(
      shopName: 'Peak Pharmacy',
      outcome: VisitOutcome.followUp,
    );

    // Immediately trigger another sync while the first is in flight.
    await Future.wait([
      controller.syncVisit(visit.id),
      controller.syncVisit(visit.id),
      Future<void>.delayed(const Duration(milliseconds: 80)),
    ]);

    expect(client.uploadCalls, 1);
    expect(controller.todaysVisits.first.syncStatus, SyncStatus.synced);
  });
}
