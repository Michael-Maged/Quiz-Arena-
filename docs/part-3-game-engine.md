# Part 3 – Game Engine

## In one sentence

You build **the game itself**: showing questions with a countdown, scoring answers, lifelines,
pass-and-play turns, and the results and review screen, all saved to the local database.

---

## 1. What you own

**Screens**
| Screen | What is on it |
|--------|---------------|
| Question | Question number (3 / 10), the question, **4 answer options**, countdown timer, current score and streak, lifeline buttons (**50/50**, **Skip**), mic button, "read aloud" button. |
| Pass the phone | Between players in pass-and-play: "Pass the phone to **Sara**", then a "Ready" button. Hides the question so the next player can't see it early. |
| Results & Review | Final score, correct answers out of total, total time; a list of every question with the player's answer, the correct one and the time taken. For pass-and-play, a ranking of the players. Buttons: "Play again", "Home". |

**Folders**
```
lib/features/game/      views/question_screen.dart, views/pass_phone_screen.dart,
                        view_models/game_view_model.dart,
                        logic/scoring.dart, logic/lifelines.dart, logic/game_state.dart,
                        repositories/match_repository.dart, data_sources/match_tables.dart
lib/features/results/   views/results_screen.dart, view_models/results_view_model.dart
lib/features/game/game_providers.dart
```

---

## 2. What you give and what you use

**You give**
- The `/game` route, which takes a `GameConfig`. Parts 1 (daily challenge) and 5 (packs, challenges) start games through it with `presetQuestions`.
- The `matches` and `match_answers` tables. Part 4 **reads** them for history and stats (read-only).

**You use** (fakes until the real ones are ready)
- `TriviaRepository` (Part 2): gets the questions when `presetQuestions` is empty.
- `ScoreSubmitter` (Part 4): queues the score for the leaderboard after a match.
- `ChallengeRepository` (Part 5): sends the result when the game was a friend challenge.
- `VoiceService` (Part 1): reads the question aloud and understands spoken answers.

> With `FakeTriviaRepository` you can build and test the **whole game** without waiting for anyone.

---

## 3. Step-by-step plan

### Shared setup (with the team)
- [ ] Agree on the `GameConfig`, `AnswerRecord` and `MatchResult` fields with the team.
- [ ] Agree on your two table schemas (section 4) with Part 4, because Part 4 reads them.

### Screens and layouts (Requirement #1)
- [ ] Question screen with fake questions:
  - **phone (portrait)**: options in **one column**;
  - **tablet or landscape**: options in a **2×2 grid**.
  Use `LayoutBuilder` / `MediaQuery.orientationOf(context)`, and build the answer button once (`AnswerOption` widget) and reuse it in both layouts.
- [ ] Timer bar (`LinearProgressIndicator`) + seconds left, score, streak, lifeline buttons.
- [ ] Results & Review screen with a fake result.
- [ ] Pass-the-phone screen.
- [ ] Colours for correct/wrong answers come from the theme (`colorScheme.primary` / `colorScheme.error`, or a theme extension from Part 1).
- [ ] Screenshots in both themes, phone + tablet.

### The engine (Requirements #2, #3)
- [ ] `GameViewModel` with the state machine (section 5).
- [ ] Scoring, time bonus, streaks (section 5).
- [ ] 50/50 and skip.
- [ ] Timer that **survives rotation** (section 5).
- [ ] Your two tables (section 4) registered with `AppDatabase`; `MatchRepository.saveMatch(...)` saves a match and all its answers in **one transaction**.
- [ ] Results screen loads the saved match by its ID.

### Pass-and-play, voice and finishing
- [ ] **Pass-and-play** (section 5).
- [ ] After a match: save the match → `ScoreSubmitter.submit(result)` (solo and daily only) → if `challengeId != null`, `ChallengeRepository.submitChallengeResult(...)`.
- [ ] **Voice**: when a question appears (if voice is on), read "Question: ... A: ... B: ... C: ... D: ...". Mic button → `VoiceService.listen()` → `parseAnswer(...)` → select that answer. If the answer is not understood, say "Sorry, say A, B, C or D".
- [ ] Stop speaking and listening when the timer ends or the player answers.
- [ ] Ask "Leave the game?" when pressing back during a match.
- [ ] Tests (section 6) and report sections (section 7).

---

## 4. Data – your SQLite tables

```sql
CREATE TABLE matches (
  id              TEXT PRIMARY KEY,       -- UUID created on the device
  player_uid      TEXT,
  mode            TEXT NOT NULL,          -- solo / passAndPlay / challenge / pack / daily
  category_id     INTEGER,
  difficulty      TEXT,
  question_count  INTEGER NOT NULL,
  challenge_id    TEXT,
  pack_id         TEXT,
  started_at      INTEGER NOT NULL,
  finished_at     INTEGER NOT NULL
);
CREATE INDEX idx_matches_player_time ON matches(player_uid, finished_at DESC);

CREATE TABLE match_answers (
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  match_id        TEXT NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
  player_name     TEXT NOT NULL,          -- which player (pass-and-play)
  question_order  INTEGER NOT NULL,
  question_text   TEXT NOT NULL,
  correct_answer  TEXT NOT NULL,
  chosen_answer   TEXT,                   -- NULL = skipped or time ran out
  is_correct      INTEGER NOT NULL,
  time_taken_ms   INTEGER NOT NULL,
  points          INTEGER NOT NULL
);
CREATE INDEX idx_answers_match ON match_answers(match_id);
```
The score for each player is the sum of `points`. The history list (Part 4) uses `idx_matches_player_time`.

**Why `player_uid` has no foreign key to `players(uid)`:** Part 1's `PlayersStore.save` deletes
outdated player rows (a nickname now taken by another account), and fake or guest accounts are not
always in `players`. With foreign keys switched on, a reference would make those deletes and the
match saves fail. Pass-and-play matches store `player_uid = NULL`.

---

## 5. The tricky logic explained

### The state machine
```
  setup ──start()──▶ playing ──last question answered──▶ finished
                       │  ▲
           (pass-and-play)│  │ready()
                       ▼  │
                    passingPhone
```
- `setup`: questions are loading. `start()` only works here.
- `playing`: one question at a time. Answering in any other state does nothing.
- `passingPhone`: only in pass-and-play, between players.
- `finished`: the match is saved; nothing can change any more.

Inside `playing`, each question goes **showing → answered (show correct/wrong for 1.5 s) → next**.
Write the transitions as one function `_goTo(GameState next)` that **refuses** illegal moves. That function is easy to unit-test.

### Scoring (write this in `scoring.dart`, a pure function)

| Thing | Value |
|-------|-------|
| Base points | easy **100**, medium **150**, hard **200** |
| Time bonus | **5 points for each full second left** (timer = 20 s, so up to +100) |
| Streak multiplier | 1–2 correct in a row ×**1**, 3–4 ×**1.5**, 5 or more ×**2** |
| Wrong answer or time ran out | **0** points, streak back to 0 |
| Skip (lifeline) | **0** points, streak **kept** |

`points = (base + timeBonus) × multiplier`, rounded.

**Example**: a medium question answered with 12 s left, 3rd correct answer in a row:
(150 + 12×5) × 1.5 = 210 × 1.5 = **315**.

### The timer that survives rotation
- **Don't** keep "seconds left" as a counter in the widget. When the layout switches between portrait and landscape, a counter in the widget can reset.
- **Do** keep the **deadline** (`DateTime questionDeadline = now + 20 s`) in the `GameViewModel`.
- The view-model has one `Timer.periodic(100 ms)` that computes `secondsLeft = deadline − now` and calls `notifyListeners()`. When it reaches 0 → the answer counts as "time ran out".
- The `GameViewModel` is created **above** the layout switch (a `ChangeNotifierProvider` at the `/game` route), so rotating only rebuilds the view. The state and the deadline stay.
- Cancel the timer in `dispose()`.

### 50/50 lifeline
- Removes **exactly two wrong answers**, chosen at random, **never the correct one**.
- Once per match (per player in pass-and-play).
- Give the function a `Random` parameter so tests can use a fixed seed:
  `List<String> fiftyFifty(Question q, Random r)` → the 2 options to hide.

### Skip lifeline
- Once per match. Moves to the next question, 0 points, streak kept, saved as `chosen_answer = NULL`.

### Pass-and-play
- 2–4 players play the **same questions**, one after another: Player 1 answers all questions →
  "Pass the phone to Player 2" → Player 2 answers the same questions → ... → Results with a ranking.
- Each player has their own score, streak and lifelines.
- The correct answers are **not** shown in the review until **all** players have finished.
- Pass-and-play scores are saved locally (history), but **not** sent to the online leaderboard (the players are not signed-in accounts).

---

## 6. Tests you write

| Type | Test |
|------|------|
| Unit | Scoring: every row of the scoring table + the 315 example. |
| Unit | Streak: resets on wrong and on timeout, kept on skip, multiplier steps at 3 and 5. |
| Unit | **50/50**: run it 1000 times with different seeds → never removes the correct answer, always removes exactly 2. |
| Unit | 50/50 and skip can be used only once. |
| Unit | **Game states**: setup → playing → finished; answering in `setup` or `finished` is refused; `start()` twice is refused. |
| Unit | Pass-and-play: turn order, each player's score is separate, results ranking is correct. |
| Unit | Timer: with a fake clock, time running out counts as wrong. |
| Unit | `GameViewModel` with fake repositories: a full solo game calls `ScoreSubmitter.submit` once; a challenge game calls `ChallengeRepository`. |
| Unit | `MatchRepository`: saving a match writes the match + all answers (in-memory DB). |
| Widget | Phone size → options in 1 column; tablet/landscape size → 2×2 grid. |
| Widget | Tapping an answer shows correct/wrong, then the next question. |
| Widget | "Rotating" (changing the test window size) keeps the question number and score. |

---

## 7. Report sections you write

- **Code description**: the MVVM layers (view → view-model → repository → data source) using the game as the example, the folder structure, and the state machine diagram.
- **Navigation scenarios**: for example "Home → Setup → Question ×10 → Results → Play again", "Home → Pass-and-play → ... → Results ranking", and "Notification → Challenge → Question → Results".

---

## 8. Demo day

**Show**: a solo game, with a correct answer (score + time bonus), 3 correct in a row (×1.5),
a wrong answer (streak reset), 50/50 (two wrong answers gone), skip; **rotate during a question**:
same question, same time left; the 2×2 grid in landscape; answer by voice ("option B"); the review
screen; a pass-and-play game with 2 players.

**Be ready to answer**
- Why is the deadline stored instead of a counter? What exactly happens to the widgets when the screen rotates?
- Show the state machine. What stops a player from answering after the game finished?
- Prove that 50/50 can never remove the correct answer.
- Why is the match saved in one transaction?
- How does the game know if it is a challenge, a pack or a solo game?

---

## 9. Done when

- [ ] Question screen: 1 column on phone, 2×2 on tablet/landscape; theme colours only.
- [ ] Timer and game state survive rotation.
- [ ] Scoring with time bonus and streaks matches the table.
- [ ] 50/50 always removes two wrong answers; skip works; each only once.
- [ ] setup → playing → finished enforced.
- [ ] Pass-and-play for 2–4 players with a ranking.
- [ ] Matches and answers saved; Results & Review shows every answer, the correct one and the time.
- [ ] Voice: question read aloud, answer by voice.
- [ ] All your tests pass; report sections written.
