# 0009 – History & Stats read Part 3's tables read-only, with charts

- **Status:** Accepted
- **Part:** 4 · PR #6
- **Requirement:** #3 – efficient queries using indexes; #1 – charts, phone and tablet

## Context

Part 3 saves every match in `matches` and `match_answers`. Part 4 shows the player's history and
two charts; Part 1 needs the days the player played (day streak). Part 3's tables were **not
merged yet** when this was built, so the code had to be safe without them.

## Decision

### `lib/features/history/repositories/match_history_repository_impl.dart`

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

### `lib/features/history/view_models/history_view_model.dart`

`HistoryViewModel extends ChangeNotifier`:

- Loads `recentMatches` and `accuracyByCategory` **in parallel** (`(a, b).wait`).
- `matches` (newest first), `categories` (bar chart), `trend` = last **10** matches **oldest
  first** (left → right on the line chart).
- `categoryName(id)` for the list, `hasPlayer` (nobody signed in → a message), `error`,
  `ensureLoaded()`, a request counter against stale loads (same as the leaderboard).
- Provided above the Arena screen in `sync_providers.dart`.

### `lib/features/history/views/history_charts.dart` – `fl_chart`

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

### `lib/features/history/views/history_tab.dart`

- States: loading, error + "Try again", not signed in, no matches yet.
- Charts on top: **stacked** on phones, **side by side** from 700 dp wide (tablet / landscape),
  chosen with `LayoutBuilder`.
- Then the match list: icon per mode, "Solo · General Knowledge", date (`intl`'s
  `DateFormat.yMMMd().add_jm()`), "7/10 correct", score.
- Tap → `context.push(Routes.results, extra: matchId)` – Part 3's Results & Review screen.
- Pull to refresh.

### Wiring

`sync_providers.dart`: `Provider<MatchHistoryRepository>` is now `MatchHistoryRepositoryImpl`
(replacing `FakeMatchHistoryRepository`), plus `ChangeNotifierProvider<HistoryViewModel>`.

## Alternatives considered

- **Part 4 keeps its own copy of match data.** Two sources of truth that can disagree.
- **Compute stats in Dart from all rows.** Slower and more memory than letting SQLite aggregate
  with indexes.
- **Wait for Part 3 before building.** Would block Part 4; `tableExists` + test copies of the
  schema removed the dependency.

## Consequences

- History works as soon as Part 3 registers its tables with the schema from its plan; if Part 3
  changes column names, these queries must change too.
- Tests use **copies** of Part 2's and Part 3's tables (from their plans) until theirs are merged.
- Tests: `test/features/history/history_test.dart` (ADR 0011).
