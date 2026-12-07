# Part 4 – Milestone 1 report section

Screen 6, **Leaderboards & Profile** (the "Arena"). Part 4 owns the screen and two of its four
tabs: Leaderboard and History & Stats. Challenges is Part 5's tab; Profile & Settings is Part 1's.

Copy the sections below into the Milestone 1 Word file. Use the screenshots in
`docs/screenshots/` with names starting `*-05-`, `*-05b-` and `*-06-`, and the Arena
screenshots (`*-04-` to `*-08-`) for the layouts.

---

## 1. Dart files

| File | What it is |
|------|------------|
| `lib/features/arena/views/arena_screen.dart` | The Arena screen: app bar, tabs (phone) or navigation rail (tablet) |
| `lib/features/leaderboard/views/leaderboard_tab.dart` | Leaderboard tab: Global / This week, top 50, own row |
| `lib/features/history/views/history_tab.dart` | History & Stats tab: charts and the match list |
| `lib/features/history/views/history_charts.dart` | The two charts (accuracy by category, accuracy over time) |
| `lib/core/theme/medal_colors.dart` | Gold / silver / bronze as a theme extension (light and dark) |

---

## 2. Layouts

### Phone (narrower than 600 dp)

- `AppBar` with a Home button, the title and the mic button.
- A scrollable `TabBar` under the title. Swipe between the tabs.

### Tablet and landscape (600 dp or wider)

- The same `AppBar`.
- A `NavigationRail` on the left, a `VerticalDivider`, then the tab content.

### Rotation

- The selected tab lives in the screen's `TabController`, so turning the device (phone ↔ wide)
  keeps the same tab open.
- Leaderboard and history data live in their view-models (`LeaderboardViewModel`,
  `HistoryViewModel`), not in the widgets, so nothing is reloaded or lost.
- History & Stats: the two charts sit side by side when the tab is 700 dp or wider, and
  stacked otherwise (`LayoutBuilder`).

---

## 3. Components used

### Arena screen (`ArenaScreen`)

| Component | Used for |
|-----------|----------|
| `Scaffold` | Page structure |
| `AppBar` | Title, Home button, mic button |
| `IconButton` | Home button |
| `VoiceCommandButton` (Part 1) | Voice commands from the app bar |
| `TabBar`, `Tab`, `TabController` | Tabs on phones |
| `TabBarView` | The four tab pages |
| `NavigationRail`, `NavigationRailDestination` | Side navigation on tablets / landscape |
| `MediaQuery` | Choosing the phone or tablet layout (600 dp breakpoint) |
| `SafeArea`, `Row`, `Expanded`, `VerticalDivider` | Tablet layout |

### Leaderboard tab (`LeaderboardTab`)

| Component | Used for |
|-----------|----------|
| `SegmentedButton`, `ButtonSegment` | Global / This week toggle |
| `Chip` | "N scores waiting to upload" (offline queue) |
| `LinearProgressIndicator` | Loading |
| `RefreshIndicator` | Pull to refresh |
| `ListView.builder` | Top 50 list |
| `ListTile` | One player: rank, nickname, score |
| `CircleAvatar` | Rank badge; gold / silver / bronze for the top three (`MedalColors`) |
| `Divider` | Above the pinned own row (when outside the top 50) |
| `FilledButton.tonal` | "Try again" after a failed load |
| `Semantics` | Screen-reader label for each row |
| `Wrap`, `Column`, `Padding`, `Center`, `SizedBox`, `Icon`, `Text` | Layout and empty / error messages |

### History & Stats tab (`HistoryTab`, `history_charts.dart`)

| Component | Used for |
|-----------|----------|
| `LayoutBuilder` | Charts side by side (≥ 700 dp) or stacked |
| `Card` (`ChartCard`) | Frame and title for each chart |
| `BarChart` (fl_chart) | Accuracy by category |
| `LineChart` (fl_chart) | Accuracy over the last games |
| `ListView`, `ListTile`, `CircleAvatar` | Past matches: mode icon, score, date |
| `RefreshIndicator` | Pull to refresh |
| `CircularProgressIndicator` | Loading |
| `FilledButton` | Action on the empty / error message |
| `Semantics` | Chart description for screen readers |
| `Row`, `Column`, `Expanded`, `Padding`, `SizedBox`, `Icon`, `Text` | Layout |

---

## 4. Theming

- **No hard-coded styling.** No widget in these files has a hard-coded colour, text style or font size.
  - Colours come from `Theme.of(context).colorScheme`.
  - Text styles come from `textTheme`.
  - Spacing comes from `context.spacing`.
  - The medal colours come from `context.medals`.
- **`MedalColors`** is a `ThemeExtension`, with a light set and a softer dark set. The rank
  number on a medal uses `onMedal`, so it stays readable in both themes.
- **Own row:** your own row uses `primaryContainer` / `onPrimaryContainer`.

---

## 5. Screenshots for this part

| File | Shows |
|------|-------|
| `phone-{light,dark}-05-arena-leaderboard.png` | Leaderboard, phone, real app (no scores yet) |
| `phone-{light,dark}-05b-leaderboard-medals-sample-data.png` | Leaderboard with medals and own row, phone |
| `tablet-{light,dark}-05-arena-leaderboard.png` | Leaderboard, tablet rail layout |
| `tablet-{light,dark}-05b-leaderboard-medals-sample-data.png` | Leaderboard with medals, tablet |
| `{phone,tablet}-{light,dark}-06-arena-history.png` | History & Stats |

### About the `*-sample-data` images

- **How they were made:** they render the real `ArenaScreen` and `LeaderboardTab` with 8
  sample players, in a Flutter test with the Roboto and Material Icons fonts loaded.
- **Why:** the live Firestore leaderboard is still empty, because there are no game screens
  yet to post scores (Parts 2 and 3).
- **When to replace them:** take real-app screenshots instead once games can be played.
- **No status bar:** they have none, because they are not taken on a device.
