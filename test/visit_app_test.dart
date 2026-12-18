import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopapp_demo/main.dart';
import 'package:shopapp_demo/models/visit.dart';
import 'package:shopapp_demo/services/visit_storage.dart';
import 'package:shopapp_demo/services/visit_sync_client.dart';
import 'package:shopapp_demo/services/visit_sync_service.dart';
import 'package:shopapp_demo/widgets/visit_card.dart';
import 'package:shopapp_demo/widgets/visit_photo_image.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('logs a visit on form screen, displays it on Today\'s Visits, and survives restart',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();

    final controller1 = VisitController(
      storage: SharedPreferencesVisitStorage(preferences: prefs),
      syncClient: StubVisitSyncClient(latency: const Duration(milliseconds: 10)),
    );

    await tester.pumpWidget(ShopVisitsApp(controller: controller1));
    await tester.pumpAndSettle();

    expect(find.text("Today's Visits"), findsOneWidget);
    expect(find.text('No visits logged today'), findsOneWidget);

    // Navigate to Log Visit screen.
    await tester.tap(find.byKey(const Key('log_visit_fab')));
    await tester.pumpAndSettle();

    // Validate required shop name.
    await tester.tap(find.byKey(const Key('save_visit_button')));
    await tester.pump();
    expect(find.text('Please enter the shop name'), findsOneWidget);

    // Fill out form and save.
    await tester.enterText(find.byKey(const Key('shop_name_field')), 'Green Valley Mart');
    await tester.tap(find.byKey(const Key('outcome_interested')));
    await tester.enterText(
      find.byKey(const Key('visit_note_field')),
      'Requested sample pack next Tuesday',
    );
    await tester.ensureVisible(find.byKey(const Key('save_visit_button')));
    await tester.tap(find.byKey(const Key('save_visit_button')));
    await tester.pumpAndSettle();

    // Back on Today's Visits, verify visit details & synced badge.
    expect(find.text('Green Valley Mart'), findsOneWidget);
    expect(find.text('Interested'), findsOneWidget);
    expect(find.text('Requested sample pack next Tuesday'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(VisitCard), matching: find.text('Synced')),
      findsOneWidget,
    );

    // Dispose old widget tree & controller, then simulate full app restart with same storage.
    await tester.pumpWidget(const SizedBox.shrink());
    controller1.dispose();

    final controller2 = VisitController(
      storage: SharedPreferencesVisitStorage(preferences: prefs),
      syncClient: StubVisitSyncClient(latency: const Duration(milliseconds: 10)),
    );
    await tester.pumpWidget(ShopVisitsApp(controller: controller2));
    await tester.pumpAndSettle();

    expect(find.text('Green Valley Mart'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(VisitCard), matching: find.text('Synced')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    controller2.dispose();
  });

  testWidgets('shows failed sync state when offline and retries successfully when back online',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final stubClient = StubVisitSyncClient(
      latency: const Duration(milliseconds: 10),
      mode: StubNetworkMode.offline,
    );

    final controller = VisitController(
      storage: SharedPreferencesVisitStorage(preferences: prefs),
      syncClient: stubClient,
      retryPolicy: const RetryPolicy(
        maxAutoRetries: 0,
        baseDelay: Duration(seconds: 1),
      ),
    );

    await tester.pumpWidget(ShopVisitsApp(controller: controller));
    await tester.pumpAndSettle();

    // Log a visit while offline.
    await tester.tap(find.byKey(const Key('log_visit_fab')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('shop_name_field')), 'Metro Corner Shop');
    await tester.ensureVisible(find.byKey(const Key('save_visit_button')));
    await tester.tap(find.byKey(const Key('save_visit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Metro Corner Shop'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('Sync failed'), findsOneWidget);

    // Switch stub back to online and tap Retry.
    stubClient.mode = StubNetworkMode.online;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(VisitCard), matching: find.text('Synced')),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('renders shop front photo thumbnail when photoPath is present', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesVisitStorage(preferences: prefs);
    await storage.saveVisits([
      Visit(
        id: 'v_photo',
        shopName: 'Sunrise Market',
        outcome: VisitOutcome.orderPlaced,
        note: 'Display setup',
        photoPath: '/tmp/nonexistent_shop_front.jpg',
        createdAt: DateTime.now(),
        syncStatus: SyncStatus.synced,
      ),
    ]);

    final controller = VisitController(
      storage: storage,
      syncClient: StubVisitSyncClient(latency: const Duration(milliseconds: 5)),
    );

    await tester.pumpWidget(ShopVisitsApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Sunrise Market'), findsOneWidget);
    expect(find.byType(VisitPhotoImage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
