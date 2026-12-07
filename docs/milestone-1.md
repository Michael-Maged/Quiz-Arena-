# Milestone 1 – Steps to Finish

What is left before we can submit Milestone 1, who does each step, and what belongs to no part.
Status checked on 7 December 2026, on `main` after PR #14.

---

## 1. What Milestone 1 asks for

From the task PDF (page 8, "Project Submission Instructions"):

> The full layout of the app design (Dart) – Requirement #1, including both themes and the
> phone and tablet layouts. Copy the Dart code into a Word file, add screenshots of all pages,
> and list the components used in each layout. Convert the file to PDF and submit it on LMS.

Requirement #1 (page 6) means:

- **At least 7 screens**, covering every feature on the Quiz Arena page.
- **Theming**: custom light and dark Material 3 themes; the choice is saved and restored;
  colours, text styles and spacing come **only** from the theme.
- **Responsiveness**: a phone layout and a tablet/landscape layout; rotation must not lose
  entered data or state.
- **Voice commands** available on the main screens.

Page 8 also says: **tags must be created for MS1**, MS2 and Final Delivery.

Milestone 1 is about the **layout**. A screen may still use fake data, as long as it shows
everything the spec lists for it. Logic, API calls and real data can wait for Milestone 2.

---

## 2. Where we are now

| # | Screen | Owner | Status |
|---|--------|-------|--------|
| 1 | Splash & Authentication (logo, login, register, forgot password, guest) | Part 1 | ✅ Done |
| 2 | Home (daily challenge, streak, 4 game modes) | Part 1 | ✅ Done (mic button missing) |
| 3 | Game Setup | Part 2 | ❌ Placeholder |
| 4 | Question | Part 3 | ❌ Placeholder |
| 5 | Results & Review | Part 3 | ❌ Placeholder |
| 6 | Arena – Leaderboard tab | Part 4 | ✅ Done (medal colours to fix) |
| 6 | Arena – History & Stats tab | Part 4 | ✅ Done |
| 6 | Arena – Challenges tab (sent and received) | Part 5 | ❌ "Coming soon" placeholder |
| 6 | Arena – Profile & Settings tab | Part 1 | ✅ Done |
| 7 | Question Packs (list + editor) | Part 5 | ❌ Placeholder |
| – | New challenge, Challenge detail | Part 5 | ❌ Placeholders |

| Rule | Status |
|------|--------|
| Light and dark Material 3 themes, saved and restored | ✅ Done (Part 1, PR #10) |
| No hard-coded colours or text styles in widgets | ⚠️ One breach, in the Leaderboard tab (Part 4) |
| Phone + tablet layouts, rotation keeps state | ✅ On the finished screens; still needed on the missing ones |
| Voice commands on the main screens | ❌ No mic button anywhere yet; only `FakeVoiceService` exists |
| Report PDF (code, screenshots, components) | ❌ Not started |
| Git tag `MS1` | ❌ No tags yet |

---

## 3. Steps per part

Each step is done on its own branch with its own pull request, like before.

### Part 1 – Auth, Profile, Theme and Voice

- [ ] **Mic button widget** for voice commands, in `lib/core/voice/` (for example
      `VoiceCommandButton`). For Milestone 1 it only needs to show the button and a
      "Listening…" state; the real `speech_to_text` can come in Milestone 2.
- [ ] Put the mic button on **Home**.
- [ ] Give the button to the other owners so they place it on their main screens:
      Game Setup (Part 2), Question (Part 3), Arena (Part 4).
- [ ] Screenshots of Splash, Login, Register, Forgot password, Home and the Profile tab:
      light + dark, phone + tablet.
- [ ] List the components used in each of your layouts (for example `Scaffold`, `AppBar`,
      `LayoutBuilder`, `GridView`, `Card`, `TextFormField`, `FilledButton`).

### Part 2 – Networking and Question Supply

- [ ] **Game Setup screen** (`lib/features/setup/views/`), replacing the placeholder in
      `lib/app/router.dart`:
  - category list (fake categories are fine for now),
  - difficulty: any / easy / medium / hard,
  - number of questions (5–50),
  - 2–4 player name fields for pass-and-play,
  - "Start" button and the mic button.
- [ ] **Tablet/landscape layout**: categories on the left, options on the right.
- [ ] Rotation keeps what the player typed and picked (keep it in the view-model, not the widget).
- [ ] Only theme colours, text styles and spacing.
- [ ] Widget test for both layouts.
- [ ] Screenshots (light + dark, phone + tablet) and the list of components.

### Part 3 – Game Engine

- [ ] **Question screen** (`lib/features/game/views/`), replacing the placeholder:
  - question number (3 / 10), the question, **4 answer options**,
  - countdown timer, current score and streak,
  - lifeline buttons **50/50** and **Skip**,
  - mic button and "read aloud" button.
- [ ] **Answer options in 1 column on phones, a 2×2 grid on tablets or in landscape.**
- [ ] **Rotation must not lose the game state or the timer**: keep the time left in the
      view-model (or as an end time), never as a counter inside the widget.
- [ ] **Results & Review screen**, replacing the placeholder: final score, each answer with
      the correct one, time taken.
- [ ] Only theme colours (correct/wrong colours too: use the colour scheme or a theme extension).
- [ ] Widget tests for both layouts.
- [ ] Screenshots (light + dark, phone + tablet) and the list of components.

### Part 4 – Database, Sync and Leaderboards

- [ ] **Fix the theme breach** in `lib/features/leaderboard/views/leaderboard_tab.dart`
      (around lines 117–140): the gold/silver/bronze medal colours (`Color(0xFF…)`),
      `Colors.black87` and the bold `TextStyle` for "my row" must come from the theme
      (for example a small medal theme extension in `lib/core/theme/`).
- [ ] Place Part 1's mic button in the Arena app bar when it exists.
- [ ] Screenshots of the Arena screen (Leaderboard and History & Stats tabs): light + dark,
      phone (`TabBar`) + tablet (`NavigationRail`).
- [ ] List the components used (for example `TabBar`, `TabBarView`, `NavigationRail`,
      `SegmentedButton`, `ListTile`, `Chip`, `BarChart`, `LineChart`).

### Part 5 – Challenges, Packs and Notifications

- [ ] **Challenges tab** (`ChallengesTab` widget), swapped into
      `lib/features/arena/views/arena_screen.dart` in place of `_ComingSoon`
      (one-line change in the shared screen, through a pull request):
      sent and received challenges.
- [ ] **Question Packs screen**, replacing the placeholder: "My packs" and "Imported packs",
      "New pack" and "Import by code" buttons; each pack with title, number of questions,
      Play / Edit / Share.
- [ ] **Pack editor** (`/packs/edit/:id`): question text, 4 options, the correct answer.
- [ ] **New challenge** and **Challenge detail** screens, replacing the placeholders.
- [ ] **Tablet/landscape layout** for packs: list on the left, editor on the right.
- [ ] Rotation keeps the text typed in the editor.
- [ ] Widget tests for both layouts.
- [ ] Screenshots (light + dark, phone + tablet) and the list of components.

---

## 4. Not related to any part

These items are not in any part plan, or every part shares them. The team has to decide who
does them. A suggested owner is given for each, but it is only a suggestion.

| Item | Why it belongs to no part | Suggestion |
|------|---------------------------|------------|
| **"Taken by" column in the README is empty** | Nobody has written their name next to their part. The work statement and the demo depend on it. | Whole team, now. |
| **Milestone 1 deadline** | The task PDF gives no date. | Check LMS / ask the instructor. |
| **Word file with the Dart code copied in** | The part plans give Part 1 "report assembly", but copying all the Dart code of every screen into the Word file is not written anywhere. | Each part pastes its own screen code; Part 1 puts it together. |
| **Shared files: `lib/app/router.dart`, `lib/app/placeholder_page.dart`, `lib/app/routes.dart`** | Shared by everyone. Parts 2, 3 and 5 each change a line in the router. | Each owner changes only their own route line, in their own PR. Delete `placeholder_page.dart` once no route uses it. |
| **One check of the whole app for hard-coded colours and text styles** | Each part checks its own files, but nobody checks the whole app before submitting. | One person runs a search for `Colors.`, `Color(0x`, `TextStyle(` and `fontSize:` outside `lib/core/theme/` after everything is merged. |
| **Same emulators for screenshots** | Screenshots should look consistent (same phone size, same tablet size). | Agree on one phone emulator and one tablet emulator (for example Pixel 7 and Pixel Tablet). |
| **Submitting the PDF on LMS** | Not given to anyone; the PDF says submit on LMS. | Each member uploads it (final delivery requires individual uploads too). |
| **Creating the `MS1` tag** | Part 1's plan lists "create the Git tags", so it is Part 1, but it must wait until every Milestone 1 PR is merged. | Part 1, after the last merge. |

---

## 5. Order of work and final checklist

1. Whole team: fill in the "Taken by" column in `README.md`, find the deadline, agree on the emulators.
2. Part 1: the mic button widget first, because Parts 2, 3 and 4 place it on their screens.
3. In parallel:
   - Part 2: Game Setup.
   - Part 3: Question and Results & Review.
   - Part 4: medal colours fix.
   - Part 5: Challenges tab, Question Packs, pack editor, challenge screens.
4. Every part: merge into `main` through a PR, then take screenshots and list the components.
5. One person: check the whole app for hard-coded colours and text styles.
6. Part 1: put the Word file together → PDF.
7. Part 1: create the `MS1` tag on `main` and push it:
   ```
   git tag -a MS1 -m "Milestone 1"
   git push origin MS1
   ```
8. Submit the PDF on LMS.

Before tagging, check:

- [ ] No `PlaceholderPage` or `_ComingSoon` is left in the app.
- [ ] Every screen has a phone and a tablet/landscape layout, and rotating keeps its state.
- [ ] Every screen looks right in both light and dark themes.
- [ ] A mic button is on the main screens (Home, Setup, Question, Arena).
- [ ] `flutter analyze` shows no issues and `flutter test` passes.
- [ ] The PDF has the code, screenshots of every page and the components of each layout.
