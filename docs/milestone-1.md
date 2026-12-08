# Milestone 1 – Steps to Finish

What is left before we can submit Milestone 1, who does each step, and what belongs to no part.
Status checked on 8 December 2026, on `main` after PR #19.

**Since the last check (PR #14):**

- PR #16 (Part 4): medal colours moved into the theme. The whole app now has no hard-coded colours or text styles.
- PR #17 (Part 1): voice commands and the mic button, placed on Home.
- PRs #18 and #19 (Part 5):
  - Challenges tab;
  - Question Packs list and pack editor;
  - New challenge and Challenge detail screens;
  - tablet layout for the packs.
- Screenshots of every finished screen taken on the emulator (see section 2).
- Part 3 (branch `p3/milestone-1`): Question, Pass the phone and Results & Review screens, with
  the game engine behind them (scoring, lifelines, state machine, deadline timer), widget tests,
  screenshots and the report section (`docs/part-3-ms1-report.md`).

**What is still missing:**

- The report and the `MS1` tag.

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
| 2 | Home (daily challenge, streak, 4 game modes, mic button) | Part 1 | ✅ Done (PR #17 added the mic) |
| 3 | Game Setup | Part 2 | ✅ Done (phone + tablet layouts, rotation tested) |
| 4 | Question (+ Pass the phone) | Part 3 | ✅ Done (`p3/milestone-1`) |
| 5 | Results & Review | Part 3 | ✅ Done (`p3/milestone-1`) |
| 6 | Arena – Leaderboard tab | Part 4 | ✅ Done (medal colours fixed in PR #16) |
| 6 | Arena – History & Stats tab | Part 4 | ✅ Done |
| 6 | Arena – Challenges tab (sent and received) | Part 5 | ✅ Done (PR #18) |
| 6 | Arena – Profile & Settings tab | Part 1 | ✅ Done |
| 7 | Question Packs (list + editor) | Part 5 | ✅ Done (PRs #18, #19) |
| – | New challenge, Challenge detail | Part 5 | ✅ Done (PR #18) |

**All 10 screens are done.** No route uses `PlaceholderPage` any more, so it was deleted.

| Rule | Status |
|------|--------|
| Light and dark Material 3 themes, saved and restored | ✅ Done (Part 1, PR #10) |
| No hard-coded colours or text styles in widgets | ✅ Clean: `Colors.`, `Color(0x`, `TextStyle(` and `fontSize:` appear only in `lib/core/theme/` (checked again 8 Dec, after Parts 2 and 3) |
| Phone + tablet layouts, rotation keeps state | ✅ On every screen |
| Voice commands on the main screens | ✅ `VoiceCommandButton` (PR #17) is on Home, Setup and Arena; Question has a mic that answers by voice, plus "read aloud" |
| Screenshots | ✅ Every screen, phone + tablet, light + dark (100 files, see below) |
| Report PDF (code, screenshots, components) | ⚠️ Word draft in `docs/report/Quiz-Arena-MS1-Report.docx`: all 10 screens with their screenshots, components per layout and the Dart layout code (106 pages), names and IDs on the cover and the work of each member in section 6. Still to do: rewrite the descriptions in our own words, fill in group / date, then convert to PDF |
| Git tag `MS1` | ✅ Created on `main` after PR #28 |

**Screenshots taken on 8 December** (in `docs/screenshots/`, named
`<device>-<theme>-<number>-<screen>.png`).

- **Emulators:**
  - Phone: `Medium_Phone_API_36.1`, 1080×2400.
  - Tablet: the same emulator set to 1600×2560 at density 320.
- **What each set covers:**

| Set | Screens |
|-----|---------|
| Phone, light | splash, login, register, forgot password, home, the 4 Arena tabs |
| Phone, dark | the same as phone light |
| Tablet, light | splash, login, register, forgot password, home, the 4 Arena tabs, log-out dialog |
| Tablet, dark | splash, login, register, forgot password, home, the 4 Arena tabs, home in landscape |
| All four sets | Game Setup solo (`09`) and pass & play with 3 players (`09b`), home as a guest (`04b`), Question Packs (`10`), pack editor (`11`), New challenge (`12`), Challenge detail (`13`), leaderboard with medals (`05b`) |

- **Rendered from the widgets instead of the emulator** (logical pixels, no status bar):
  - New challenge and Challenge detail: they need a signed-in account, and the emulator was a guest.
  - Dark splash, login and forgot password, and tablet dark register: a guest cannot get back to the auth screens.
  - Leaderboard with medals: rendered with sample players, because the live board had no scores.
- **Tablet landscape:** home (dark) and Game Setup (light and dark).
- **Part 3's screens** (`14` Question, `14b` after 50/50, `14c` answered, `15` Pass the phone,
  `16` Results, `16b` pass-and-play ranking, and `*-landscape-*-14-question`) are also rendered from
  the widgets, at the emulator's pixel sizes, because the running timer can't be frozen on a device.

---

## 3. Steps per part

Each step is done on its own branch with its own pull request, like before.

### Part 1 – Auth, Profile, Theme and Voice

- [x] **Mic button widget**: `VoiceCommandButton` in `lib/core/voice/` (PR #17).
- [x] Put the mic button on **Home** (PR #17).
- [ ] Tell the other owners to add it to their main screens' app bar:
      `actions: const [VoiceCommandButton()]`. Screens: Game Setup (Part 2, done), Arena (Part 4, done).
      Question (Part 3) has its own mic that answers the question instead, so a voice command
      can't leave a match by surprise.
- [x] Screenshots of Splash, Login, Register, Forgot password, Home and the Profile tab
      (light; Home and Profile also dark; phone + tablet).
- [x] Dark screenshots of Splash, Login, Register and Forgot password.
- [x] List the components used in each of your layouts (done in the Word report, section 4) (for example `Scaffold`, `AppBar`,
      `LayoutBuilder`, `GridView`, `Card`, `TextFormField`, `FilledButton`).

### Part 2 – Networking and Question Supply

- [x] **Game Setup screen** (`lib/features/setup/views/`), replacing the placeholder in
      `lib/app/router.dart`:
  - category list (fake categories are fine for now),
  - difficulty: any / easy / medium / hard,
  - number of questions (5–50),
  - 2–4 player name fields for pass-and-play,
  - "Start" button and the mic button.
- [x] **Tablet/landscape layout**: categories on the left, options on the right.
- [x] Rotation keeps what the player typed and picked (keep it in the view-model, not the widget).
- [x] Only theme colours, text styles and spacing.
- [x] Widget test for both layouts (`test/features/setup/setup_screen_test.dart`).
- [x] Screenshots (light + dark, phone + tablet, tablet landscape), taken on the emulator
      on 8 Dec and added to the Word report (section 4).
- [x] The list of components (`docs/part-2-ms1-report.md`).

### Part 3 – Game Engine

- [x] **Question screen** (`lib/features/game/views/`), replacing the placeholder:
  - question number (3 / 10), the question, **4 answer options**,
  - countdown timer, current score and streak,
  - lifeline buttons **50/50** and **Skip**,
  - mic button and "read aloud" button.
- [x] **Answer options in 1 column on phones, a 2×2 grid on tablets or in landscape.**
- [x] **Rotation must not lose the game state or the timer**: keep the time left in the
      view-model (or as an end time), never as a counter inside the widget.
      (`GameViewModel` keeps the deadline and is created at the `/game` route.)
- [x] **Results & Review screen**, replacing the placeholder: final score, each answer with
      the correct one, time taken. (Plus the pass-and-play ranking.)
- [x] Only theme colours (correct/wrong colours too: use the colour scheme or a theme extension).
      (`AnswerColors` theme extension in `lib/core/theme/answer_colors.dart`.)
- [x] Widget tests for both layouts.
- [x] Screenshots (light + dark, phone + tablet) and the list of components
      (`docs/part-3-ms1-report.md`), added to the Word report (sections 4.7–4.9).

Also done: the Pass the phone view, the scoring, 50/50 and Skip, the state machine and
"Leave the game?". Part 3 has nothing left for Milestone 1. Saving matches in SQLite and sending
scores and challenge results belong to Milestone 2.

### Part 4 – Database, Sync and Leaderboards

- [x] **Fix the theme breach** in the Leaderboard tab. The medal colours now live in the
      `MedalColors` theme extension (`lib/core/theme/medal_colors.dart`), with light and dark
      versions (PR #16).
- [x] Place `VoiceCommandButton` in the Arena app bar, on phone and tablet.
- [x] Screenshots of the Arena screen (all 4 tabs): light + dark,
      phone (`TabBar`) + tablet (`NavigationRail`).
- [x] Leaderboard screenshots with medals (`*-05b-leaderboard-medals-sample-data.png`).
      They are rendered with sample players, because Firestore has no scores yet; replace them
      with real-app shots once games can be played.
- [x] Fixed: the rank numbers on the medals were unreadable in the dark theme.
- [x] Components, layouts and Dart files for the report: `docs/part-4-ms1-report.md`.

Part 4 has nothing left for Milestone 1. Its remaining work (integration test, real history)
waits on Part 3's game screens and belongs to Milestone 2.

### Part 5 – Challenges, Packs and Notifications

- [x] **Challenges tab** (`ChallengesTab`) in the Arena, sent and received (PR #18).
- [x] **Question Packs screen** (PR #18).
- [x] **Pack editor** (`/packs/edit/:id`): question text, 4 options, the correct answer (PR #18).
- [x] **New challenge** and **Challenge detail** screens (PR #18).
- [x] **Tablet/landscape layout** for packs: list on the left, editor on the right (PR #19).
- [ ] Check that rotation keeps the text typed in the editor (turn the device mid-edit).
- [x] Widget tests: `question_packs_screen_test`, `pack_editor_screen_test`,
      `challenge_screens_test`.
- [x] Screenshots of Packs, pack editor, New challenge and Challenge detail
      (light + dark, phone + tablet). The Challenges tab is already done.
- [x] The list of components (in the Word report, section 4).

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
| **One check of the whole app for hard-coded colours and text styles** | Each part checks its own files, but nobody checks the whole app before submitting. | Passed on 8 Dec after PR #19. Run the search for `Colors.`, `Color(0x`, `TextStyle(` and `fontSize:` outside `lib/core/theme/` again after Parts 2 and 3 merge. |
| **Same emulators for screenshots** | Screenshots should look consistent (same phone size, same tablet size). | The screenshots so far use `Medium_Phone_API_36.1` (1080×2400) and the same emulator at 1600×2560 / density 320 for tablet (`adb shell wm size 1600x2560`, `adb shell wm density 320`; `wm size reset` / `wm density reset` to go back). Use the same so they match. |
| **Submitting the PDF on LMS** | Not given to anyone; the PDF says submit on LMS. | Each member uploads it (final delivery requires individual uploads too). |
| **Creating the `MS1` tag** | Part 1's plan lists "create the Git tags", so it is Part 1, but it must wait until every Milestone 1 PR is merged. | Part 1, after the last merge. |

---

## 5. Order of work and final checklist

1. Whole team: fill in the "Taken by" column in `README.md` and find the deadline.
2. ~~Part 1: the mic button widget~~ (done, PR #17).
3. In parallel:
   - ~~Part 2: Game Setup (with `VoiceCommandButton` in its app bar)~~ (done, with screenshots).
   - ~~Part 3: Question and Results & Review (with a mic on Question)~~ (done, `p3/milestone-1`).
   - ~~Part 4: `VoiceCommandButton` in the Arena app bar; a Leaderboard screenshot with medals~~ (done).
   - Part 5: the remaining screenshots; check rotation in the pack editor.
     (~~Challenges tab, Question Packs, pack editor, challenge screens~~ done, PRs #18, #19.)
   - Part 1: dark screenshots of Splash and the auth screens.
4. Every part: merge into `main` through a PR, then take screenshots and list the components.
5. One person: check the whole app again for hard-coded colours and text styles
   (clean on 8 Dec, also after Part 3; re-check after Part 2 merges).
6. Part 1: put the Word file together → PDF.
7. Part 1: create the `MS1` tag on `main` and push it:
   ```
   git tag -a MS1 -m "Milestone 1"
   git push origin MS1
   ```
8. Submit the PDF on LMS.

Before tagging, check:

- [x] No `PlaceholderPage` or `_ComingSoon` is left in the app.
- [ ] Every screen has a phone and a tablet/landscape layout, and rotating keeps its state.
- [ ] Every screen looks right in both light and dark themes.
- [x] A mic button is on the main screens (Home, Setup, Question, Arena).
- [ ] `flutter analyze` shows no issues and `flutter test` passes.
- [ ] The PDF has the code, screenshots of every page and the components of each layout.
