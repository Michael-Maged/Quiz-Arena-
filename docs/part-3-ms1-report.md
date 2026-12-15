# Part 3 – Milestone 1 report section

Screen 4, **Question**, and screen 5, **Results & Review**, plus the **Pass the phone** view
shown between players in pass-and-play.

These sections are in the Milestone 1 Word file (`docs/report/Quiz-Arena-MS1-Report.docx`,
sections 4.7 to 4.9, and the code in Appendix A). Use the screenshots in
`docs/screenshots/` with names starting `*-14-`, `*-14b-`, `*-14c-`, `*-15-`, `*-16-` and `*-16b-`.

This file was updated during Milestone 2 and describes the code as it is now. The Word file was not
changed. What is new is listed in section 7.

---

## 1. Dart files

| File | What it is |
|------|------------|
| `lib/features/game/views/question_screen.dart` | The Question screen: app bar, phone / tablet / landscape layouts |
| `lib/features/game/views/widgets/answer_option.dart` | One answer button (A–D), used by both layouts |
| `lib/features/game/views/widgets/question_panels.dart` | Timer bar, score and streak chips, question card, 50/50 and Skip |
| `lib/features/game/views/widgets/voice_answer_buttons.dart` | "Read aloud" and the mic button that answers by voice |
| `lib/features/game/views/widgets/safe_voice.dart` | Speak and stop calls that only log a failure |
| `lib/features/game/views/pass_phone_screen.dart` | "Pass the phone to Sara" between pass-and-play players |
| `lib/features/game/game_providers.dart` | Registers the match tables, provides `MatchRepository`; `GamePage` creates the `GameViewModel` at the `/game` route |
| `lib/features/game/view_models/game_view_model.dart` | The match: questions, deadline timer, scores, lifelines, turns; saves and sends it at the end |
| `lib/features/game/data_sources/match_tables.dart` | The `matches` and `match_answers` tables |
| `lib/features/game/repositories/match_repository.dart` | Saves a match in one transaction and loads it by its ID |
| `lib/features/game/models/finish_status.dart` | What could not be saved or sent, for the Results screen |
| `lib/features/game/logic/scoring.dart` | Base points, time bonus, streak multiplier |
| `lib/features/game/logic/lifelines.dart` | 50/50 (never hides the correct answer) and Skip, once each |
| `lib/features/game/logic/game_state.dart` | The state machine: setup → playing ⇄ passingPhone → finished |
| `lib/features/results/views/results_screen.dart` | Results & Review: summary, ranking, review list, buttons, failure messages |
| `lib/features/results/view_models/results_view_model.dart` | The finished match (given, or loaded by its ID) and the player shown in the review |
| `lib/core/theme/answer_colors.dart` | Correct (green) / wrong (red) colours as a theme extension |

---

## 2. Layouts

### Question screen

- **Phone portrait (narrower than 600 dp):** timer bar, score and streak at the top; the question
  card; the four options **in one column**; 50/50 and Skip at the bottom.
- **Tablet portrait (600 dp or wider, taller than wide):** the same top part, then the options in a
  **2×2 grid**, then 50/50 and Skip.
- **Landscape, phone or tablet (600 dp or wider, wider than tall):** timer, score, question and
  lifelines on the left; the **2×2 grid** on the right.
- The choice is made with `LayoutBuilder`. The `AnswerOption` widget is built once and used in both
  the column and the grid.
- After answering, the correct option turns green and a wrong pick turns red for 1.5 s, then the
  next question appears. An option removed by 50/50 keeps its place (invisible), so nothing jumps.

### Results & Review

- **Phone:** one scrolling column: summary card, the ranking (pass-and-play only), then the review
  of every question.
- **Tablet / landscape:** summary and ranking on the left, a `VerticalDivider`, the review on the
  right.
- "Home" and "Play again" stay at the bottom on both layouts. A challenge or the daily challenge
  only shows "Home", because playing it again would not count. So does a pack match opened from
  History, because the pack's questions are not saved with the match.
- **Opened from History:** the match is loaded by its ID. The screen shows a loading indicator, then
  the result, "Match not found", or an error with "Try again".

### Rotation

- **The timer survives rotation.** `GameViewModel` keeps the question's **deadline**
  (`now + 20 s`), never a "seconds left" counter. One `Timer.periodic` (every 100 ms) works out the
  time left from the deadline and notifies the screen.
- **The view-model is above the layout switch.** It is created once by `GamePage`, a
  `ChangeNotifierProvider` at the `/game` route. Turning the device only rebuilds `QuestionScreen`;
  the question, the score, the streak, the used lifelines, the hidden 50/50 options and the deadline
  all stay. A widget test turns a phone to landscape and back in the middle of a question and checks
  all of them.
- On Results, the player chosen in the ranking lives in `ResultsViewModel`, so rotating keeps it.

### Voice

- **Reading aloud:** when voice is on, each question is read once when it appears. Rotating does not
  read it again. In pass-and-play it is read after the next player taps Ready, never on the "Pass the
  phone" screen.
- **Answering:** while the mic listens, its button is filled with the primary colour and no message
  covers 50/50 and Skip. "Sorry, say A, B, C or D" still covers them on phones, for 3 s.
- **Stopping:** speech stops when the question is answered, skipped or out of time, when the match
  ends, and when the player leaves. Listening ends at the same moments, and anything heard later is
  ignored.
- The app still uses `FakeVoiceService`, which prints the text instead of speaking. Real speech and a
  real mic are not verified.

---

## 3. Components used

### Question screen (`QuestionScreen`)

| Component | Used for |
|-----------|----------|
| `Scaffold`, `SafeArea` | Page structure |
| `AppBar` | "Question 3 / 10", close button, read aloud, mic |
| `IconButton` | Close (leave the game), read aloud |
| `VoiceAnswerButton` (`IconButton` / `IconButton.filled`) | Answer by voice; filled while listening |
| `PopScope`, `AlertDialog`, `TextButton`, `FilledButton` | "Leave the game?" on back or close |
| `ChangeNotifierProvider`, `context.watch` | `GameViewModel` above the layout switch |
| `LayoutBuilder` | Phone column, tablet grid or landscape split |
| `LinearProgressIndicator`, `ClipRRect`, `Icon` | Countdown bar (turns to the error colour at 5 s) |
| `Chip`, `Wrap` | Score, streak with its multiplier, whose turn it is |
| `Card` (`QuestionCard`) | Difficulty, question text, "+315 points" / "Wrong answer" |
| `Card`, `InkWell`, `CircleAvatar` (`AnswerOption`) | One answer: letter, text, ✓ / ✗ |
| `Opacity`, `IgnorePointer`, `ExcludeSemantics` | Options removed by 50/50 keep their place |
| `AbsorbPointer` | Ignores the second tap of a double tap on Ready |
| `Semantics` | Screen-reader labels for the options, the timer and the listening mic |
| `OutlinedButton.icon` (`LifelineBar`) | 50/50 and Skip, greyed out once used |
| `ListView`, `SingleChildScrollView` | Scrolling on small screens |
| `Row`, `Column`, `Expanded`, `Flexible`, `ConstrainedBox`, `Align`, `Center` | 2×2 grid and the panes |
| `CircularProgressIndicator`, `FilledButton.tonal` | Loading the questions, "Try again" |
| `SnackBar` | "Sorry, say A, B, C or D", "Voice is off…" (3 s each) |

### Pass the phone (`PassPhoneView`)

| Component | Used for |
|-----------|----------|
| `CircleAvatar`, `Icon` | Phone illustration |
| `Text` | "Player 2 of 3", "Pass the phone to Sara", explanation |
| `FilledButton.icon` | "I'm Sara, ready" (starts her timer) |
| `Center`, `SingleChildScrollView`, `ConstrainedBox`, `Column` | Centred layout, max 480 dp wide on tablets |

### Results & Review (`ResultsScreen`)

| Component | Used for |
|-----------|----------|
| `Scaffold`, `AppBar`, `IconButton` | Page structure, Home button |
| `ChangeNotifierProvider` (`ResultsPage`) | `ResultsViewModel` above the layout switch |
| `LayoutBuilder`, `Row`, `VerticalDivider` | Single column or two panes |
| `Card` (summary) | Player, final score, accuracy bar, stats |
| `LinearProgressIndicator` | Accuracy |
| `Icon`, `Text` (`_Stat`) | Correct out of total, accuracy %, total time |
| `Card`, `ListTile`, `CircleAvatar` (ranking) | Pass-and-play ranking with gold / silver / bronze (`MedalColors`); tap to review a player |
| `Card`, `CircleAvatar` (review) | One question: ✓ / ✗ / skipped / time ran out, your answer, the correct answer, time, points |
| `ListView` | Scrolling review |
| `OutlinedButton.icon`, `FilledButton.icon` | Home, Play again |
| `CircularProgressIndicator`, `FilledButton.tonal` | Loading a saved match, "Try again" |
| `SnackBar` | The match could not be saved, or the score or challenge result could not be sent |

---

## 4. Theming

- **No hard-coded styling.** No widget in these files has a hard-coded colour, text style or font size.
  - Colours come from `Theme.of(context).colorScheme`.
  - Text styles come from `textTheme`.
  - Spacing comes from `context.spacing`.
  - The answer colours come from `context.answerColors`; the ranking medals from `context.medals`.
- **`AnswerColors`** is a `ThemeExtension` (like Part 4's `MedalColors`), because the colour scheme
  has no "success" green:
  - **Light:** soft green and red containers with dark text.
  - **Dark:** deep green and red with light text.
  - Each colour has an `on…` partner, so the text and the ✓ / ✗ stay readable in both themes.
- The timer bar uses `colorScheme.primary`, and `colorScheme.error` for the last 5 seconds.
- The whole app was searched for `Colors.`, `Color(0x`, `TextStyle(` and `fontSize:` outside
  `lib/core/theme/` after these screens were added: nothing was found.

---

## 5. Screenshots for this part

| File | Shows |
|------|-------|
| `{phone,tablet}-{light,dark}-14-question.png` | Question 3 / 10 with 12 s left, score and streak |
| `{phone,tablet}-{light,dark}-14b-question-fifty-fifty.png` | After 50/50: two wrong options gone, 50/50 greyed out |
| `{phone,tablet}-{light,dark}-14c-question-answered.png` | A wrong pick in red, the correct answer in green |
| `{phone,tablet}-landscape-{light,dark}-14-question.png` | Landscape: question left, 2×2 grid right |
| `{phone,tablet}-{light,dark}-15-pass-the-phone.png` | Pass-and-play, between two players |
| `{phone,tablet}-{light,dark}-16-results.png` | Solo results: score, 7 / 10, time, review |
| `{phone,tablet}-{light,dark}-16b-results-pass-and-play.png` | Pass-and-play ranking with medals |

### How they were made

- **Rendered from the real widgets** (`QuestionScreen`, `PassPhoneView`, `ResultsScreen`) in a
  Flutter test with the Roboto and Material Icons fonts loaded, like the other rendered screenshots.
- **Same pixel sizes as the emulator screenshots:** phone 1080×2400 (412×915 dp at 2.625), tablet
  1600×2560 (800×1280 dp at 2).
- **Why not the emulator:** the timer would keep running, so a frozen moment such as "12 s left"
  or the 1.5 s correct / wrong colours can't be captured. A test clock holds the time still.
- **Sample data:** the questions and the results are sample data. The real Open Trivia questions
  (Part 2) come later.
- **No screenshots yet:** the listening mic, the failure messages and the loading, not-found and error
  states of Results.
- **No status bar:** they have none, because they are not taken on a device.

---

## 6. Tests

| Test file | What it checks |
|-----------|----------------|
| `test/features/game/scoring_test.dart` | Every row of the scoring table and the 315-point example |
| `test/features/game/lifelines_test.dart` | 50/50 over 1000 seeds: always 2 options, never the correct one; once per match |
| `test/features/game/game_state_test.dart` | Every allowed and refused state change |
| `test/features/game/game_view_model_test.dart` | Full games with a fake clock: streaks, timeouts, skip, 50/50, pass-and-play turns and ranking; saving and sending once at the end, and each failure |
| `test/features/game/question_screen_test.dart` | 1 column on phones, 2×2 grid on tablets and in landscape; answer colours; rotation keeps question, score, streak and time left; reading aloud, stopping the voice and the mic; leaving |
| `test/features/game/game_edge_cases_test.dart` | Double taps, an answer at the deadline, rotating during the reveal, leaving |
| `test/features/game/match_tables_test.dart` | Both tables, their indexes and exact column names |
| `test/features/game/match_repository_test.dart` | Save and load, saving twice, a failure rolls everything back |
| `test/features/game/game_providers_test.dart` | The tables are registered in the right order; `GamePage` finds what it needs |
| `test/features/results/results_view_model_test.dart` | Ranking, the reviewed player, "Play again" rules, skipped vs time ran out |
| `test/features/results/results_screen_test.dart` | Phone and tablet layouts, review rows, ranking with medals, buttons |
| `test/features/results/results_by_id_test.dart` | A saved match opened by its ID: loading, result, not found, try again |
| `test/features/results/results_finish_message_test.dart` | The message for each failure, also when it comes late; none when all went well |
| `test/core/theme/answer_colors_test.dart` | Both themes carry their answer colours |

---

## 7. What changed after Milestone 1

- **Saving:** a finished match and all its answers are saved in `matches` and `match_answers`, in one
  transaction.
- **Finish steps:** save the match, submit the score, send the challenge result. They run once, and
  if one fails the others still run.
- **History:** tapping a match opens its Results by ID.
- **Failure messages:** Results says when the match could not be saved, or the score or challenge
  result could not be sent.
- **Voice:** questions are read aloud automatically, and speech and listening stop when they should.
- **Mic:** the button shows that it is listening. The old message covered Skip on phones.
- **Stray taps:** a tap right after Skip, or the second tap on Ready, no longer counts for the next
  question.
- **Quitting:** a match the player quit is never saved or sent.

---

## 8. Left for Milestone 2

### Done

- **Save each match and its answers** in one transaction: `match_tables.dart`,
  `match_repository.dart`.
- **Open Results from History** by match ID: `results_screen.dart`, `results_view_model.dart`, and the
  `/results` route in `lib/app/router.dart`.
- **Submit the score** (solo and daily, signed-in players) and **send the challenge result**:
  `game_view_model.dart`.
- **Read each question aloud** when voice is on: `question_screen.dart`.

### Still open

- **Part 1:** replace `FakeVoiceService` with the real voice service (`auth_providers.dart`). Its
  `stop()` should also end listening, because `VoiceService` has no other way to cancel it.
- **Part 2:** replace `FakeTriviaRepository` with the real Open Trivia questions
  (`setup_providers.dart`).
- **Part 5:** replace `FakeChallengeRepository` with the real one (`packs_providers.dart`). Until then
  a challenge result is only kept in memory.
- **Part 3:** try a full game on a real phone: saving in the encrypted database, speech and the mic.
  Not verified yet.
