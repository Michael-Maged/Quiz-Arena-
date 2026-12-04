# Part 5 – Social: Challenges, Packs and Notifications

## In one sentence

You build **everything that connects players to each other**: friend challenges (same questions,
beat my score), custom question packs that can be shared, all notifications, and the
**auto-test script** that runs every test in the project.

---

## 1. What you own

**Screens**
| Screen | What is on it |
|--------|---------------|
| Question Packs | Two lists: **My packs** and **Imported packs**. Buttons: "New pack", "Import by code". Each pack: title, number of questions, "Play", "Edit", "Share". Phone: list → editor on a new page. Tablet/landscape: list on the left, editor on the right. |
| Pack editor | Pack title and description, list of questions (add / edit / delete / reorder). The question form has the question text, 4 option fields and a radio button to pick **the** correct one. |
| New challenge | Search a friend by nickname, choose category / difficulty / number of questions, "Send challenge". |
| Challenges **tab** (inside screen 6) | **Received** (from whom, score to beat, "Play" button) and **Sent** (waiting / result). Each finished challenge shows both scores and who won. |

**Folders**
```
lib/features/packs/        views/, view_models/, repositories/, data_sources/pack_tables.dart,
                           data_sources/firestore_packs.dart, logic/question_validator.dart
lib/features/challenges/   views/new_challenge_screen.dart, views/challenges_tab.dart,
                           view_models/, repositories/challenge_repository_impl.dart,
                           logic/challenge_result.dart
lib/core/notifications/    notification_service.dart, notification_router.dart
lib/features/packs/packs_providers.dart
scripts/run_tests.ps1, scripts/README.md
```

---

## 2. What you give and what you use

**You give**
- `ChallengeRepository`: Part 3 calls `submitChallengeResult(challengeId, result)` when a challenge game ends.
- `NotificationService`: Part 1 uses it for the daily reminder and the "streak about to end" reminder.
- The **Challenges tab** widget, which Part 4 places in the Arena screen.
- The **auto-test script**, which runs everyone's tests.

**You use** (fakes until the real ones are ready)
- `/game` with `GameConfig(presetQuestions: ..., challengeId / packId: ...)` (Part 3) to play packs and challenges.
- `TriviaRepository` (Part 2): gets the questions for a new challenge.
- `AuthRepository` (Part 1): the current player; the nickname search uses Part 1's `nicknames` collection (read-only).
- `AppDatabase` (Part 4): to register your tables.

---

## 3. Step-by-step plan

### Shared setup (with the team)
- [ ] Fill in the `Challenge` and `QuestionPack` model fields with the team.
- [ ] Write `ChallengeRepository` and `NotificationService` interfaces + fakes. The fake notification service just prints.

### Screens and layouts (Requirement #1)
- [ ] Question Packs list, pack editor and question form with fake packs; phone + tablet layouts.
- [ ] New challenge screen and Challenges tab with fake challenges.
- [ ] Rotation keeps whatever the player typed in the pack editor (controllers in the `State` / view-model).
- [ ] Theme colours and text styles only.
- [ ] Screenshots in both themes, phone + tablet.

### Packs and challenges data (Requirements #2, #3)
- [ ] Your SQLite tables (section 4), registered with `AppDatabase`.
- [ ] Packs: create, edit, delete, play locally (packs work **offline**).
- [ ] Share a pack: upload it to Firestore under a 6-character **share code**; import a pack by code (copied into SQLite).
- [ ] Challenges in Firestore: create, list sent/received.
- [ ] Swap the fakes for the real versions in your provider file.

### Challenge rules, notifications and auto-test
- [ ] Challenge rules: first completed attempt only, result comparison (section 6).
- [ ] Challenge results sent while offline are kept and sent later (section 6).
- [ ] **Notifications** (section 7), all 4 events, tap → the right screen.
- [ ] **Auto-test script** + its README (section 8).
- [ ] Tests (section 9) and report sections (section 10).

---

## 4. Data

### SQLite – your tables
```sql
CREATE TABLE question_packs (
  id           TEXT PRIMARY KEY,        -- UUID
  owner_uid    TEXT,
  title        TEXT NOT NULL,
  description  TEXT,
  share_code   TEXT UNIQUE,             -- NULL until shared
  is_imported  INTEGER NOT NULL DEFAULT 0,
  created_at   INTEGER NOT NULL,
  updated_at   INTEGER NOT NULL
);

CREATE TABLE pack_questions (
  id                TEXT PRIMARY KEY,
  pack_id           TEXT NOT NULL REFERENCES question_packs(id) ON DELETE CASCADE,
  position          INTEGER NOT NULL,
  text              TEXT NOT NULL,
  correct_answer    TEXT NOT NULL,
  incorrect_answers TEXT NOT NULL       -- JSON array of 3 strings
);
CREATE INDEX idx_pack_questions_pack ON pack_questions(pack_id, position);

CREATE TABLE pending_challenge_results (  -- extra table: results finished while offline
  challenge_id TEXT PRIMARY KEY,
  payload      TEXT NOT NULL,             -- JSON of the result
  created_at   INTEGER NOT NULL
);
```

### Firestore
```
challenges/{challengeId} {
  fromUid, fromNickname, toUid, toNickname,
  questions: [ {text, correctAnswer, incorrectAnswers, ...} ],   ← the EXACT question set
  status: "waitingForSender" | "pending" | "completed",
  fromScore, fromTimeMs, toScore, toTimeMs,
  createdAt, completedAt
}
shared_packs/{shareCode} { title, description, ownerUid, ownerNickname, questions: [...], createdAt }
```
Write the rules for these two collections and send them to Part 4 for `firestore.rules`
(only the two players of a challenge can read/update it; anyone signed in can read a shared pack; only the owner can change it).

---

## 5. How a friend challenge works

```
Sara (sender)                                    Omar (receiver)
1. New challenge → picks "Omar", Science, 10 Q
2. App gets 10 questions, creates
   challenges/{id} (status: waitingForSender)
3. Sara plays them (/game, challengeId = id)
4. Part 3 calls submitChallengeResult
   → fromScore saved, status: pending       ──▶  5. Notification: "Sara challenged you!"
                                                  6. Omar taps → Challenges tab → Play
                                                  7. Plays the SAME 10 questions
                                                  8. submitChallengeResult → toScore saved,
                                                     status: completed
9. Notification: "Your challenge result      ◀──
   is ready: you won!"                            Omar sees the result too
```

Testing it needs **two emulators** (or an emulator and a phone) signed in as different players.

---

## 6. The tricky logic explained

### Only the first completed attempt counts
- `submitChallengeResult` runs in a **Firestore transaction**:
  - read the challenge;
  - if this player's score is **already set** → reject: "You already played this challenge. Only your first attempt counts.";
  - otherwise save the score (and set `status` when both scores exist).
- The Challenges tab also hides the "Play" button once a player has a score.
- The transaction is what guarantees the rule: even if two phones submit at the same moment, only the first one wins.
- Decide and document: if a player quits in the middle, the attempt is **not completed**, so it does not count. (A stricter option is to count a quit as completed with the score so far. Pick one and explain why in the report.)

### Who won (`challenge_result.dart`, a pure function)
1. Higher score wins.
2. Same score → **less total time** wins.
3. Same score and same time → **draw**.

### Offline challenge results
If the challenge game ends with no internet, save the result in `pending_challenge_results` and
send it (with the same transaction) when the app is online again (on resume, or when connectivity returns).
Because of the "already set" check, sending it twice is safe.

### Custom question validation (`question_validator.dart`)
| Rule | Message |
|------|---------|
| Question text not empty | "Write the question." |
| All 4 options filled in | "Option C is empty." |
| All 4 options **different** (compare trimmed, lowercase) | "Options A and C are the same." |
| **Exactly one** correct answer selected | "Choose the correct answer." |
| A pack needs **5–50 questions** before it can be played or shared | "A pack needs at least 5 questions." |

Show each error under the field it belongs to, and disable "Save" while there are errors.

---

## 7. Notifications

Use `flutter_local_notifications` (+ `timezone` for scheduled ones). No Cloud Functions and no paid server.

| Event | How it is detected | Tap opens |
|-------|-------------------|-----------|
| A friend sends you a challenge | Firestore listener on `challenges` where `toUid == me` and `status == pending` | `/arena?tab=challenges` |
| A challenge result is ready | Listener on `challenges` where `fromUid == me` and `status == completed` | `/arena?tab=challenges` |
| Daily challenge reminder | Scheduled every day at 18:00 (`zonedSchedule`, repeating daily) | `/home` |
| Streak about to end | Part 1 schedules it for 20:00 when the player has a streak and hasn't played today; cancelled after playing | `/home` |

Steps:
- [ ] Initialise in `main.dart`, create an Android **notification channel**, and ask for the
  `POST_NOTIFICATIONS` permission (Android 13+).
- [ ] Each notification carries a **payload = the route** (for example `/arena?tab=challenges`).
  On tap → `router.go(payload)`.
- [ ] Also handle the app being **opened** by a tap (`getNotificationAppLaunchDetails()`).
- [ ] Don't notify twice for the same challenge: remember the notified IDs.
- [ ] **Known limitation** (write it in Known bugs): without a server (no Cloud Functions), the
  listeners only work while the app is running. If the app was fully closed, the challenge
  notification appears the next time the app opens.

---

## 8. The auto-test script (Requirement #5)

`scripts/run_tests.ps1`, run from the Windows command prompt:
```
powershell -ExecutionPolicy Bypass -File scripts\run_tests.ps1
```
What it does, **with no human input**:
1. Creates `logs\test_run_<date>_<time>.log`.
2. Checks that `adb` exists and that a device/emulator is connected (`adb devices`); if not, writes a clear error and exits.
3. `flutter pub get`.
4. Builds the APK (`flutter build apk --debug --dart-define=ENV=dev`) and **installs it with adb** (`adb install -r build\app\outputs\flutter-apk\app-debug.apk`).
5. Runs all **unit and widget tests** (`flutter test --reporter expanded`) → appends to the log.
6. Runs all **integration tests** on the device (`flutter test integration_test -d <device-id>`) → appends to the log.
7. Saves the device log (`adb logcat -d > logs\logcat_<date>.txt`).
8. Writes a summary at the end: passed / failed counts, and exits with code 1 if anything failed.

`scripts/README.md`: what you need (Flutter, Android SDK, a running emulator), the one command, where the logs go, and how to read them.

Test it on a **clean clone** of the repo.

---

## 9. Tests you write

| Type | Test |
|------|------|
| Unit | Question validator: every rule in the table, including "two options differ only in case". |
| Unit | Pack validator: 4 questions ✗, 5 ✓, 50 ✓, 51 ✗. |
| Unit | **Challenge result comparison**: higher score wins, tie → less time wins, full tie → draw. |
| Unit | **First attempt only**: a second `submitChallengeResult` is rejected (mocked Firestore). |
| Unit | Offline challenge result is queued and sent once when online. |
| Unit | Packs repository: create, edit, delete (cascade deletes the questions), import by code (in-memory DB). |
| Unit | Notification router: each payload → the right route. |
| Unit | Challenges view-model: received/sent lists, Play hidden after playing. |
| Widget | Question form shows errors and disables Save. |
| Widget | Challenges tab shows "You won" / "You lost" / "Draw". |

---

## 10. Report sections you write

- **Survey of similar apps**: compare real trivia apps (for example Kahoot!, Trivia Crack, Quizizz, Sporcle, QuizUp): what each does well and badly, compared with Quiz Arena. Install and use them yourself, and take your own screenshots. **An AI-generated survey gets 0 marks for Requirement #6.**
- **Known bugs** (and limitations, like the notification one above).
- **Auto-test package** description and how to run it.
- Your own **code description** for this part.

---

## 11. Demo day

**Show**: create a pack with a wrong question (validation errors) → fix → play the pack offline;
share it with a code and import it on the second emulator; send a challenge from emulator 1 →
notification on emulator 2 → tap it → play the same questions → both see who won; try to
play the same challenge again → refused; run the auto-test script live and open the log.

**Be ready to answer**
- How does the receiver get exactly the same questions?
- How do you make sure only the first completed attempt counts, even if two requests arrive together?
- How do notifications work without Cloud Functions? What are the limits?
- How does tapping a notification open the right screen when the app was closed?
- Walk through the auto-test script: which steps use adb?

---

## 12. Done when

- [ ] Packs: create, edit, delete, play offline, share by code, import; validation complete.
- [ ] Challenges: same question set, first completed attempt only, correct winner, works across two devices.
- [ ] All 4 notifications fire, and tapping each opens the related screen.
- [ ] Phone + tablet layouts, rotation keeps typed data, theme only.
- [ ] `run_tests.ps1` installs the app with adb, runs every test and writes a log, with no human input; README written.
- [ ] All your tests pass; report sections written.
