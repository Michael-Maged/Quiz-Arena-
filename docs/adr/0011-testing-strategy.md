# 0011 – How Part 4 is tested without a phone or the internet

- **Status:** Accepted
- **Part:** 4 · every PR
- **Requirement:** unit, widget and integration tests; a test scoreboard

## Context

Part 4's code talks to SQLite (encrypted on the phone), Firestore, the network and the app
lifecycle. Tests must be fast, run on any laptop (`flutter test`), never need the internet, and
cover the tricky cases (duplicates, failures, year boundaries).

## Decision

Every dependency is **injected**, so tests swap it for a local version:

| Real (app) | In tests | Why it works |
|-----------|----------|--------------|
| SQLCipher `databaseFactory`, file on the phone | `sqflite_common_ffi`'s `databaseFactoryFfi` + `inMemoryDatabasePath` | `AppDatabase` takes a factory and a path (ADR 0002). Real SQLite, real SQL, real foreign keys. |
| `flutter_secure_storage` | `_MemorySecretStore` (a map) | `DbKeyStore` takes a `SecretStore`. |
| Firestore | `fake_cloud_firestore` | Supports transactions, queries, `count()`. |
| `FirestoreScoreUploader` | `_ScriptedUploader` (succeed / fail / already counted on demand, optional gate to hold an upload) | `SyncService` takes a `ScoreUploader`. |
| `connectivity_plus` stream | a `StreamController` | `ConnectivityWatcher` takes the stream. |
| App lifecycle | `tester.binding.handleAppLifecycleStateChanged(...)` | `AppLifecycleListener` reacts to it. |
| Firebase Auth | `FakeAuthRepository` (signed in as `fake-uid` / `Tester`) | the shared contract. |
| Leaderboard / history data | `_MemoryLeaderboard`, `FakeMatchHistoryRepository` | the repository interfaces. |
| Clock | `clock: () => DateTime(2026, 12, 4)` | the view-model takes a clock. |
| Part 2/3 tables (not merged yet) | copies of their schema from their plans | registered on the test database. |

## The tests (83 in total, all passing)

| File | Type | What it checks |
|------|------|----------------|
| `test/core/database/app_database_test.dart` | Unit | Tables and indexes are created; foreign keys enforced and cascade; duplicate registration ignored; registering after open throws; parallel callers get one database; close + reopen; upgrade runs migrations and creates new tables (real file). |
| `test/core/database/encryption_test.dart` | Unit + widget | Key is 32 bytes and stored; same key on the next launch; parallel callers never make two keys; the password is asked on every open; `close()` waits for a running query; the lifecycle guard closes on pause and the next query reopens. |
| `test/features/sync/week_id_test.dart` | Unit | 9 dates: normal week, 1 Jan in week 1, 2026's week 53, 1 Jan in last year's week, 30 Dec in next year's week 1, Sunday night vs Monday. |
| `test/features/sync/score_uploader_test.dart` | Unit | New score counted with marker; **same match twice counted once**; totals add up; **best weekly 300→200 stays 300, 300→500 becomes 500**; each week separate. |
| `test/features/sync/sync_service_test.dart` | Unit | Success deletes; oldest first; **failure keeps the row, +1 attempt, stops**; retried next time; already counted deletes without counting; **one sync at a time** and a score queued meanwhile is uploaded; no uploader → scores wait; **end to end with Firestore: a retried upload counted once**; submitter: same match twice → one row, week of play, only solo/daily, no player, guests skipped. |
| `test/features/sync/connectivity_watcher_test.dart` | Unit | Sync only on offline → online; plugin errors ignored. |
| `test/features/leaderboard/leaderboard_test.dart` | Unit + widget | Firestore repo: order, limit, weekly board, rank by count. View-model: **own row highlighted**, **pinned when outside top 50**, no score → no pin, weekly uses the current ISO week, error. Tab: rows + highlight in **light and dark**, toggle, pinned row, empty message. |
| `test/features/history/history_test.dart` | Unit + widget | Repository: newest first with sums, only own and non-pass-and-play, limit, **accuracy by category**, names fallback, played days, empty without Part 3's tables. View-model: trend order, no player. Tab: **both charts in light and dark**, side by side on tablet, tap opens results. |
| `test/features/arena/arena_screen_test.dart` | Widget | Default tab; every `?tab=` value; unknown value; phone TabBar; tablet NavigationRail in both themes; **rotation keeps the tab**; a new `?tab=` switches; Home button. |
| `test/app_smoke_test.dart` | Widget | The whole app starts with every part's providers and opens the real Arena screen. |
| `test/core/models_test.dart` | Unit | Shared models round-trip; which modes count for the leaderboard. |

Conventions: Arrange / Act / Assert with blank lines between, one behaviour per test, test names
say the expected behaviour ("the same match uploaded twice is counted once").

### Still to do

- **Integration test** (`integration_test/solo_game_test.dart`): start a solo game → answer all
  questions → the match is in `matches` and in `pending_scores`. It needs Part 3's game screen;
  it will run with `FakeTriviaRepository` and no network.
- **Rules tests** with the Firestore emulator (needs Java).

## Consequences

- `flutter test` runs everything in a few seconds on any laptop, offline.
- Bugs found by tests while building: `fake_cloud_firestore` didn't apply `FieldValue.increment`
  in a transaction merge (we compute totals from the reads instead, ADR 0006), and the start-up
  sync notified listeners during the first build (now started with `Future.microtask`, ADR 0005).
- Fakes can differ from the real services, so the demo on a real phone remains the final check.
