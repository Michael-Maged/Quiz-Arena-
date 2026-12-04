# Architecture Decision Records – Part 4

An **ADR** (Architecture Decision Record) is a short document that explains **one important
decision**: what problem we had, what we chose, why, and what it costs us.
These ADRs cover **Part 4 – Local Database, Offline Sync and Leaderboards**, and explain every
file Part 4 added or changed.

Files are numbered in the order the decisions were made. A number is never reused. If a
decision changes later, we add a new ADR that replaces the old one and mark the old one
"Superseded".

| # | Decision | Status |
|---|----------|--------|
| [0001](0001-record-architecture-decisions.md) | Record decisions as ADRs | Accepted |
| [0002](0002-shared-local-database.md) | One shared SQLite database (`AppDatabase`) that every part registers its tables on | Accepted |
| [0003](0003-database-encryption.md) | Encrypt the database with SQLCipher, key in secure storage, close it in the background | Accepted |
| [0004](0004-firebase-project-setup.md) | Connect the app to one Firebase project and keep its config in the repo | Accepted |
| [0005](0005-offline-score-queue.md) | Our own offline queue (`pending_scores`) and a sync service | Accepted |
| [0006](0006-exactly-once-upload-and-conflicts.md) | Exactly-once upload with a Firestore transaction; the conflict strategy | Accepted |
| [0007](0007-firestore-security-rules.md) | Firestore rules that only accept totals backed by a new score marker | Accepted |
| [0008](0008-leaderboards.md) | Global and weekly leaderboards: data model, rank, the Leaderboard tab | Accepted |
| [0009](0009-match-history-and-stats.md) | History & Stats read Part 3's tables read-only, with charts | Accepted |
| [0010](0010-arena-screen.md) | The Arena screen: 4 tabs, `?tab=` routing, phone and tablet layouts | Accepted |
| [0011](0011-testing-strategy.md) | How Part 4 is tested without a phone or the internet | Accepted |
| [0012](0012-branches-and-pull-requests.md) | One branch and one pull request per feature | Accepted |

## Every Part 4 file and the ADR that explains it

| File | What it is | ADR |
|------|-----------|-----|
| `lib/core/database/table_definition.dart` | A part's tables, indexes and migrations | 0002 |
| `lib/core/database/app_database.dart` | The one database: open, register, run, close | 0002, 0003 |
| `lib/core/database/db_key_store.dart` | Creates and keeps the encryption key | 0003 |
| `lib/core/database/db_lifecycle.dart` | Closes the database when the app goes to the background | 0003 |
| `lib/main.dart` | Creates the encrypted database and starts Firebase | 0003, 0004 |
| `lib/firebase_options.dart`, `android/app/google-services.json`, `firebase.json`, `.firebaserc` | Firebase config | 0004 |
| `android/app/build.gradle.kts`, `android/settings.gradle.kts` | minSdk 23, desugaring, Google services plugin | 0003, 0004 |
| `lib/features/sync/pending_scores_tables.dart` | The `pending_scores` table | 0005 |
| `lib/features/sync/pending_score.dart` | One queued score (row ↔ object) | 0005 |
| `lib/features/sync/pending_scores_store.dart` | Reads and writes the queue | 0005 |
| `lib/features/sync/score_submitter_impl.dart` | The real `ScoreSubmitter` Part 3 calls | 0005 |
| `lib/features/sync/sync_service.dart` | Uploads the queue, one run at a time | 0005 |
| `lib/features/sync/sync_triggers.dart` | When a sync starts (start, resume, reconnect) | 0005 |
| `lib/features/sync/week_id.dart` | ISO week id, e.g. `2026-W49` | 0006 |
| `lib/features/sync/score_uploader.dart` | The Firestore transaction | 0006 |
| `lib/features/sync/sync_providers.dart` | Part 4's provider file (wires everything) | 0002, 0005, 0008, 0009 |
| `firestore.rules` | Server-side security rules | 0007 |
| `lib/features/leaderboard/repositories/leaderboard_repository.dart` | Leaderboard interface and models | 0008 |
| `lib/features/leaderboard/data_sources/firestore_leaderboard.dart` | Reads the boards from Firestore | 0008 |
| `lib/features/leaderboard/view_models/leaderboard_view_model.dart` | State of the Leaderboard tab | 0008 |
| `lib/features/leaderboard/views/leaderboard_tab.dart` | The Leaderboard tab UI | 0008 |
| `lib/features/history/repositories/match_history_repository_impl.dart` | SQL over Part 3's tables | 0009 |
| `lib/features/history/view_models/history_view_model.dart` | State of the History & Stats tab | 0009 |
| `lib/features/history/views/history_charts.dart` | Bar and line charts | 0009 |
| `lib/features/history/views/history_tab.dart` | The History & Stats tab UI | 0009 |
| `lib/features/arena/views/arena_screen.dart` | The Arena screen with 4 tabs | 0010 |
| `lib/app/router.dart` | `/arena` now opens `ArenaScreen` | 0010 |
| `test/core/database/*`, `test/features/{sync,leaderboard,history,arena}/*`, `test/app_smoke_test.dart` | Tests | 0011 |
