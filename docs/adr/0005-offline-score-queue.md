# 0005 – Our own offline score queue and a sync service

- **Status:** Accepted
- **Part:** 4 · PR #4
- **Requirement:** #2 – "scores made offline are uploaded automatically when the connection
  returns", using the app's own queue

## Context

A player can finish a solo game in the metro with no internet. The score must:

1. never be lost (even if the app is closed before it is uploaded);
2. be uploaded **automatically** later;
3. never be counted twice (ADR 0006);
4. not slow down the Results screen.

## Decision

The flow:

```
match finished (Part 3)
 └─▶ ScoreSubmitter.submit(result)              ScoreSubmitterImpl
       ├─ INSERT OR IGNORE INTO pending_scores  PendingScoresStore (local, works offline)
       └─ syncNow() (not awaited)               SyncService

SyncService.syncNow() runs on: submit · app start · app resume · connection back
  for each row, oldest first:
     upload (Firestore transaction, ADR 0006)
     counted / already counted → DELETE the row
     failure → attempts + 1, last_error saved, STOP (next trigger retries)
```

### `lib/features/sync/pending_scores_tables.dart` – the table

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

### `lib/features/sync/pending_score.dart` – one row

A plain class with the same fields, `toRow()` (to the SQL map, `created_at` as milliseconds) and
`PendingScore.fromRow(row)`.

### `lib/features/sync/pending_scores_store.dart` – the queue's SQL

| Method | SQL |
|--------|-----|
| `add(score)` | `INSERT OR IGNORE` (`ConflictAlgorithm.ignore`). Returns `false` if the match was already queued (row id 0). |
| `oldestFirst()` | `SELECT * … ORDER BY created_at ASC, match_id ASC` (uses the index). |
| `count()` | `SELECT COUNT(*)`. |
| `remove(matchId)` | `DELETE … WHERE match_id = ?`. |
| `markFailed(matchId, error)` | `UPDATE … SET attempts = attempts + 1, last_error = ?`. |

All of them go through `AppDatabase.run` (ADR 0003).

### `lib/features/sync/score_submitter_impl.dart` – what Part 3 calls

`ScoreSubmitterImpl implements ScoreSubmitter` (the contract in `lib/core/contracts/`). `submit(result)`:

1. **Skips** modes that don't count for the leaderboards: only `solo` and `daily` count
   (`GameMode.countsForLeaderboard`). Pass-and-play, challenge and pack matches are not queued.
2. **Skips** matches without a player (`playerUid == null`) and **guests** (the current player
   has `isGuest`); the rules (ADR 0007) wouldn't accept them, so they would be stuck forever.
3. Builds a `PendingScore`: nickname from the signed-in player (fallback: `result.playerName`),
   `weekId = isoWeekId(finishedAt.toLocal())` – the week it was **played** (ADR 0006),
   `createdAt = finishedAt`.
4. `await sync.enqueue(score)` – saved locally before anything else.
5. `unawaited(sync.syncNow())` – the Results screen doesn't wait for the network.

### `lib/features/sync/sync_service.dart` – the uploader loop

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
  chip on the Leaderboard tab (ADR 0008).

### `lib/features/sync/sync_triggers.dart` – when a sync starts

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

### Wiring – `lib/features/sync/sync_providers.dart`

`ChangeNotifierProvider<SyncService>` (with `FirestoreScoreUploader` when Firebase is ready),
`Provider<SyncTriggers>` (non-lazy, disposed with the app), and `Provider<ScoreSubmitter>`
built from `SyncService` + `AuthRepository`. This replaced `FakeScoreSubmitter`.

## Alternatives considered

- **Firestore's built-in offline cache.** It queues writes in memory/disk, but a **transaction
  can't run offline** (it needs the server), the queue isn't visible (no "2 waiting" chip,
  no attempts), and the spec asks for our own queue.
- **WorkManager / background job.** Would also sync while the app is closed, but adds native
  setup; syncing on start/resume/reconnect is enough because scores are only made while the app
  is open.
- **Retry immediately in a loop with back-off.** More code and battery for little gain; the
  triggers come often enough.

## Consequences

- A score survives app restarts (it's in the encrypted database).
- It is uploaded at the next start, resume or reconnect, oldest first.
- A score that keeps failing blocks the ones behind it until it succeeds (intentional: order is
  kept; `last_error` shows why).
- Tests: `sync_service_test.dart`, `connectivity_watcher_test.dart` (ADR 0011).
