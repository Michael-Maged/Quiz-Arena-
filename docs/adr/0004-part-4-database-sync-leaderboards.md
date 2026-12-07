# 0004 – Part 4: Local Database, Offline Sync and Leaderboards

Every decision Part 4 made, why, and every file it added or changed, in one document.
Each section is one decision record: **Context** (the problem), **Decision** (what we chose,
with the details and the files), **Alternatives considered** and **Consequences**.

## Contents

1. [About this document](#1-about-this-document)
2. [One shared SQLite database (`AppDatabase`)](#2-one-shared-sqlite-database-appdatabase)
3. [Encrypt the database, keep the key in secure storage, close it in the background](#3-encrypt-the-database-keep-the-key-in-secure-storage-close-it-in-the-background)
4. [One Firebase project, config kept in the repository](#4-one-firebase-project-config-kept-in-the-repository)
5. [Our own offline score queue and a sync service](#5-our-own-offline-score-queue-and-a-sync-service)
6. [Exactly-once upload with a Firestore transaction (conflict strategy)](#6-exactly-once-upload-with-a-firestore-transaction-conflict-strategy)
7. [Firestore rules that only accept totals backed by a new score marker](#7-firestore-rules-that-only-accept-totals-backed-by-a-new-score-marker)
8. [Global and weekly leaderboards and the Leaderboard tab](#8-global-and-weekly-leaderboards-and-the-leaderboard-tab)
9. [History & Stats read Part 3's tables read-only, with charts](#9-history--stats-read-part-3s-tables-read-only-with-charts)
10. [The Arena screen: 4 tabs, `?tab=` routing, phone and tablet layouts](#10-the-arena-screen-4-tabs-tab-routing-phone-and-tablet-layouts)
11. [How Part 4 is tested without a phone or the internet](#11-how-part-4-is-tested-without-a-phone-or-the-internet)
12. [One branch and one pull request per feature](#12-one-branch-and-one-pull-request-per-feature)

## Every Part 4 file and the section that explains it

| File | What it is | Section |
|------|-----------|-----|
| `lib/core/database/table_definition.dart` | A part's tables, indexes and migrations | 2 |
| `lib/core/database/app_database.dart` | The one database: open, register, run, close | 2, 3 |
| `lib/core/database/db_key_store.dart` | Creates and keeps the encryption key | 3 |
| `lib/core/database/db_lifecycle.dart` | Closes the database when the app goes to the background | 3 |
| `lib/main.dart` | Creates the encrypted database and starts Firebase | 3, 4 |
| `lib/firebase_options.dart`, `android/app/google-services.json`, `firebase.json`, `.firebaserc` | Firebase config | 4 |
| `android/app/build.gradle.kts`, `android/settings.gradle.kts` | minSdk 23, desugaring, Google services plugin | 3, 4 |
| `lib/features/sync/pending_scores_tables.dart` | The `pending_scores` table | 5 |
| `lib/features/sync/pending_score.dart` | One queued score (row ↔ object) | 5 |
| `lib/features/sync/pending_scores_store.dart` | Reads and writes the queue | 5 |
| `lib/features/sync/score_submitter_impl.dart` | The real `ScoreSubmitter` Part 3 calls | 5 |
| `lib/features/sync/sync_service.dart` | Uploads the queue, one run at a time | 5 |
| `lib/features/sync/sync_triggers.dart` | When a sync starts (start, resume, reconnect) | 5 |
| `lib/features/sync/week_id.dart` | ISO week id, e.g. `2026-W49` | 6 |
| `lib/features/sync/score_uploader.dart` | The Firestore transaction | 6 |
| `lib/features/sync/sync_providers.dart` | Part 4's provider file (wires everything) | 2, 5, 8, 9 |
| `firestore.rules` | Server-side security rules | 7 |
| `lib/features/leaderboard/repositories/leaderboard_repository.dart` | Leaderboard interface and models | 8 |
| `lib/features/leaderboard/data_sources/firestore_leaderboard.dart` | Reads the boards from Firestore | 8 |
| `lib/features/leaderboard/view_models/leaderboard_view_model.dart` | State of the Leaderboard tab | 8 |
| `lib/features/leaderboard/views/leaderboard_tab.dart` | The Leaderboard tab UI | 8 |
| `lib/features/history/repositories/match_history_repository_impl.dart` | SQL over Part 3's tables | 9 |
| `lib/features/history/view_models/history_view_model.dart` | State of the History & Stats tab | 9 |
| `lib/features/history/views/history_charts.dart` | Bar and line charts | 9 |
| `lib/features/history/views/history_tab.dart` | The History & Stats tab UI | 9 |
| `lib/features/arena/views/arena_screen.dart` | The Arena screen with 4 tabs | 10 |
| `lib/app/router.dart` | `/arena` now opens `ArenaScreen` | 10 |
| `test/core/database/*`, `test/features/{sync,leaderboard,history,arena}/*`, `test/app_smoke_test.dart` | Tests | 11 |

---

## 1. About this document

- **Status:** Accepted
- **Part:** 4

### Context

Part 4 makes decisions that every other part depends on: how the database works, how scores are
uploaded, what the security rules allow. Code shows **what** we did, but not **why**, and not which
options we rejected. In the report and on demo day we have to explain and defend these decisions
("Why your own queue instead of Firestore's offline cache?", "Why a transaction?").

### Decision

- All of Part 4 is recorded in **this one file**, `docs/adr/0004-…` (the number is the part).
- Each decision is a numbered section with the same sub-sections: Context, Decision,
  Alternatives considered, Consequences.
- The table at the top maps every Part 4 file to the section that explains it.
- When a decision changes, we add a **new** section and mark the old one
  `Superseded by section N`. We don't rewrite history.
- Other parts can record theirs the same way (`0001` for Part 1, `0002` for Part 2, …).

### Consequences

- The report sections Part 4 owns (database design, conflict strategy, encryption, tests) can be
  written straight from sections 2, 3, 5, 6, 7 and 11.
- New team members (and graders) can read why something is the way it is before changing it.

---
## 2. One shared SQLite database (`AppDatabase`)

- **Status:** Accepted
- **Part:** 4 · PRs #1 (tests, `tableExists`) and the shared setup on `main`
- **Requirement:** #3 – local database with relationships, indexes and versioning

### Context

Four parts store data locally: Part 1 (`players`), Part 2 (`categories`, `cached_questions`),
Part 3 (`matches`, `match_answers`), Part 5 (packs, pending challenge results) and Part 4
(`pending_scores`). The tables point at each other with foreign keys
(`match_answers.match_id → matches.id`). The requirements are:

1. **One** database file, so foreign keys work across parts.
2. Every part can build and test its tables **without waiting** for the others.
3. Foreign keys are enforced, indexes are created, and the schema can be versioned.
4. Repository tests run on a computer, without a phone.

### Decision

Part 4 owns one class, `AppDatabase`. Every part **registers** its tables on it at start-up,
in its own provider file, before the database is opened. `AppDatabase` then creates
everything in one place.

#### `lib/core/database/table_definition.dart`

```dart
class TableDefinition {
  final String name;                          // unique, e.g. 'matches'
  final List<String> createStatements;        // CREATE TABLE + CREATE INDEX
  final Map<int, List<String>> migrations;    // version → SQL to run when upgrading to it
}
```

- Statements use `CREATE TABLE IF NOT EXISTS` / `CREATE INDEX IF NOT EXISTS`, so running them
  again is harmless (this is what makes upgrades simple, see below).
- It is `const`, so a part declares its tables as a constant (e.g. `pendingScoresTables`).

#### `lib/core/database/app_database.dart`

Constructor:

| Parameter | Meaning |
|-----------|---------|
| `databaseFactory` | Where SQLite comes from. The app passes SQLCipher's `databaseFactory`; tests pass `databaseFactoryFfi` (desktop SQLite). |
| `path` | The file. The app uses `<databases dir>/quiz_arena.db`; tests use `inMemoryDatabasePath`. |
| `version` | Schema version (default 1). Bumped when a migration is added. |
| `passwordProvider` | Returns the encryption key (section 3). `null` = not encrypted (tests). |

Public API:

| Member | What it does |
|--------|--------------|
| `registerTables(def)` | Adds a part's tables. Throws a `StateError` if the database was **ever** opened (tables registered later would silently not exist). A second registration with the same name is ignored, so calling a provider builder twice is safe. Order matters: tables with foreign keys after the tables they point to. |
| `tables` | The registered definitions (read-only). |
| `db` | The open `Database`. Opens it when needed. Parallel callers share **one** opening (`_opening` future), so the file is never opened twice. If a `close()` is in progress, it waits for it first, then reopens. |
| `run((db) => ...)` | Preferred way to query. Same as `db`, but counts the query as "running" (`_active`), so `close()` waits for it (section 3). |
| `tableExists(name)` | Looks the name up in `sqlite_master`. Lets Part 4 read Part 3's tables safely before Part 3 has merged them (section 9). |
| `isOpen` | Whether the database is open right now. |
| `close()` | Waits for an opening in progress and for every running `run`, then closes. Parallel calls share one close (`_closing`). The next `db`/`run` opens it again. |

What happens when the database opens (`_open`):

1. Ask `passwordProvider` for the key (if any) and choose `SqlCipherOpenDatabaseOptions`
   (with `password`) or plain `OpenDatabaseOptions`.
2. `onConfigure`: `PRAGMA foreign_keys = ON`. SQLite turns foreign keys **off** by default,
   and the setting is per connection, so it must run every time the database opens.
3. `onCreate` (first launch): run every registered statement in **one batch** (`_createAll`).
4. `onUpgrade(from, to)`: first `_createAll` again – thanks to `IF NOT EXISTS` this only
   creates tables/indexes that are **new** in this version – then, for each version
   `from+1 … to`, run every table's `migrations[v]` in order (e.g. `ALTER TABLE … ADD COLUMN`).

#### How a part uses it

```dart
// in the part's provider file
deps.database.registerTables(matchTables);
// in a repository
final rows = await appDatabase.run((db) => db.query('matches', where: ...));
```

The app's registration order is fixed in `lib/app/providers.dart`:
auth (Part 1) → setup (Part 2) → game (Part 3) → packs (Part 5) → sync (Part 4), which gives
players → categories → cached_questions → matches → match_answers → packs → pending tables.

#### Where it is created and provided

- `lib/main.dart` creates the one `AppDatabase` and passes it in `AppDependencies`
  (`lib/app/app_dependencies.dart`) to every part's provider builder.
- `lib/features/sync/sync_providers.dart` (Part 4's provider file) registers
  `pending_scores` and exposes `Provider<AppDatabase>` so any widget can read it.

### Alternatives considered

- **One database per part.** No foreign keys between parts (`match_answers` → `players`),
  more files to encrypt and close, more open connections.
- **An ORM / code generator (drift, floor).** More setup and build steps for five students,
  and the course asks us to show the SQL, indexes and relationships ourselves.
- **Each part opens the database itself.** Nobody would own the version number, and two parts
  could open the file at the same time.
- **Real migrations from day one.** While tables are still being designed, bumping the
  version and reinstalling is simpler. `migrations` is there for after all parts are merged.

### Consequences

- Every part's tables live in one file with real foreign keys and indexes.
- Parts can't add tables after start-up (by design; it throws loudly instead of failing silently).
- Part 4 reviews every schema change (version bump + migration).
- Repository tests of every part run on in-memory SQLite on a laptop (section 11).

---

## 3. Encrypt the database, keep the key in secure storage, close it in the background

- **Status:** Accepted
- **Part:** 4 · PR #2
- **Requirement:** #3 – "the local database must be encrypted when the app is inactive"

### Context

The database holds the player's matches, answers and queued scores. If someone copies the
`.db` file off the phone (backup, rooted phone, `adb`), they must not be able to read it.
The requirement says "encrypted when the app is **inactive**", so it is not enough to encrypt
once: nothing decrypted should stay open while the app is in the background.

### Decision

Three layers:

#### 1. The file is always encrypted – SQLCipher

- Package `sqflite_sqlcipher`: the same API as `sqflite`, but every page of the file is
  encrypted with AES-256 by SQLCipher.
- `AppDatabase` (section 2) takes a `passwordProvider`. When it is set, the database is opened
  with `SqlCipherOpenDatabaseOptions(password: key)`. Without the key the file is random bytes;
  "DB Browser for SQLite" can't open it.
- The provider is called **every time** the database opens (also after a close/reopen), so the
  key is not kept in `AppDatabase`.

#### 2. The key – `lib/core/database/db_key_store.dart`

- `SecretStore` – a tiny interface (`read`, `write`) so tests can use a map instead of the phone.
- `SecureStorageSecretStore` – the real one, using `flutter_secure_storage`. On Android it
  encrypts the value with a key kept in the **Android Keystore** (hardware-backed on most
  phones), so the database key never sits on disk in plain text.
- `DbKeyStore.getOrCreateKey()`:
  1. read `quiz_arena_db_key`; if it exists, return it;
  2. otherwise generate **32 random bytes** with `Random.secure()` (a cryptographically secure
     generator), encode them as base64url, save them, return them.
  - The result is cached in a `Future`, so parallel callers share one lookup and **two
    different keys can never be created** (that would lock us out of our own database).
- The key is never hard-coded: a hard-coded key is inside the APK, and anyone can extract it.

`lib/main.dart` wires it:

```dart
final keyStore = DbKeyStore(const SecureStorageSecretStore());
final database = AppDatabase(
  databaseFactory: databaseFactory,          // SQLCipher's
  path: p.join(await databaseFactory.getDatabasesPath(), 'quiz_arena.db'),
  passwordProvider: keyStore.getOrCreateKey,
);
```

#### 3. Closed while inactive – `lib/core/database/db_lifecycle.dart`

- `DatabaseLifecycleGuard` listens with Flutter's `AppLifecycleListener`:
  - `onPause` (app in the background) and `onDetach` (app being destroyed) → `database.close()`.
- Nothing is needed on resume: the next `run`/`db` call reopens the database with the key
  (section 2). A screen that comes back simply queries as usual.
- `close()` **waits for running queries** (`run` counts them in `_active`, and `close` waits
  until it is 0). So a query that is writing a match when the user presses Home is never cut
  off half-way; the database closes right after it finishes.
- A `db` call that arrives while a close is in progress waits for the close and then reopens,
  so nobody gets a closed database.
- The guard is created in `sync_providers.dart` as a non-lazy `Provider` (so it starts with the
  app) and disposed with it.

#### Android settings – `android/app/build.gradle.kts`

- `minSdk = maxOf(flutter.minSdkVersion, 23)`: `flutter_secure_storage` needs Android 6
  (API 23) for the Keystore features it uses.

### Alternatives considered

- **Encrypt only some columns ourselves.** Easy to forget a column, and indexes on encrypted
  columns don't work. SQLCipher encrypts everything, including indexes and the schema.
- **Key from the user's password.** Guests have no password, and a forgotten password would
  lose all local history.
- **Hard-coded key or key in `shared_preferences`.** Readable by anyone with the APK or the files.
- **Keep the database open in the background.** Simpler, but then the decrypted connection
  lives in memory while the app is inactive, which is what the requirement forbids.

### Consequences

- The `.db` file pulled with `adb` can't be opened without the key (shown on demo day).
- An unencrypted database from an old build can't be opened with a key: uninstall once
  (noted in `main.dart`).
- If the user clears the app's data, the key is gone together with the database – nothing is lost
  that wasn't already gone.
- Every query should go through `run` so the "wait for running queries" guarantee holds.
- Tests: `test/core/database/encryption_test.dart` (section 11).

---

## 4. One Firebase project, config kept in the repository

- **Status:** Accepted
- **Part:** 4 (for the whole team) · PR #3 and `.firebaserc` in PR #6
- **Requirement:** #2 – online leaderboards and sync need a backend

### Context

Leaderboards, sign-in (Part 1) and challenges (Part 5) all use Firebase. All five students
must talk to the **same** project, and the app must still start if Firebase isn't available
(e.g. while the project was not configured yet).

### Decision

- One Firebase project: **`quiz-arena-fdd83`**, with Firestore (production mode) and
  Authentication.
- `flutterfire configure --project=quiz-arena-fdd83 --platforms=android` registered the
  Android app `com.michaelmaged.quiz_arena` and generated:
  - `lib/firebase_options.dart` – `DefaultFirebaseOptions.currentPlatform` (API key, app id,
    project id) for Dart;
  - `android/app/google-services.json` – the same for the Android build;
  - `firebase.json` – which files flutterfire generated (and, since PR #5, where
    `firestore.rules` is).
- `android/settings.gradle.kts` and `android/app/build.gradle.kts` add the
  `com.google.gms.google-services` Gradle plugin, which reads `google-services.json`.
- `.firebaserc` sets `quiz-arena-fdd83` as the **default project**, so
  `firebase deploy --only firestore:rules` works without `--project`.
- `lib/main.dart` starts Firebase inside `try/catch`:
  ```dart
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  ```
  It returns `firebaseReady`, which is passed to every part in `AppDependencies`. When it is
  `false`, parts keep using their fakes / offline versions instead of crashing. For Part 4:
  - no `FirestoreScoreUploader` → scores just wait in the queue (section 5);
  - `EmptyLeaderboardRepository` → empty boards (section 8);
  - no connectivity watcher.

#### About the GitHub "secret" alert

GitHub's secret scanning flagged the **Google API key** in `firebase_options.dart` and
`google-services.json`. This key is **not a secret**: Firebase ships it inside every app (anyone
can read it from the APK). It only identifies the project. What protects the data is
**`firestore.rules`** (section 7). The alert can be closed as "won't fix"; optionally the key can
be restricted to the Android app in Google Cloud Console → Credentials.

### Alternatives considered

- **Every student runs `flutterfire configure` and the files are git-ignored.** Five chances to
  pick the wrong project, and the key ends up in the APK anyway.
- **One project per student.** Leaderboards would not be shared, and the demo with two emulators
  would not work.

### Consequences

- Cloning the repo is enough to run against the shared backend.
- Security depends on the rules, not on hiding the key, so the rules must be deployed after every
  change (`firebase deploy --only firestore:rules`).
- Uploads are accepted only from real signed-in (non-anonymous) accounts, which needs Part 1's
  real `AuthRepository`.

---

## 5. Our own offline score queue and a sync service

- **Status:** Accepted
- **Part:** 4 · PR #4
- **Requirement:** #2 – "scores made offline are uploaded automatically when the connection
  returns", using the app's own queue

### Context

A player can finish a solo game in the metro with no internet. The score must:

1. never be lost (even if the app is closed before it is uploaded);
2. be uploaded **automatically** later;
3. never be counted twice (section 6);
4. not slow down the Results screen.

### Decision

The flow:

```
match finished (Part 3)
 └─▶ ScoreSubmitter.submit(result)              ScoreSubmitterImpl
       ├─ INSERT OR IGNORE INTO pending_scores  PendingScoresStore (local, works offline)
       └─ syncNow() (not awaited)               SyncService

SyncService.syncNow() runs on: submit · app start · app resume · connection back
  for each row, oldest first:
     upload (Firestore transaction, section 6)
     counted / already counted → DELETE the row
     failure → attempts + 1, last_error saved, STOP (next trigger retries)
```

#### `lib/features/sync/pending_scores_tables.dart` – the table

```sql
CREATE TABLE IF NOT EXISTS pending_scores (
  match_id   TEXT PRIMARY KEY,   -- same UUID as matches.id → can't be queued twice
  player_uid TEXT NOT NULL,
  nickname   TEXT NOT NULL,
  score      INTEGER NOT NULL,
  mode       TEXT NOT NULL,      -- 'solo' or 'daily'
  week_id    TEXT NOT NULL,      -- ISO week the match was PLAYED, e.g. 2026-W49
  created_at INTEGER NOT NULL,   -- when it was played (ms since epoch)
  attempts   INTEGER NOT NULL DEFAULT 0,
  last_error TEXT
);
CREATE INDEX IF NOT EXISTS idx_pending_created ON pending_scores(created_at);
```

- `match_id` as **primary key** = the first defence against duplicates.
- `idx_pending_created` serves the "oldest first" query of the sync.
- `attempts` / `last_error` show why a score is stuck (useful in the demo and when debugging).
- Registered in `sync_providers.dart` with `deps.database.registerTables(pendingScoresTables)`;
  Part 4 is last in the registration order.

#### `lib/features/sync/pending_score.dart` – one row

A plain class with the same fields, `toRow()` (to the SQL map, `created_at` as milliseconds) and
`PendingScore.fromRow(row)`.

#### `lib/features/sync/pending_scores_store.dart` – the queue's SQL

| Method | SQL |
|--------|-----|
| `add(score)` | `INSERT OR IGNORE` (`ConflictAlgorithm.ignore`). Returns `false` if the match was already queued (row id 0). |
| `oldestFirst()` | `SELECT * … ORDER BY created_at ASC, match_id ASC` (uses the index). |
| `count()` | `SELECT COUNT(*)`. |
| `remove(matchId)` | `DELETE … WHERE match_id = ?`. |
| `markFailed(matchId, error)` | `UPDATE … SET attempts = attempts + 1, last_error = ?`. |

All of them go through `AppDatabase.run` (section 3).

#### `lib/features/sync/score_submitter_impl.dart` – what Part 3 calls

`ScoreSubmitterImpl implements ScoreSubmitter` (the contract in `lib/core/contracts/`). `submit(result)`:

1. **Skips** modes that don't count for the leaderboards: only `solo` and `daily` count
   (`GameMode.countsForLeaderboard`). Pass-and-play, challenge and pack matches are not queued.
2. **Skips** matches without a player (`playerUid == null`) and **guests** (the current player
   has `isGuest`); the rules (section 7) wouldn't accept them, so they would be stuck forever.
3. Builds a `PendingScore`: nickname from the signed-in player (fallback: `result.playerName`),
   `weekId = isoWeekId(finishedAt.toLocal())` – the week it was **played** (section 6),
   `createdAt = finishedAt`.
4. `await sync.enqueue(score)` – saved locally before anything else.
5. `unawaited(sync.syncNow())` – the Results screen doesn't wait for the network.

#### `lib/features/sync/sync_service.dart` – the uploader loop

`SyncService extends ChangeNotifier`:

- `enqueue(score)` → store + refresh `pendingCount`.
- `syncNow()` → returns a `SyncReport { counted, alreadyCounted, failed }`.
  - **One run at a time**: if a run is in progress, the same `Future` is returned and a
    `_runAgain` flag is set. When the run finishes it runs once more, so a score queued **during**
    a sync isn't left behind.
  - After a failure it does **not** loop again: the next trigger retries (no hammering a dead
    network).
  - Without an uploader (Firebase not configured) it does nothing; scores just wait.
- `pendingCount` and `isSyncing` (with `notifyListeners`) drive the "2 scores waiting to upload"
  chip on the Leaderboard tab (section 8).

#### `lib/features/sync/sync_triggers.dart` – when a sync starts

- `SyncTriggers`:
  - **app start**: `Future.microtask(sync)` (just after the first build – calling it during the
    build would notify listeners while widgets are building, which Flutter forbids);
  - **app resume**: `AppLifecycleListener(onResume: sync)`;
  - **connection back**: a `ConnectivityWatcher`.
- `ConnectivityWatcher` listens to `connectivity_plus`'s `onConnectivityChanged` and calls
  `onOnline` only on the **edge** offline → online (not on every wifi ↔ mobile change). Plugin
  errors are ignored (the other triggers still work).
- `connectivity_plus` only knows "wifi/mobile is on", not "the internet works". That's fine: a
  failed upload just stays queued.
- The watcher is only started when `firebaseReady` (no point otherwise).

#### Wiring – `lib/features/sync/sync_providers.dart`

`ChangeNotifierProvider<SyncService>` (with `FirestoreScoreUploader` when Firebase is ready),
`Provider<SyncTriggers>` (non-lazy, disposed with the app), and `Provider<ScoreSubmitter>`
built from `SyncService` + `AuthRepository`. This replaced `FakeScoreSubmitter`.

### Alternatives considered

- **Firestore's built-in offline cache.** It queues writes in memory/disk, but a **transaction
  can't run offline** (it needs the server), the queue isn't visible (no "2 waiting" chip,
  no attempts), and the spec asks for our own queue.
- **WorkManager / background job.** Would also sync while the app is closed, but adds native
  setup; syncing on start/resume/reconnect is enough because scores are only made while the app
  is open.
- **Retry immediately in a loop with back-off.** More code and battery for little gain; the
  triggers come often enough.

### Consequences

- A score survives app restarts (it's in the encrypted database).
- It is uploaded at the next start, resume or reconnect, oldest first.
- A score that keeps failing blocks the ones behind it until it succeeds (intentional: order is
  kept; `last_error` shows why).
- Tests: `sync_service_test.dart`, `connectivity_watcher_test.dart` (section 11).

---

## 6. Exactly-once upload with a Firestore transaction (conflict strategy)

- **Status:** Accepted
- **Part:** 4 · PR #4 (uploader, week id), PR #5 (`lastMatchId`)
- **Requirement:** #3 – "explain your conflict strategy"; #2 – global and weekly leaderboards

### Context

Uploads happen over unreliable networks, from several devices. Three conflicts can happen:

1. **A retried upload.** The score reached Firestore, but the connection dropped before the "OK"
   came back. The row is still queued, so the next sync sends it **again**. It must not be added
   twice.
2. **Best weekly score.** A player plays several games in a week; the weekly board shows the
   **best** one. A lower score uploaded later must not replace a higher one, and a Sunday-night
   game synced on Monday belongs to **Sunday's** week.
3. **The same challenge attempted twice** – Part 5's (first completed attempt counts); mentioned
   here for completeness.

### Decision

#### Firestore data

```
scores/{matchId}                             { uid, score, mode, weekId, createdAt }   ← "already counted" marker
leaderboards/global/entries/{uid}            { nickname, totalScore, gamesPlayed, lastMatchId, updatedAt }
leaderboards/weekly_{yyyy-Www}/entries/{uid} { nickname, bestScore, lastMatchId, updatedAt }
```

#### `lib/features/sync/score_uploader.dart`

- `ScoreUploader` – interface: `Future<UploadOutcome> upload(PendingScore)`; throws on failure.
- `UploadOutcome` – `counted` (added now) or `alreadyCounted` (it was a retry; nothing changed).
- `FirestoreScoreUploader.upload(score)` runs **one transaction**:
  1. **Reads** (a transaction must read before it writes): the marker `scores/{matchId}`,
     the global entry, the weekly entry.
  2. If the marker **exists** → return `alreadyCounted`. Nothing is written.
  3. Otherwise **write all three together**:
     - the marker (`uid, score, mode, weekId, createdAt`);
     - global: `totalScore = old + score`, `gamesPlayed = old + 1`, `nickname`, `lastMatchId`,
       `updatedAt = serverTimestamp` (merge);
     - weekly (`weekly_{weekId}` – the week the match was **played**):
       `bestScore = max(old, score)`, `nickname`, `lastMatchId`, `updatedAt` (merge).

**Why this is exactly-once:** the marker and the totals are committed **atomically** – either
all three writes happen or none. So "points added" ⇔ "marker exists". Any later attempt sees the
marker and adds nothing. The sync service then deletes the local row in both cases (section 5).

**Two devices at the same time:** Firestore transactions are optimistic. If another transaction
changes a document we read before we commit, Firestore **re-runs** ours with fresh data. The
re-run sees the new marker/totals, so totals are never lost or double-counted.

**What if the app crashes mid-upload?** Either the transaction committed (the next sync gets
`alreadyCounted` and deletes the row) or it didn't (the row is still queued and is uploaded
normally). There is no state in between.

**Totals are computed from the read values, not with `FieldValue.increment`.** Inside a
transaction we already read the entry, and the transaction guarantees nobody changed it, so
`old + score` is just as safe. It also lets the rules check the exact new value (section 7) and
works with `fake_cloud_firestore` in tests.

**`lastMatchId`** on both entries tells the security rules which marker this write belongs to
(section 7).

#### `lib/features/sync/week_id.dart` – `isoWeekId(date)`

ISO-8601 weeks: start on Monday; week 1 is the week with the year's first **Thursday**.

```dart
final day = DateTime.utc(date.year, date.month, date.day);           // calendar day only
final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
final week = thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7 + 1;
return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
```

- The **Thursday** of the week decides the year, which handles the edge cases:
  31 Dec 2026 → `2026-W53`, 1 Jan 2027 → `2026-W53`, 30 Dec 2024 → `2025-W01`,
  3 Jan 2021 → `2020-W53`.
- UTC is used only for the arithmetic, so daylight-saving changes can't shift a day.
- It is computed from the **local** time the match **finished** and saved in the queue, so the
  upload time never changes the week.

#### Source of truth

- The **phone** is the source of truth for **its own matches** (SQLite).
- **Firestore** is the source of truth for the **leaderboards**.
- Data only flows phone → cloud, so the cloud never overwrites local data and there are no
  two-way merge conflicts.

### Alternatives considered

- **Last write wins** (just `set` the totals). A retry adds points twice, and two devices
  overwrite each other's totals.
- **Check the marker, then write, without a transaction.** Two retries can both see "no marker"
  and both add points.
- **Recompute totals on the server (Cloud Functions).** Robust, but needs the paid Blaze plan
  and server code; the transaction + rules give the same guarantee on the free plan.
- **Week from the upload time.** A game synced after midnight on Sunday would count for the
  wrong week.

### Consequences

- A score is counted **exactly once**, no matter how many times it is sent or how the app dies.
- The weekly best only goes up, per week of play.
- Each upload is 3 reads + 3 writes (free-plan friendly for a class project).
- Tests: `score_uploader_test.dart`, `week_id_test.dart`, and the end-to-end retry test in
  `sync_service_test.dart` (section 11).

---

## 7. Firestore rules that only accept totals backed by a new score marker

- **Status:** Accepted (deployed to `quiz-arena-fdd83`)
- **Part:** 4 · PR #5
- **Requirement:** #2 – online leaderboards must be protected; security

### Context

The Firebase config is public (section 4), so **anyone** could call Firestore with our project
id. Without rules, a player could write `totalScore: 999999` to their entry, or change other
players' entries. The client code in section 6 is correct, but the server can't trust a client.

### Decision

`firestore.rules` (deployed with `firebase deploy --only firestore:rules`, path set in
`firebase.json`). Everything not allowed explicitly is **denied**.

#### Helpers

| Function | Meaning |
|----------|---------|
| `signedIn()` | `request.auth != null` |
| `isMember()` | signed in **and not anonymous** (`sign_in_provider != 'anonymous'`). Guests can play but not write to leaderboards. |
| `isSelf(uid)` | a member writing their **own** document |
| `createsMarkerNow()` | the write carries a `lastMatchId`, the marker `scores/{lastMatchId}` did **not** exist before (`!exists`) and **does** exist after this transaction (`existsAfter`) |
| `newMarker()` | the marker's data after the transaction (`getAfter`) |
| `before(field, fallback)` | the old value of a field, or `fallback` if the document is new |
| `validNickname()` | a string of 1–30 characters |

#### `scores/{matchId}` – markers

- **read**: only your own (`isSelf(resource.data.uid)`).
- **create**: only for yourself, only the fields `uid, score, mode, weekId, createdAt`, and:
  - `score` is an int between **0 and 30 000** (50 questions × (200 base + 100 time bonus) × 2
    streak);
  - `mode` is `solo` or `daily`;
  - `weekId` matches `[0-9]{4}-W[0-9]{2}`; `createdAt` is a timestamp.
- **update / delete: never.** A marker can't be removed, so a match can never be counted again.

#### `leaderboards/global/entries/{uid}`

- **read**: any signed-in user (guests can look).
- **create / update**: only `isSelf(uid)`, only the fields
  `nickname, totalScore, gamesPlayed, lastMatchId, updatedAt`, a valid nickname, and:
  - `createsMarkerNow()` and `newMarker().uid == uid` – the change belongs to a **new** match of
    **this** player, created in the same transaction;
  - `totalScore == before('totalScore', 0) + newMarker().score`;
  - `gamesPlayed == before('gamesPlayed', 0) + 1`;
  - `updatedAt == request.time` (server timestamp).
- **delete: never.**

#### `leaderboards/{board}/entries/{uid}` – weekly boards

Same idea, for every board that is not `global`:

- only `nickname, bestScore, lastMatchId, updatedAt`;
- `board == 'weekly_' + newMarker().weekId` – the entry is in the week the match was played;
- `bestScore == max(before('bestScore', -1), newMarker().score)` (written as a `? :`);
- `updatedAt == request.time`.

#### Other parts

A comment at the bottom reserves space for Part 1 (players), Part 2 (daily challenge) and
Part 5 (challenges, packs). Each part adds its rules through a pull request that Part 4 reviews.

### Why this works

The client can't invent points: every leaderboard change must point at a marker that is
**created in the same transaction** and has never existed before, and the new totals must equal
the old totals plus **that** marker's score. The marker itself is limited to a realistic score.
Combined with section 6, the server enforces "each match counts exactly once".

### Alternatives considered

- **Simple rules (`request.auth.uid == uid`).** Stops writing to other players, but a player could
  still give themselves any total.
- **Cloud Functions compute the totals.** Strongest, but needs the paid plan.
- **App Check.** Proves the request comes from our app; a good extra layer later, but it doesn't
  check the numbers.

### Consequences

- Wrong or replayed writes are rejected by the server, even from a modified app.
- A player can still submit a **fake but realistic** score (≤ 30 000) for a new match id; fully
  preventing that needs server-side game logic, which is out of scope.
- `FirestoreScoreUploader` must keep writing exactly these fields (adding a field needs a rules
  change).
- The rules compiled with `firebase deploy --dry-run` and are deployed. There are no emulator
  rule tests yet (the emulator needs Java); they would be a good addition.

---

## 8. Global and weekly leaderboards and the Leaderboard tab

- **Status:** Accepted
- **Part:** 4 · PR #5
- **Requirement:** #2 – online leaderboards; #1 – screens and layouts

### Context

Players want to see the best players overall and this week, and where they stand. The tab must
work on phones and tablets, in both themes, survive rotation, and show when the player's own
scores are still waiting to upload.

### Decision

MVVM: repository (data) → view-model (state) → view (widgets), connected with Provider.

#### `lib/features/leaderboard/repositories/leaderboard_repository.dart`

- `LeaderboardScope` – `global` (`totalScore`, all time) or `weekly` (`bestScore`, this ISO week).
- `LeaderboardEntry { uid, nickname, score }` – `score` is whichever field the scope uses.
- `RankedEntry { rank, entry }`.
- `LeaderboardRepository` – interface:
  - `top({scope, weekId, limit = 50})` – best first;
  - `rankOf({scope, weekId, uid})` – the player's entry and rank, or `null` if they have no score.
- `EmptyLeaderboardRepository` – used when Firebase isn't ready: every board is empty.

#### `lib/features/leaderboard/data_sources/firestore_leaderboard.dart`

`FirestoreLeaderboardRepository`:

- Board collection: `leaderboards/global/entries` or `leaderboards/weekly_{weekId}/entries`.
- `top`: `orderBy(field, descending: true).limit(50)` – Firestore creates single-field indexes
  automatically, so no composite index is needed.
- `rankOf`: read the player's document; rank = **1 + count of players with a higher score**, using
  an **aggregate `count()` query** (`where(field, isGreaterThan: score).count()`). A count query
  doesn't download the documents, so finding "you are #1 234" is cheap.
- Missing fields fall back (`nickname` → "Player", score → 0).

#### `lib/features/leaderboard/view_models/leaderboard_view_model.dart`

`LeaderboardViewModel extends ChangeNotifier`, created with the repository, `AuthRepository`,
the `SyncService` (optional) and a clock (for tests).

- State: `scope`, `isLoading`, `hasLoaded`, `error`, `rows` (top 50 as `LeaderboardRow { rank,
  entry, isMe }`), `pinnedMe`, `pendingCount`, `weekId` (`isoWeekId(now)`).
- `ensureLoaded()` – loads the first time the tab is shown only.
- `setScope(scope)` – clears the rows and loads the other board.
- `load()`:
  1. fetch the top 50; mark the player's row `isMe` (it is **highlighted**);
  2. if the player isn't in the top 50 (and isn't a guest), fetch `rankOf` and put it in
     `pinnedMe` – shown **pinned at the bottom** with the real rank;
  3. a request counter ignores results of an older load (e.g. the user switched Global → This
     week quickly), so the wrong board never flashes in;
  4. on failure keep `error` for the "Try again" message.
- Listens to `SyncService`: notifies for the chip, and **reloads** when `pendingCount` drops
  (scores were just uploaded) so the new total appears.
- It is provided **above** the Arena screen (in `sync_providers.dart`), so the Global/This week
  choice and the loaded rows survive rotation and tab switches.

#### `lib/features/leaderboard/views/leaderboard_tab.dart`

- `SegmentedButton` Global / This week (Material 3) + a `Chip` "N scores waiting to upload" when
  the queue isn't empty; in a `Wrap`, so it flows to two lines on narrow phones.
- `LinearProgressIndicator` while loading; `RefreshIndicator` (pull to refresh).
- Rows (`_EntryTile`): rank in a `CircleAvatar` (gold/silver/bronze for the top 3), nickname,
  score in bold. The player's row uses `colorScheme.primaryContainer` and "(you)". All colours
  come from the theme, so light and dark both work.
- Pinned row below a divider when `pinnedMe` is set.
- Empty ("No scores yet… Play a solo game to be first!") and error states.
- Each row has one `Semantics` label ("You, rank 3, Tester, 450 points") for screen readers.
- Rows have keys `leaderboard-row-{uid}` (and `-pinned`) for tests.

### Alternatives considered

- **Load every entry and rank on the phone.** Fine for 10 players, not for 10 000.
- **Store the rank in each document.** Every upload would have to update everyone below.
- **A separate weekly field on the global entry.** Old weeks would be lost; one collection per
  week keeps history and makes "this week" a simple query.

### Consequences

- Two cheap queries per load (top 50 + optional count).
- Tie scores are ranked by list position; equal scores could show different ranks.
- Tests: `test/features/leaderboard/leaderboard_test.dart` (section 11).

---

## 9. History & Stats read Part 3's tables read-only, with charts

- **Status:** Accepted
- **Part:** 4 · PR #6
- **Requirement:** #3 – efficient queries using indexes; #1 – charts, phone and tablet

### Context

Part 3 saves every match in `matches` and `match_answers`. Part 4 shows the player's history and
two charts; Part 1 needs the days the player played (day streak). Part 3's tables were **not
merged yet** when this was built, so the code had to be safe without them.

### Decision

#### `lib/features/history/repositories/match_history_repository_impl.dart`

`MatchHistoryRepositoryImpl implements MatchHistoryRepository` (contract in
`lib/core/contracts/match_history_repository.dart`, which defines `MatchSummary` and
`CategoryAccuracy`). It **only reads**; Part 3 owns the tables.

| Method | SQL idea | Index used |
|--------|----------|-----------|
| `recentMatches(uid, limit 50)` | `matches LEFT JOIN match_answers`, `SUM(points)` = score, `SUM(is_correct)` = correct, `GROUP BY m.id ORDER BY finished_at DESC LIMIT ?` | `idx_matches_player_time (player_uid, finished_at DESC)`, `idx_answers_match` |
| `accuracyByCategory(uid)` | `SUM(is_correct)` / `COUNT(a.id)` `GROUP BY category_id ORDER BY total DESC`, `LEFT JOIN categories` for the name | same |
| `playedDays(uid)` | `SELECT finished_at FROM matches WHERE player_uid = ?`, turned into local calendar days | `idx_matches_player_time` |

Rules:

- **Missing tables:** `AppDatabase.tableExists` is checked first; without Part 3's tables every
  method returns an empty result. Without Part 2's `categories`, names fall back to
  `Category 9`; matches without a category are `Mixed`.
- **Pass-and-play is left out** of the list and the charts: several people play one match on one
  phone, so its answers aren't the signed-in player's. It **does** count as a played day.
- The `LEFT JOIN` keeps a match with no answers yet (score 0) instead of hiding it.

#### `lib/features/history/view_models/history_view_model.dart`

`HistoryViewModel extends ChangeNotifier`:

- Loads `recentMatches` and `accuracyByCategory` **in parallel** (`(a, b).wait`).
- `matches` (newest first), `categories` (bar chart), `trend` = last **10** matches **oldest
  first** (left → right on the line chart).
- `categoryName(id)` for the list, `hasPlayer` (nobody signed in → a message), `error`,
  `ensureLoaded()`, a request counter against stale loads (same as the leaderboard).
- Provided above the Arena screen in `sync_providers.dart`.

#### `lib/features/history/views/history_charts.dart` – `fl_chart`

- `ChartCard` – a `Card` with a title and a 180 dp chart.
- `CategoryAccuracyChart` – **bar chart**, accuracy % per category (max 6, long names shortened),
  bars in `colorScheme.primary` over a `surfaceContainerHighest` background bar, tooltip
  "7/10 correct".
- `AccuracyTrendChart` – **line chart**, accuracy % of the last 10 matches, curved line in
  `colorScheme.tertiary` with dots and a light fill.
- Both: y-axis 0–100 % every 25, dashed `outlineVariant` grid, tooltips in
  `inverseSurface`, and a `Semantics` label that reads the values out for screen readers.
- Only bar and line charts are used: `fl_chart`'s candlestick chart still imports the old
  `flutter/material` library, which this project replaced with `material_ui`.

#### `lib/features/history/views/history_tab.dart`

- States: loading, error + "Try again", not signed in, no matches yet.
- Charts on top: **stacked** on phones, **side by side** from 700 dp wide (tablet / landscape),
  chosen with `LayoutBuilder`.
- Then the match list: icon per mode, "Solo · General Knowledge", date (`intl`'s
  `DateFormat.yMMMd().add_jm()`), "7/10 correct", score.
- Tap → `context.push(Routes.results, extra: matchId)` – Part 3's Results & Review screen.
- Pull to refresh.

#### Wiring

`sync_providers.dart`: `Provider<MatchHistoryRepository>` is now `MatchHistoryRepositoryImpl`
(replacing `FakeMatchHistoryRepository`), plus `ChangeNotifierProvider<HistoryViewModel>`.

### Alternatives considered

- **Part 4 keeps its own copy of match data.** Two sources of truth that can disagree.
- **Compute stats in Dart from all rows.** Slower and more memory than letting SQLite aggregate
  with indexes.
- **Wait for Part 3 before building.** Would block Part 4; `tableExists` + test copies of the
  schema removed the dependency.

### Consequences

- History works as soon as Part 3 registers its tables with the schema from its plan; if Part 3
  changes column names, these queries must change too.
- Tests use **copies** of Part 2's and Part 3's tables (from their plans) until theirs are merged.
- Tests: `test/features/history/history_test.dart` (section 11).

---

## 10. The Arena screen: 4 tabs, `?tab=` routing, phone and tablet layouts

- **Status:** Accepted
- **Part:** 4 · PR #7
- **Requirement:** #1 – screens, adaptive layouts (phone/tablet), rotation

### Context

Screen 6, "Leaderboards & Profile", holds four tabs from three parts: Leaderboard and History &
Stats (Part 4), Challenges (Part 5) and Profile (Part 1). Notifications (Part 5) and voice
commands (Part 1) must be able to open a **specific** tab. The layout must fit phones and tablets
and keep the selected tab when the device rotates.

### Decision

#### `lib/features/arena/views/arena_screen.dart`

- `ArenaScreen({initialTab})` – `initialTab` is an `ArenaTab` (`lib/app/routes.dart`:
  `leaderboard, history, challenges, profile`).
- Tab bodies (`_tabBody`):
  - `LeaderboardTab` (section 8), `HistoryTab` (section 9);
  - Challenges and Profile: `_ComingSoon` placeholders ("Challenges – built by Part 5"). Parts 5
    and 1 replace **one line each** with their widget.
- **One `TabController`** owns the selected index for both layouts.
- **Phone** (width < 600 dp): `AppBar` with a scrollable `TabBar` (icon + label) and a
  `TabBarView` you can swipe.
- **Tablet / landscape** (width ≥ 600 dp, `ArenaScreen.railBreakpoint`): `NavigationRail` with
  all labels on the left, a divider, and the same `TabBarView` with swiping turned off
  (`NeverScrollableScrollPhysics`) so only the rail changes tabs.
- **Rotation**: the index lives in the screen's `State` (the controller), not in the layout, so
  switching between the TabBar and the rail keeps the same tab. The tabs' own state (Global/This
  week, loaded rows) lives in the view-models above the screen (sections 8, 9).
- **`didUpdateWidget`**: if the screen is shown again with another `initialTab` (e.g. a
  notification opens `/arena?tab=history` while the Arena is already open), it animates to that
  tab.
- A Home button (`Icons.home_outlined`, tooltip "Home") pops back, or goes to `/home` if there
  is nothing to pop.

#### `lib/app/router.dart`

```dart
GoRoute(
  path: Routes.arena,
  builder: (_, state) =>
      ArenaScreen(initialTab: ArenaTab.parse(state.uri.queryParameters['tab'])),
),
```

- `ArenaTab.parse` falls back to `leaderboard` for a missing or unknown value.
- Any part opens a tab with `context.go(Routes.arenaTab(ArenaTab.history))`
  → `/arena?tab=history`.

### Alternatives considered

- **Nested routes per tab (`/arena/history`, `StatefulShellRoute`).** More router setup shared
  by all parts; a query parameter is enough for "open on this tab".
- **Two separate screens for phone and tablet.** Duplicate code and the selected tab would be
  lost when rotating.
- **Bottom `NavigationBar` on phones.** The app's main navigation lives elsewhere; tabs at the
  top match "screen 6 with 4 tabs" in the spec.

### Consequences

- One screen adapts to every size; the selected tab survives rotation.
- Deep links / notifications / voice can open any tab.
- Tests: `test/features/arena/arena_screen_test.dart`; the app smoke test now checks the real
  screen (section 11).

---

## 11. How Part 4 is tested without a phone or the internet

- **Status:** Accepted
- **Part:** 4 · every PR
- **Requirement:** unit, widget and integration tests; a test scoreboard

### Context

Part 4's code talks to SQLite (encrypted on the phone), Firestore, the network and the app
lifecycle. Tests must be fast, run on any laptop (`flutter test`), never need the internet, and
cover the tricky cases (duplicates, failures, year boundaries).

### Decision

Every dependency is **injected**, so tests swap it for a local version:

| Real (app) | In tests | Why it works |
|-----------|----------|--------------|
| SQLCipher `databaseFactory`, file on the phone | `sqflite_common_ffi`'s `databaseFactoryFfi` + `inMemoryDatabasePath` | `AppDatabase` takes a factory and a path (section 2). Real SQLite, real SQL, real foreign keys. |
| `flutter_secure_storage` | `_MemorySecretStore` (a map) | `DbKeyStore` takes a `SecretStore`. |
| Firestore | `fake_cloud_firestore` | Supports transactions, queries, `count()`. |
| `FirestoreScoreUploader` | `_ScriptedUploader` (succeed / fail / already counted on demand, optional gate to hold an upload) | `SyncService` takes a `ScoreUploader`. |
| `connectivity_plus` stream | a `StreamController` | `ConnectivityWatcher` takes the stream. |
| App lifecycle | `tester.binding.handleAppLifecycleStateChanged(...)` | `AppLifecycleListener` reacts to it. |
| Firebase Auth | `FakeAuthRepository` (signed in as `fake-uid` / `Tester`) | the shared contract. |
| Leaderboard / history data | `_MemoryLeaderboard`, `FakeMatchHistoryRepository` | the repository interfaces. |
| Clock | `clock: () => DateTime(2026, 12, 4)` | the view-model takes a clock. |
| Part 2/3 tables (not merged yet) | copies of their schema from their plans | registered on the test database. |

### The tests (83 in total, all passing)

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

#### Still to do

- **Integration test** (`integration_test/solo_game_test.dart`): start a solo game → answer all
  questions → the match is in `matches` and in `pending_scores`. It needs Part 3's game screen;
  it will run with `FakeTriviaRepository` and no network.
- **Rules tests** with the Firestore emulator (needs Java).

### Consequences

- `flutter test` runs everything in a few seconds on any laptop, offline.
- Bugs found by tests while building: `fake_cloud_firestore` didn't apply `FieldValue.increment`
  in a transaction merge (we compute totals from the reads instead, section 6), and the start-up
  sync notified listeners during the first build (now started with `Future.microtask`, section 5).
- Fakes can differ from the real services, so the demo on a real phone remains the final check.

---

## 12. One branch and one pull request per feature

- **Status:** Accepted
- **Part:** 4 (the workflow the team can copy)

### Context

Five students push to one repository. Work must be reviewable in small pieces, `main` must
always build, and the history must show who did what and when.

### Decision

- **Shared setup** (packages, Android config, shared models, contracts, fakes, routes, theme,
  `AppDatabase` base) went to `main` first, because every part depends on it.
- Each part has **one part branch**; Part 4's is `p4/database-sync-leaderboards`.
- Each feature gets its **own branch from the part branch** and a **pull request back into it**.
  Nothing is merged locally; the PRs are merged on GitHub after review.
- When the part is complete, **one PR** merges the part branch into `main`.
- To bring `main` into a feature branch we **merge** `main` (we don't rebase), because the part
  branch already contains merged PR commits that must not be rewritten.
- If a feature needs another feature that isn't merged yet, its branch is **stacked** on that
  branch and the PR says "merge #N first".
- Commit messages: a short imperative title ("Encrypt the database and close it in the
  background") and a body that says why.

### Part 4's history

| PR | Branch → base | What |
|----|---------------|------|
| #1 | `p4/database-core` → part branch | `AppDatabase` tests, `tableExists` (section 2) |
| #2 | `p4/encryption` → part branch (stacked on #1) | Encryption (section 3) |
| #3 | `setup/firebase` → `main` | Firebase project (section 4) |
| #4 | `p4/offline-sync` → part branch | Queue, sync, exactly-once upload (sections 5, 6) |
| #5 | `p4/leaderboard` → part branch | Leaderboards, `firestore.rules` (sections 7, 8) |
| #6 | `p4/history-stats` → part branch | History & stats, `.firebaserc` (section 9) |
| #7 | `p4/arena-shell` → part branch (stacked on #6) | Arena screen (section 10) |
| #8 | `p4/database-sync-leaderboards` → `main` | All of Part 4 |
| #9 | `docs/p4-adr` → `main` | This document |

Every PR was checked with `flutter analyze` (no issues) and `flutter test` (all passing) before
it was opened.

### Alternatives considered

- **Everyone commits to `main`.** Broken builds block all five students.
- **One big PR per part.** Too large to review; one bug blocks everything.
- **Rebase onto `main`.** Cleaner history, but rewrites commits that are already merged and
  confuses open PRs.

### Consequences

- Small PRs, each with a description of what changed and how to test it.
- `main` only receives tested work.
- Stacked PRs must be merged in order.
