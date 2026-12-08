# Part 2 – Milestone 1 report section

Screen 3, **Game Setup**. Part 2 owns the whole screen. It opens from Home ("Solo",
"Pass & play") and from the voice commands, as `/setup?mode=solo|pass`.

Copy the sections below into the Milestone 1 Word file. Use the screenshots in
`docs/screenshots/` with names starting `*-09-` and `*-09b-`.

---

## 1. Dart files

| File | What it is |
|------|------------|
| `lib/features/setup/views/setup_screen.dart` | The screen: app bar with the mic button, and the phone or wide layout |
| `lib/features/setup/views/setup_sections.dart` | The parts of the screen, shared by both layouts: mode, categories (chips or grid), difficulty, question count, players, Start |
| `lib/features/setup/view_models/setup_view_model.dart` | Everything picked or typed, the 5–50 and 2–4 limits and the name checks |
| `lib/features/setup/setup_providers.dart` | Provides `SetupViewModel` above the router |

Categories still come from `FakeTriviaRepository` (fake data is allowed for Milestone 1).

---

## 2. Layouts

### Phone (narrower than 600 dp)

- `AppBar`: title "Game setup" and the mic button.
- One scrolling column:
  1. Solo / Pass & play.
  2. Category, as chips that wrap ("Any category" first).
  3. Difficulty: Any / Easy / Medium / Hard.
  4. Number of questions: a slider from 5 to 50, with the number shown.
  5. Players (pass-and-play only): 2–4 name fields, "Remove" and "Add player".
  6. "Start".

### Tablet and landscape (600 dp or wider)

- The same `AppBar`.
- **Left** (3/5 of the width): the categories as a grid of cards.
- A `VerticalDivider`.
- **Right** (2/5): the other options in a scrolling list, with "Start" pinned at the bottom.

### Rotation

- The category, difficulty, number of questions, mode and player names are kept in
  `SetupViewModel`, not in the widgets. The view-model is provided above the router.
- When the device turns, the layout changes (chips ↔ grid). The new widgets read the
  same view-model, so nothing is lost.
- Each name field is keyed on its player's id and starts from the name in the view-model.
  So a field rebuilt after rotation shows what was typed. Removing player 2 doesn't move
  player 3's name into another field.
- Checked by the widget tests (`test/features/setup/setup_screen_test.dart`, group
  "rotation"): phone → tablet → phone, and tablet → phone.

### Validation

- Number of questions: 5–50. The slider enforces it, and the view-model checks it again.
- Names: none empty, and all different. "Sara" and "sara " count as the same name.
- The error shows under the field. "Start" stays disabled until everything is valid.

---

## 3. Components used

### Game Setup screen (`SetupScreen`)

| Component | Used for |
|-----------|----------|
| `Scaffold`, `SafeArea` | Page structure |
| `AppBar` | Title and the mic button |
| `VoiceCommandButton` (Part 1) | Voice commands from the app bar |
| `LayoutBuilder` | Choosing the phone or wide layout (600 dp breakpoint) |
| `ListView` | The phone column; the options on the right in the wide layout |
| `Row`, `Expanded` (flex 3 : 2), `VerticalDivider` | Wide layout: categories left, options right |
| `Column`, `Padding`, `SizedBox` | Layout and gaps (from `context.spacing`) |

### Sections (`setup_sections.dart`)

| Component | Used for |
|-----------|----------|
| `SegmentedButton`, `ButtonSegment` | Solo / Pass & play; Any / Easy / Medium / Hard |
| `Wrap`, `ChoiceChip` | Categories on phones |
| `GridView.extent` | Categories on tablets / landscape |
| `Card`, `InkWell`, `Icon`, `Text` (`CategoryCard`) | One category in the grid; selected = secondary container and a check mark |
| `Semantics` | Marks the selected category card for screen readers |
| `CircularProgressIndicator` | Categories loading |
| `OutlinedButton.icon` | "Try again" when the categories can't load |
| `Slider` | Number of questions (5–50, steps of 1) |
| `TextFormField`, `InputDecoration` (`errorText`) | Player names and their errors |
| `IconButton` | Remove a player |
| `TextButton.icon` | Add player |
| `FilledButton.icon` | Start |

---

## 4. Theming

- **No hard-coded styling.** No widget in these files has a hard-coded colour, text style
  or font size.
  - Colours come from `Theme.of(context).colorScheme`: `primary` for the question count,
    `secondaryContainer` for the selected category card, `error` for messages.
  - Text styles come from `textTheme`.
  - Spacing comes from `context.spacing`.
- Buttons, chips, cards, text fields and the slider use the styles in `app_theme.dart`.
  That is why they change with the light and dark theme.

---

## 5. Screenshots for this part

| File | Shows |
|------|-------|
| `phone-{light,dark}-09-setup.png` | Solo: Science & Nature, medium, 15 questions |
| `phone-{light,dark}-09b-setup-pass-and-play.png` | Pass-and-play with 3 players |
| `tablet-{light,dark}-09-setup.png` | Tablet, solo: category grid on the left, options on the right |
| `tablet-{light,dark}-09b-setup-pass-and-play.png` | Tablet, pass-and-play with 3 players |
| `tablet-landscape-{light,dark}-09-setup.png` | Tablet in landscape, solo |

The files in `docs/screenshots/` were taken on the emulator on 8 Dec, so they have a
status bar like the other screens. The choices were made once on the phone and then
kept through the switch to tablet size and through a rotation. The pictures are already
in the Word report (section 4).

The renderer below draws the same screens in a Flutter test. Running it **overwrites**
the emulator pictures, so only use it if the screen changes. To run it (from the project
folder):

```
flutter test --update-goldens --dart-define=SCREENSHOTS=true test/screenshots/setup_screenshots_test.dart
```

- **How it works:** the real `SetupScreen` is drawn in a Flutter test, with the
  Roboto and Material Icons fonts from the Flutter SDK. Sizes are logical pixels, and
  match the phone and tablet emulators. These pictures have no status bar.
- **Old files:** the `phone-{light,dark}-09-setup-placeholder.png` files are deleted.
