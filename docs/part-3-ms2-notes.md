# Part 3 – Milestone 2 notes

How a match is saved, sent and shown again. The screens and the scoring are described in
`docs/part-3-ms1-report.md`.

---

## 1. What Part 3 added

- Finished matches are saved in SQLite, in the tables `matches` and `match_answers`.
- The score goes to the leaderboards, and a challenge result goes to the friend challenge.
- Results can open a saved match by its id, and says when something could not be saved or sent.
- Each question is read aloud when voice is on. Speech stops when the question ends.
- Edge cases fixed: stray double taps, and a match the player quit is never saved.

---

## 2. Data flow at the end of a match

```
QuestionScreen                       (view)
    |  the last question ends
    v
GameViewModel                        (view-model)
    |  builds one GameOutcome, which carries a FinishStatus
    |
    |-- at once, without waiting --> /results --> ResultsScreen
    |                                                  ^
    |-- in the background, one after the other:        |
    |                                                  |
    |   1. MatchRepository.saveMatch                   |
    |        -> AppDatabase -> matches, match_answers  |
    |   2. ScoreSubmitter.submit                       |
    |        -> Part 4's local queue, then the upload  |
    |   3. ChallengeRepository.submitChallengeResult   |
    |        -> Part 5                                 |
    |                                                  |
    +-- a step fails --> FinishStatus -- one message per failure
```

The player never waits for the database or the network. The view-model is gone when Results opens,
but the three steps still finish. `FinishStatus` travels inside the `GameOutcome`, so Results also
hears about a failure that comes later.

| Step | Runs when | Message on Results if it fails |
|------|-----------|--------------------------------|
| 1. Save | Every finished match | "This match could not be saved on this device." |
| 2. Score | Solo and daily, with a player uid | "Your score could not be sent to the leaderboard." |
| 3. Challenge | The match has a `challengeId` and is not pass-and-play | "Your challenge result could not be sent." |

For step 2, a failure means the score could not be queued. A failed upload later is handled by
Part 4's sync and shows no message here.

| Layer | Class and file | Owns | Calls |
|-------|----------------|------|-------|
| View | `QuestionScreen` in `lib/features/game/views/question_screen.dart` | Layout, dialog, speech, opening Results | `GameViewModel`, `VoiceService` |
| View | `ResultsScreen` in `lib/features/results/views/results_screen.dart` | Layout and messages | `ResultsViewModel`, `FinishStatus` |
| View-model | `GameViewModel` in `lib/features/game/view_models/game_view_model.dart` | Timer, turns, score, the three finish steps | `MatchRepository`, `ScoreSubmitter`, `ChallengeRepository`, `TriviaRepository` |
| View-model | `ResultsViewModel` in `lib/features/results/view_models/results_view_model.dart` | Loading state, chosen player, "Play again" rule | `MatchRepository` |
| Repository | `MatchRepository` in `lib/features/game/repositories/match_repository.dart` | All of Part 3's SQL queries | `AppDatabase` |
| Data source | `matchTables` in `lib/features/game/data_sources/match_tables.dart` | Columns and indexes | – |

`lib/features/game/game_providers.dart` registers the tables and provides the `MatchRepository`.

---

## 3. Why saving is one transaction

`saveMatch` writes one `matches` row and one `match_answers` row for every answer of every player.

- **All or nothing.** A match with half its answers would show a wrong score, because the score is the
  sum of the answers' points. If any row fails, everything rolls back and nothing is saved.
- **Saving twice is safe.** The transaction first looks for the match id. If it is there, it stops.
  The first save is kept and no answer is written twice (idempotent).
- **One failure does not stop the rest.** Each of the three finish steps has its own `try/catch`. If
  saving fails, the score and the challenge result are still sent.

There is no automatic retry for a failed save. The result stays on the screen, but the match will not be
in History.

---

## 4. The tables

**`matches`**: one row per match, also in pass-and-play.

| Column | Type | Notes |
|--------|------|-------|
| `id` | TEXT, primary key | Created on the device |
| `player_uid` | TEXT | `NULL` in pass-and-play |
| `mode` | TEXT, not null | `solo`, `passAndPlay`, `challenge`, `pack` or `daily` |
| `category_id` | INTEGER | `NULL` = any |
| `difficulty` | TEXT | `NULL` = any |
| `question_count` | INTEGER, not null | Questions actually played |
| `challenge_id` | TEXT | Only for a challenge |
| `pack_id` | TEXT | Only for a pack |
| `started_at`, `finished_at` | INTEGER, not null | Milliseconds since the epoch |

**`match_answers`**: one row per answer.

| Column | Type | Notes |
|--------|------|-------|
| `id` | INTEGER, primary key | Autoincrement; keeps the order the players played in |
| `match_id` | TEXT, not null | References `matches(id)`, `ON DELETE CASCADE` |
| `player_name` | TEXT, not null | Whose answer it is |
| `question_order` | INTEGER, not null | Starts at 0 |
| `question_text`, `correct_answer` | TEXT, not null | For the review |
| `chosen_answer` | TEXT | `NULL` = skipped or time ran out |
| `is_correct` | INTEGER, not null | 0 or 1 |
| `time_taken_ms` | INTEGER, not null | |
| `points` | INTEGER, not null | The player's score is the sum |

| Index | On | Used for |
|-------|----|----------|
| `idx_matches_player_time` | `matches(player_uid, finished_at DESC)` | One player's history, newest first |
| `idx_answers_match` | `match_answers(match_id)` | The answers of one match |

**`player_uid` has no foreign key to `players(uid)`.** Part 1 deletes outdated player rows, for example
when another account takes the nickname. Guest and fake accounts are not always in `players`. Foreign keys
are switched on in `AppDatabase`, so a reference would make those deletes and the match saves fail.

**Not saved:** the wrong answer options and the question's real id. A loaded match uses `q0`, `q1`, ...
as question ids.

---

## 5. Navigation scenarios

| Scenario | What happens |
|----------|--------------|
| Solo match ends | Results replaces the Question screen and gets the `GameOutcome`. The match is saved and the score submitted. "Play again" starts a new match with the same settings. |
| Tap a match in History | Results opens with the match id and shows a loading indicator, then the match. |
| ...the id is unknown | "Match not found. It is not saved on this device." and a Home button. |
| ...reading fails | "Could not load this match." and "Try again", which reads it again. |
| Pass-and-play ends | Results shows the ranking. One `matches` row is saved with `player_uid` `NULL`. Nothing is submitted. "Play again" is offered. |
| Friend challenge ends | The match is saved and the result sent to the `ChallengeRepository`. No leaderboard score and no "Play again". |
| Daily challenge ends | The match is saved and the score submitted. No "Play again". |
| Pack match ends | The match is saved. "Play again" uses the same pack questions. |
| Pack match opened from History | No "Play again": the pack's questions are not saved with the match. |
| Leaving in the middle of a match | A "Leave the game?" dialog asks first. After "Leave", nothing is saved or sent. |
| The match ends while that dialog is open | The dialog closes with the Question screen and Results opens. The match is saved as usual. |
| Rotating the device | The question, score and timer stay, also on "Pass the phone". On Results, the chosen player stays and the match is not loaded again. |

In `lib/`, only the daily challenge is started today (from Home). No screen starts a friend challenge or a
pack match yet, so those rows are checked by tests only.

---

## 6. What the other parts must know

- **Part 1, voice:** `FakeVoiceService` must be replaced by the real one. `stop()` must stop speech and
  also end a running `listen()`, because the game calls only `stop()` when a question ends.
- **Part 2, questions:** `FakeTriviaRepository` is still connected. The game needs only `getQuestions`.
- **Part 4, History:** it opens a match with `context.push(Routes.results, extra: matchId)`. For this, the
  `/results` builder in `lib/app/router.dart` now accepts a `GameOutcome` or a `String` id.
- **Part 4, tables:** column names must not change, and `player_uid` has no foreign key.
- **Part 4, please check:** the comment in `MatchHistoryRepositoryImpl` says pass-and-play counts as a played
  day for the streak. `playedDays` filters by `player_uid`, which is `NULL` there, so it does not count.
- **Part 5, challenges:** `FakeChallengeRepository` is still connected. It refuses a second result for the
  same challenge, and the real one must too. The player then sees "Your challenge result could not be sent."

---

## 7. Not verified

Everything above was checked by reading the code and by automated tests. These were not checked:

- The app on a real device. Rotation and screen sizes were only tested in widget tests.
- The encrypted database (SQLCipher) on a phone. The tests use a plain in-memory SQLite database.
- Real speech and a real microphone. The tests use fake voices.
- Part 5's Firestore code for challenges.
- Screenshots of the new Results states (loading, not found, failed, messages). None were taken.
