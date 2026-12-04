# 0008 – Global and weekly leaderboards and the Leaderboard tab

- **Status:** Accepted
- **Part:** 4 · PR #5
- **Requirement:** #2 – online leaderboards; #1 – screens and layouts

## Context

Players want to see the best players overall and this week, and where they stand. The tab must
work on phones and tablets, in both themes, survive rotation, and show when the player's own
scores are still waiting to upload.

## Decision

MVVM: repository (data) → view-model (state) → view (widgets), connected with Provider.

### `lib/features/leaderboard/repositories/leaderboard_repository.dart`

- `LeaderboardScope` – `global` (`totalScore`, all time) or `weekly` (`bestScore`, this ISO week).
- `LeaderboardEntry { uid, nickname, score }` – `score` is whichever field the scope uses.
- `RankedEntry { rank, entry }`.
- `LeaderboardRepository` – interface:
  - `top({scope, weekId, limit = 50})` – best first;
  - `rankOf({scope, weekId, uid})` – the player's entry and rank, or `null` if they have no score.
- `EmptyLeaderboardRepository` – used when Firebase isn't ready: every board is empty.

### `lib/features/leaderboard/data_sources/firestore_leaderboard.dart`

`FirestoreLeaderboardRepository`:

- Board collection: `leaderboards/global/entries` or `leaderboards/weekly_{weekId}/entries`.
- `top`: `orderBy(field, descending: true).limit(50)` – Firestore creates single-field indexes
  automatically, so no composite index is needed.
- `rankOf`: read the player's document; rank = **1 + count of players with a higher score**, using
  an **aggregate `count()` query** (`where(field, isGreaterThan: score).count()`). A count query
  doesn't download the documents, so finding "you are #1 234" is cheap.
- Missing fields fall back (`nickname` → "Player", score → 0).

### `lib/features/leaderboard/view_models/leaderboard_view_model.dart`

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

### `lib/features/leaderboard/views/leaderboard_tab.dart`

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

## Alternatives considered

- **Load every entry and rank on the phone.** Fine for 10 players, not for 10 000.
- **Store the rank in each document.** Every upload would have to update everyone below.
- **A separate weekly field on the global entry.** Old weeks would be lost; one collection per
  week keeps history and makes "this week" a simple query.

## Consequences

- Two cheap queries per load (top 50 + optional count).
- Tie scores are ranked by list position; equal scores could show different ranks.
- Tests: `test/features/leaderboard/leaderboard_test.dart` (ADR 0011).
