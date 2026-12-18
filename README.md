# ShopInquiryDemo — Shop Visits App

A lightweight Flutter app for field reps to log daily shop visits offline-first, persist them on the device across restarts, and track sync status with automatic exponential-backoff retry and manual retry.

## Screen Recording

[Watch / view the screen recording (`docs/demo.gif`)](docs/demo.gif)

![Shop Visits App Demo](docs/demo.gif)

*Walkthrough shown above: logging a visit while online (`Syncing...` -> `Synced`), switching the stub endpoint to `Offline`, logging a second visit (`Sync failed` with retry), restarting the app (persisted visits restored), and auto-syncing once back online.*

## Features

- **Today's Visits screen** (`lib/screens/today_visits_screen.dart`):
  - Lists all visits logged for today with summary metrics (`Total`, `Synced`, `Unsynced`).
  - Displays shop name, outcome badge (`Order Placed`, `Interested`, `Follow-up`, `Not Interested`, `Shop Closed`), note, timestamp, optional shop-front thumbnail, and per-visit sync status (`Pending`, `Syncing...`, `Synced`, `Sync failed` + `Retry`).
  - Includes a tappable network mode pill (`Online` / `Flaky` / `Offline`) for testing failure and retry behavior against the local stub endpoint.
- **Log Visit form** (`lib/screens/log_visit_screen.dart`):
  - Captures required shop name, outcome chip, optional note, and an optional **shop-front photo** (camera or gallery, persisted into app documents storage via `PhotoStorage`).
- **On-device persistence** (`lib/services/visit_storage.dart`):
  - Saves visits in `SharedPreferences` (`shop_visits_v1`) so all visits and sync states survive app restarts. Interrupted `syncing` records recover to `pending` on startup and resume syncing.
- **Sync & retry logic** (`lib/services/visit_sync_service.dart`, `lib/services/visit_sync_client.dart`):
  - `StubVisitSyncClient` simulates a remote endpoint locally.
  - `VisitController` deduplicates concurrent syncs, applies `RetryPolicy` exponential backoff on failures, persists retry metadata, and supports per-visit `Retry` and `Retry all`.

## Running & Testing

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Tests live in:
- `test/sync_service_test.dart` — unit tests for exponential backoff, automatic retry recovery, max-retry exhaustion, manual retry, restart recovery, and concurrent sync deduplication.
- `test/visit_app_test.dart` — widget tests covering form validation, logging a visit, persistence across widget/controller restarts, offline failure + retry flow, and shop-front photo rendering.
