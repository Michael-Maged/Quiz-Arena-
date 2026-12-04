# Part 4 – Local Database, Offline Sync and Leaderboards

## In one sentence

You build **the app's memory and its connection to the world**: the encrypted SQLite database
everyone uses, the queue that uploads scores when the internet comes back (never counting one
twice), the global and weekly leaderboards, and the player's history and charts.

---

## 1. What you own

**Screens**
| Screen | What is on it |
|--------|---------------|
| Arena (screen 6) – the shell | The "Leaderboards & Profile" screen with 4 tabs: **Leaderboard**, **History & Stats** (yours), **Challenges** (Part 5's widget), **Profile** (Part 1's widget). Phone: `TabBar` at the top. Tablet/landscape: `NavigationRail` on the side. The tab is chosen from the route (`/arena?tab=history`), so notifications and voice commands can open a specific tab. |
| Leaderboard tab | Toggle **Global / This week**. Top 50 players: rank, nickname, score. The player's own row is highlighted, and if they are not in the top 50 their row is pinned at the bottom. A chip: "2 scores waiting to upload" when the queue is not empty. |
| History & Stats tab | Match list (date, mode, category, score). Tap → the Results & Review screen. **Charts**: accuracy by category (bar chart) and accuracy over the last 10 matches (line chart). |

**Folders**
```
lib/core/database/       app_database.dart, table_definition.dart, db_key_store.dart, db_lifecycle.dart
lib/features/sync/       sync_service.dart, pending_scores_tables.dart, score_submitter_impl.dart,
                         connectivity_watcher.dart
lib/features/arena/      views/arena_screen.dart
lib/features/leaderboard/ views/, view_models/, repositories/, data_sources/firestore_leaderboard.dart
lib/features/history/    views/, view_models/, repositories/match_history_repository_impl.dart
lib/features/sync/sync_providers.dart
firestore.rules
integration_test/solo_game_test.dart
```

---

## 2. What you give and what you use

**You give**
- `AppDatabase`: every part registers its tables through it. **This is the most important thing you give**, so build it first.
- `ScoreSubmitter`: Part 3 calls it after every solo/daily match.
- `MatchHistoryRepository`: Part 1 uses it for the day streak.
- The Arena screen shell, which holds Part 1's and Part 5's tabs.

**You use**
- Part 3's `matches` and `match_answers` tables (you **read** them for history and charts).
- `AuthRepository` (Part 1): the current player's uid and nickname.

---

## 3. Step-by-step plan

### Shared setup (with the team)
- [ ] Write the `AppDatabase` API (section 5) so everyone can register tables right away. A first version **without** encryption is fine; add encryption afterwards.
- [ ] Write `ScoreSubmitter` and `MatchHistoryRepository` interfaces + fakes.

### Screens and layouts (Requirement #1)
- [ ] Arena screen with 4 tabs (Part 1's and Part 5's tabs can be placeholders until theirs are ready), phone `TabBar` + tablet `NavigationRail`.
- [ ] Leaderboard tab with fake data, Global/Weekly toggle, own row highlighted.
- [ ] History & Stats tab with fake matches and both charts (`fl_chart`), chart colours from `Theme.of(context).colorScheme`.
- [ ] Rotation keeps the selected tab and the Global/Weekly choice (in the view-model or the route).
- [ ] Screenshots in both themes, phone + tablet.

### Database (Requirement #3) and leaderboards (Requirement #2)
- [ ] **AppDatabase** complete: opens one database, runs every registered table's `CREATE` statements, foreign keys on (`PRAGMA foreign_keys = ON`), versioning.
- [ ] **Encryption** (section 6).
- [ ] `pending_scores` table (section 4).
- [ ] Firestore leaderboard structure (section 4) + reading the top 50.
- [ ] `MatchHistoryRepository` reading Part 3's tables with efficient queries (use the indexes).
- [ ] Swap the fakes for the real versions in your provider file.

### Offline sync (Requirement #2) and conflicts (Requirement #3)
- [ ] `ScoreSubmitter` + `SyncService` + connectivity watcher (section 6).
- [ ] The conflict strategy implemented **and written down** (section 6).
- [ ] `firestore.rules` (section 4): collect the rules for the other parts' collections from their owners through a pull request.
- [ ] The **integration test** (section 7).
- [ ] Collect every part's test list into the **test plan and scoreboard** (section 8).

---

## 4. Data

### SQLite – your table
```sql
CREATE TABLE pending_scores (
  match_id     TEXT PRIMARY KEY,     -- the same UUID as matches.id → can't be queued twice
  player_uid   TEXT NOT NULL,
  nickname     TEXT NOT NULL,
  score        INTEGER NOT NULL,
  mode         TEXT NOT NULL,
  week_id      TEXT NOT NULL,        -- e.g. "2026-W49", the week the match was PLAYED
  created_at   INTEGER NOT NULL,
  attempts     INTEGER NOT NULL DEFAULT 0,
  last_error   TEXT
);
CREATE INDEX idx_pending_created ON pending_scores(created_at);
```

### Firestore
```
scores/{matchId}                               { uid, score, weekId, createdAt }   ← "already counted" marker
leaderboards/global/entries/{uid}              { nickname, totalScore, gamesPlayed, updatedAt }
leaderboards/weekly_2026-W49/entries/{uid}     { nickname, bestScore, updatedAt }
```
Queries: `entries.orderBy('totalScore', descending: true).limit(50)` and `orderBy('bestScore', ...)`.

### `firestore.rules` (basic idea)
- A player can only write **their own** leaderboard entries and score markers (`request.auth.uid == uid`).
- Guests (anonymous) can't write to leaderboards.
- Everyone signed in can read the leaderboards.

---

## 5. AppDatabase – how other parts use it

```dart
class TableDefinition {
  final String name;
  final List<String> createStatements;   // CREATE TABLE + CREATE INDEX
}

// in each part's provider file, before the database is opened:
appDatabase.registerTables(matchTables);      // Part 3
appDatabase.registerTables(questionTables);   // Part 2
```
- Tables with foreign keys need the referenced table first. Keep a fixed registration order in `main.dart` (players → categories → cached_questions → matches → match_answers → question_packs → pack_questions → pending_challenge_results → pending_scores).
- `AppDatabase` takes a `DatabaseFactory` in its constructor. The app passes the SQLCipher one, and tests pass `databaseFactoryFfi` with an **in-memory** database. Everyone's repository tests then run on a real SQLite with no phone.
- **Schema changes**: while the tables are still being designed, just bump the version and reinstall. Once every part's tables are merged, every change is a migration in `onUpgrade` that you review.

---

## 6. The tricky logic explained

### Encryption "when the app is inactive"
1. **The file is always encrypted**: open it with `sqflite_sqlcipher`: `openDatabase(path, password: key)`. The file on disk can't be read without the key.
2. **The key**: on first launch, generate 32 random bytes (`Random.secure()`), base64 them, store them in `flutter_secure_storage` (Android Keystore). Never hard-code the key.
3. **Inactive = closed**: listen to the app lifecycle (`AppLifecycleListener`):
   - `paused` / `detached` → wait for running queries to finish, then **close** the database. Now nothing decrypted is held in memory.
   - `resumed` → read the key and **open** it again.
4. Every repository gets the database through `await appDatabase.db`, which reopens it if needed, so nobody uses a closed database.
5. Show it working: pull the `.db` file with `adb` and try to open it in DB Browser → it fails without the key.

### The offline queue (pending scores)
```
match finished (Part 3)
   └─▶ ScoreSubmitter.submit(result)
          ├─ INSERT OR IGNORE INTO pending_scores   ← local, works offline
          └─ if online → SyncService.syncNow()

SyncService.syncNow() runs when:   a score is submitted · the connection comes back
                                    (connectivity_plus) · the app starts · the app resumes
   for each pending row (oldest first):
      upload it in a Firestore transaction (below)
      success or "already counted" → DELETE the row
      failure → attempts + 1, save last_error, keep the row, stop for now
```
- Only **one** sync runs at a time (a simple `bool _syncing` flag).
- `connectivity_plus` only says "wifi/mobile is on", not "the internet works". A failed upload just stays in the queue.
- This is the app's **own** queue, as the spec requires. We don't rely on Firestore's offline cache.

### Conflict strategy (write this in the report and justify it)

**Conflict 1: a retried upload must not count twice.**
The app uploaded a score, but the connection dropped before the "OK" came back, so the row is still pending. On the next sync it is sent again.
→ Every match has a **device-generated UUID** (`matchId`). The upload is one **Firestore transaction**:
1. read `scores/{matchId}`;
2. **exists** → this score was already counted → do nothing, delete the local row;
3. **doesn't exist** → create `scores/{matchId}`, add the score to `totalScore`, update the weekly best → commit.

Because the marker and the totals change in the **same** transaction, a score is counted **exactly once**, however many times it is sent.

**Conflict 2: keep each player's best weekly score.**
In the same transaction: `bestScore = max(old bestScore, new score)`. A lower score uploaded later never replaces a higher one. The **week comes from when the match was played** (`week_id` saved in the queue), not from when it was uploaded. A Sunday-night game synced on Monday still counts for Sunday's week.

**Conflict 3: the same challenge attempted more than once.** Part 5 handles it (first completed attempt counts). Mention it in the strategy section and link to their explanation.

**Who is the source of truth?** The phone is the source of truth for **its own matches** (SQLite). Firestore is the source of truth for **leaderboards**. Data only goes one way (phone → cloud), so local data is never overwritten by the cloud.

### Week ID
ISO week number, for example `2026-W49`. Write it as a small pure function and test the edge
cases: 31 Dec can belong to week 1 of the next year, and 1 Jan can belong to week 52/53 of the year before.

---

## 7. Tests you write

| Type | Test |
|------|------|
| Unit | `AppDatabase`: registered tables exist, indexes exist, foreign keys enforced (in-memory). |
| Unit | Key store: generates a key once and returns the same key after that. |
| Unit | `ScoreSubmitter`: submitting the same `MatchResult` twice → **one** pending row. |
| Unit | `SyncService` with a mocked Firestore data source: success deletes the row; failure keeps it and increases `attempts`; "already counted" deletes it without adding points. |
| Unit | **Duplicate upload**: the same match uploaded twice → total increases once. |
| Unit | **Best weekly score**: scores 300 then 200 → best stays 300; 300 then 500 → 500. |
| Unit | Week ID edge cases (end/start of year). |
| Unit | Leaderboard view-model: own row highlighted / pinned when outside the top 50. |
| Unit | History repository: accuracy by category from a few fake matches. |
| Widget | Arena opens the right tab from `?tab=`; charts render in both themes. |
| **Integration** | **Start a solo game → answer all questions → the result is in history (`matches`) and queued for the leaderboard (`pending_scores`).** Run it with the API mocked (fake `TriviaRepository`) and no network, so it never depends on the internet. |

---

## 8. Report sections you write

- **Database design**: all tables (from every part), relationships (an ER diagram), indexes and the main queries they speed up.
- **Conflict strategy**: the three conflicts above, the solution, and **why** this approach (idempotent IDs + transactions instead of "last write wins").
- **Encryption**: how and when the database is encrypted.
- **Test plan and scoreboard**: one table with **every** test case from all parts: ID, description, type (unit/widget/integration), owner, result (pass/fail).
- Your own **code description** for this part.

---

## 9. Demo day

**Show**: two players' scores on the leaderboard (two emulators); Global vs This week; turn on
airplane mode → play a game → "1 score waiting to upload" → turn the internet back on → the
score appears on the leaderboard **once**; the History list and charts; the encrypted `.db`
file that can't be opened without the key.

**Be ready to answer**
- How exactly do you stop a score from being counted twice? What if the app crashes in the middle of an upload?
- Why a transaction, and what does Firestore do when two transactions touch the same document?
- Where is the encryption key, and why not hard-code it?
- What happens to a running query when the app goes to the background?
- Why your own queue instead of Firestore's offline cache?
- Which indexes did you create, and which queries use them?
- How does the integration test run without internet?

---

## 10. Done when

- [ ] Every part's tables are created through `AppDatabase`, with relationships and indexes.
- [ ] The database file is encrypted; it is closed when the app is in the background and reopened on resume.
- [ ] Scores made offline are queued and uploaded automatically when the connection returns.
- [ ] A retried upload never counts twice; best weekly score kept; the strategy is written and justified.
- [ ] Leaderboard (global + weekly) and History & Stats tabs work, with phone + tablet layouts.
- [ ] Integration test passes; the test scoreboard is complete.
- [ ] All your tests pass; report sections written.
