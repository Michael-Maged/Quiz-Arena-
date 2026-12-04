# 0010 – The Arena screen: 4 tabs, `?tab=` routing, phone and tablet layouts

- **Status:** Accepted
- **Part:** 4 · PR #7
- **Requirement:** #1 – screens, adaptive layouts (phone/tablet), rotation

## Context

Screen 6, "Leaderboards & Profile", holds four tabs from three parts: Leaderboard and History &
Stats (Part 4), Challenges (Part 5) and Profile (Part 1). Notifications (Part 5) and voice
commands (Part 1) must be able to open a **specific** tab. The layout must fit phones and tablets
and keep the selected tab when the device rotates.

## Decision

### `lib/features/arena/views/arena_screen.dart`

- `ArenaScreen({initialTab})` – `initialTab` is an `ArenaTab` (`lib/app/routes.dart`:
  `leaderboard, history, challenges, profile`).
- Tab bodies (`_tabBody`):
  - `LeaderboardTab` (ADR 0008), `HistoryTab` (ADR 0009);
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
  week, loaded rows) lives in the view-models above the screen (ADRs 0008, 0009).
- **`didUpdateWidget`**: if the screen is shown again with another `initialTab` (e.g. a
  notification opens `/arena?tab=history` while the Arena is already open), it animates to that
  tab.
- A Home button (`Icons.home_outlined`, tooltip "Home") pops back, or goes to `/home` if there
  is nothing to pop.

### `lib/app/router.dart`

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

## Alternatives considered

- **Nested routes per tab (`/arena/history`, `StatefulShellRoute`).** More router setup shared
  by all parts; a query parameter is enough for "open on this tab".
- **Two separate screens for phone and tablet.** Duplicate code and the selected tab would be
  lost when rotating.
- **Bottom `NavigationBar` on phones.** The app's main navigation lives elsewhere; tabs at the
  top match "screen 6 with 4 tabs" in the spec.

## Consequences

- One screen adapts to every size; the selected tab survives rotation.
- Deep links / notifications / voice can open any tab.
- Tests: `test/features/arena/arena_screen_test.dart`; the app smoke test now checks the real
  screen (ADR 0011).
