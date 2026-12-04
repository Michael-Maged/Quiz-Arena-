# Quiz Arena – Trivia Challenge Platform

CSE 431 & CSE 442 – Mobile Programming – Fall 2026 – Major Task (Option 2)

A competitive Flutter trivia game: timed rounds from the Open Trivia Database, pass-and-play,
friend challenges, global and weekly leaderboards, and custom question packs. Works offline:
scores are queued in SQLite and uploaded when the connection returns.

---

## 1. Team and work split

The work is split into **five vertical slices**. Each member owns one slice end to end:
their own screens, view-models, repositories, data sources, SQLite tables, Firestore
collections, tests and report sections. This way:

- each member can demo working features and answer questions about all the layers of their own code (individual mark),
- the commit history shows each member's contribution clearly,
- nobody waits for anybody else's code (see section 3, "How we avoid waiting").

| # | Member | Slice | Main screens |
|---|--------|-------|--------------|
| S1 | Student 1 | **Auth, Profile, Theme and Voice** | Splash & Auth, Home, Profile & Settings tab |
| S2 | Student 2 | **Networking and Question Supply** (Dio + Open Trivia DB) | Game Setup |
| S3 | Student 3 | **Game Engine** (playing a match) | Question, Results & Review |
| S4 | Student 4 | **Local Database, Offline Sync and Leaderboards** | Leaderboards, History & Stats tabs |
| S5 | Student 5 | **Social: Challenges, Packs and Notifications** | Question Packs, Challenges tab |

> Screen 6 ("Leaderboards & Profile") is one screen with tabs. S4 owns the screen shell
> and the Leaderboard and History & Stats tabs, S5 builds the Challenges tab and S1 builds the
> Profile & Settings tab. Each tab is a separate widget file, so nobody edits another person's file.

---

### Student 1 (S1) – Auth, Profile, Theme and Voice

**Screens**
- Splash: logo with loading animation; decides where to go (login or home).
- Authentication: login, registration, password recovery, guest mode.
- Home: daily challenge card, current streak, game-mode buttons (solo, pass-and-play, challenge a friend, custom pack).
- Profile & Settings tab (inside screen 6): nickname, avatar, theme switch, voice settings, logout.

**Logic and data**
- Firebase Authentication (email/password + anonymous for guest); `flutterfire configure` and the Firebase project setup.
- Firestore `players/{uid}` profile documents; SQLite `players` table.
- Nickname validation: 3–15 characters and **unique** (Firestore lookup).
- Material 3 light and dark themes: `ColorScheme`, `TextTheme`, and a `ThemeExtension` for spacing; the user's choice is saved and restored on launch. Writes the "no hard-coded colours or styles" rule for the team.
- `VoiceService` (text-to-speech + speech recognition) used by the whole app; voice navigation commands on the main screens ("start solo game", "open leaderboard", ...).
- Voice answer parser: `"A"`, `"option B"` or the answer text → option index.
- Daily challenge and streak counter shown on Home.

**Tests**: nickname validator, voice answer parser, auth view-model (mocked Firebase), theme persistence, widget tests for the login and home screens.

**Report**: Introduction, UI Design section (screenshots of every screen in both themes and both layouts, collected from everyone), 2-minute video, final assembly of the report, GitHub activity report, MS1/MS2/Final tags.

---

### Student 2 (S2) – Networking and Question Supply

**Screens**
- Game Setup: category list loaded from the API, difficulty, number of questions (5–50), names of 2–4 players for pass-and-play (unique names).

**Logic and data**
- Environment configuration (`dev` / `prod`, selected with `--dart-define=ENV=dev`): base URL, timeouts and default headers. Nothing is hard-coded in screens or view-models.
- One configured Dio client with **4 interceptors**:
  1. Logging interceptor (dev builds only).
  2. Token interceptor (header interceptor): requests a session token, adds it to every question request, gets a new token automatically when the API says it is missing or used up (response codes 3 and 4).
  3. Rate-limit / retry interceptor: spaces requests out (OpenTDB allows 1 request every 5 s per IP) and retries timeouts and 5xx errors with backoff.
  4. Error-mapping interceptor: turns Dio errors and the OpenTDB `response_code` values into the app's own exception types with clear messages.
- Questions requested with `encode=base64` (or `url3986`) and decoded in the model layer.
- `TriviaRepository`: categories and questions; cache in SQLite tables `categories` and `cached_questions`.
- Offline rule: **cached questions are not repeated until all cached questions of that category have been used** (a `used` flag / round counter).
- Validation for the setup form (5–50 questions, unique pass-and-play names).

**Tests**: JSON decoding of API responses, each interceptor (mocked Dio adapter, no internet), the token interceptor recovering from an expired token, the no-repeat cache rule, the setup view-model.

**Report**: Literature review (client–server communication in mobile games: REST APIs, token-based sessions, rate limiting, leaderboard design; at least 15 references, written by hand), and the analysis of the REST/HTTP protocol as used by the Open Trivia DB.

---

### Student 3 (S3) – Game Engine

**Screens**
- Question: question text, 4 options, countdown timer, current score, lifelines (50/50 and skip).
  Responsive: 1 column on phones, **2×2 grid** on tablets or in landscape.
- Results & Review: final score, each answer next to the correct one, time taken; for pass-and-play, the ranking of the players.

**Logic and data**
- `GameViewModel` with a clear state machine: **setup → playing → finished**.
- Scoring: points for correct answers + **time bonus** + **streak** multiplier.
- 50/50 lifeline (always removes exactly two **wrong** answers) and skip.
- Pass-and-play: turns for 2–4 players on one phone, a "pass the phone" screen between turns.
- Timer and game state survive **screen rotation** (state kept in the view-model, the deadline stored as a timestamp, not a counter in the widget).
- SQLite tables `matches` and `match_answers` (question, chosen answer, correct or not, time taken).
- Voice on the Question screen: read the question and its 4 options aloud and accept a spoken answer, using S1's `VoiceService`.
- At the end of a match, hands a `MatchResult` to the `ScoreSubmitter` interface (implemented by S4).

**Tests**: scoring with time bonus and streaks, 50/50 never removes the correct answer, game state transitions, pass-and-play turn order, the game view-model, widget tests for the 1-column and 2×2 layouts.

**Report**: Code description (MVVM layers, folder structure) and navigation scenarios.

---

### Student 4 (S4) – Local Database, Offline Sync and Leaderboards

**Screens**
- Leaderboards & Profile screen shell (tabs), Leaderboard tab: global and weekly rankings.
- History & Stats tab: match history and accuracy charts (by category and over time, e.g. with `fl_chart`).

**Logic and data**
- `AppDatabase`: opening, versioning and migrations, indexes; every member registers their own tables through it (see section 3).
- **Encryption when the app is inactive** (SQLCipher via `sqflite_sqlcipher`, key kept in `flutter_secure_storage`; close/lock the database on `AppLifecycleState.paused`).
- Offline-first queue: `pending_scores` table, connectivity listener, `SyncService` that uploads by itself when the connection returns (not relying on Firestore's offline cache).
- Conflict strategy:
  - a retried score upload must **not count twice** (device-generated unique ID per match, used as the Firestore document ID, written in a transaction);
  - keep each player's **best weekly score**;
  - write and justify the strategy in the report.
- Firestore `leaderboards/global` and `leaderboards/weekly_{yyyy-ww}` design.
- Implements `ScoreSubmitter` (from S3) and the `MatchHistory` query used by the stats tab.

**Tests**: sync service (duplicate upload ignored, best weekly score kept), repository tests on an in-memory database, leaderboard view-model, the **integration test**: start a solo game → answer all questions → the result is saved in history and queued for the leaderboard.

**Report**: Database design (tables, relationships, indexes), the conflict strategy, the test plan and **scoreboard of all test cases** (collects everyone's test list).

---

### Student 5 (S5) – Social: Challenges, Packs and Notifications

**Screens**
- Question Packs: list, create, edit and share custom packs; play a pack.
- Challenges tab (inside screen 6): sent and received challenges with their results.
- Challenge-a-friend flow: pick a friend by nickname, send a set of questions.

**Logic and data**
- Friend challenges in Firestore, storing the **exact question set**; the receiver plays the same questions.
- Only the **first completed attempt** of a challenge counts; challenge result comparison (who won, tie rules).
- SQLite tables `question_packs` and `pack_questions`; shared packs in Firestore.
- Custom question validation: question text, **four different non-empty options**, **exactly one correct answer**.
- Notifications (`flutter_local_notifications` + Firestore listeners, no Cloud Functions): a friend sends a challenge, a challenge result is ready, daily challenge reminder, streak about to end. **Tapping a notification opens the related screen.**
- Starts games through S3's `GameConfig` with a preset question list (packs and challenges).

**Tests**: challenge comparison, first-attempt-only rule, pack question validator, packs repository, notification routing (payload → route).

**Report / delivery**: the **auto-test PowerShell script** (`adb` installs the app, runs all unit, widget and integration tests, writes a log file without human input) and its README; Survey of similar apps (written by hand, not by AI); Known bugs section.

---

### Shared by everyone

- Each member writes the **unit and widget tests for their own code** and adds their test cases to the shared list in the report (S4 collects it).
- Each member writes the **report section for their own slice** and their part of the **work statement**.
- Each member takes screenshots of their own screens (both themes, phone and tablet) for S1.
- Everyone attends the demo and presents their own slice.

### Workload check (rough effort points)

| Member | Screens | Core logic | Data / cloud | Tests | Report / delivery | Total |
|--------|---------|-----------|--------------|-------|-------------------|-------|
| S1 | 3 + 1 tab | theme, voice, validation | Firebase Auth, players | 5 | intro, UI design, video, assembly, Git report | ~20 |
| S2 | 1 | 4 interceptors, decoding, no-repeat rule | Dio, env config, 2 tables | 6 | literature review (15 refs), HTTP analysis | ~20 |
| S3 | 2 | state machine, scoring, lifelines, rotation | 2 tables | 6 | code description, navigation | ~20 |
| S4 | 1 + 2 tabs | sync, conflict strategy, encryption | AppDatabase, queue, Firestore leaderboards | 5 + integration | DB design, conflicts, test scoreboard | ~20 |
| S5 | 2 + 1 tab | challenges, validation, notifications | 2 tables, Firestore challenges and packs | 5 | auto-test script + README, survey, known bugs | ~20 |

If one slice turns out bigger during the work, move a **whole item** (for example the daily
reminder notification, or the History tab) to another member instead of sharing files.

---

## 2. Architecture

**MVVM with Provider**: views → view-models (`ChangeNotifier`) → repositories → data sources (Dio API, Firebase, SQLite).
Navigation with `go_router`.

```
lib/
  main.dart                 # only wires things together (see "shared files" below)
  app/                      # MaterialApp, router, theme registration
  core/
    config/                 # env config (S2)
    contracts/              # interfaces + shared models, agreed in Week 0
    database/               # AppDatabase + encryption (S4)
    network/                # Dio client + interceptors (S2)
    theme/                  # light/dark themes, spacing extension (S1)
    voice/                  # VoiceService (S1)
    notifications/          # notification service (S5)
    fakes/                  # fake implementations of every contract
  features/
    auth/        home/       profile/          # S1
    setup/                                      # S2
    game/        results/                       # S3
    leaderboard/ history/    sync/              # S4
    challenges/  packs/                         # S5
test/   integration_test/   scripts/run_tests.ps1
```

Each feature folder has the same layers: `views/`, `view_models/`, `repositories/`, `data_sources/`, `models/`.

---

## 3. How we avoid waiting for each other

### Week 0 – contracts (whole team, 1–2 days, before anyone splits off)

Done together in one session and merged to `main` before slice work starts:

1. **All packages added to `pubspec.yaml` at once** (provider, go_router, dio, sqflite_sqlcipher, firebase_core, firebase_auth, cloud_firestore, flutter_tts, speech_to_text, flutter_local_notifications, connectivity_plus, flutter_secure_storage, shared_preferences, fl_chart, mocktail, integration_test).
2. **Shared models** in `core/contracts/models/`: `Question`, `Category`, `Difficulty`, `GameConfig` (mode, category, difficulty, count, players, optional `presetQuestions`), `MatchResult`, `AnswerRecord`, `PlayerProfile`, `Challenge`, `QuestionPack`.
3. **Interfaces** in `core/contracts/`, each with a **fake** in `core/fakes/`:

   | Interface | Owner (real one) | Used by |
   |-----------|------------------|---------|
   | `TriviaRepository` (categories, questions) | S2 | S3, S5 |
   | `ScoreSubmitter` (save + queue a `MatchResult`) | S4 | S3 |
   | `MatchHistoryRepository` | S4 | S1 (streak), S4 |
   | `VoiceService` (speak, listen, parse answer) | S1 | S3, all screens |
   | `AuthRepository` / `currentPlayer` | S1 | everyone |
   | `NotificationService` | S5 | S4 (sync events), S1 (streak) |
   | `AppDatabase.registerTables(...)` | S4 | everyone |

4. **Route names** in `app/routes.dart` (`/splash`, `/login`, `/home`, `/setup`, `/game`, `/results`, `/arena`, `/packs`, ...), with a placeholder page for each.
5. **Theme tokens** (S1 sets up the empty light/dark themes and the spacing extension so everyone can use `Theme.of(context)` from day one).
6. Firebase project created and `firebase_options.dart` committed (S1).

After Week 0 **everyone builds against the fakes**. S3 can play a full game with `FakeTriviaRepository` before S2's API is ready. S5 can test challenges with fake questions. S4 can sync fake `MatchResult`s. When a real implementation is ready, it is swapped in **one line** in that owner's provider file.

### Rules for the repo

- **Only touch your own folders.** Shared files (`pubspec.yaml`, `main.dart`, `routes.dart`, `contracts/`) are changed only through a pull request that the whole team sees.
- Each member registers their providers in their own file (`features/<x>/<x>_providers.dart`); `main.dart` only lists those files.
- Each member's SQLite tables live in their own `*_tables.dart` file and are registered in `AppDatabase`; nobody edits another member's table file.
- One branch per member/feature (`s1/auth`, `s2/dio-client`, ...), small pull requests, merged to `main` often. **Commit regularly from the start**; few commits near the deadline give 0 marks.
- Changing a contract after Week 0 needs the owner and the users of that contract to agree.

---

## 4. Timeline

| Phase | Everyone delivers |
|-------|-------------------|
| **Week 0** | Contracts, fakes, routes, packages, Firebase project (section 3). |
| **MS1** (layout, Req. #1) | Own screens with fake data, both themes, phone + tablet/landscape layouts, screenshots and the list of components for the MS1 PDF. Tag `MS1`. |
| **MS2** (Req. #2 and #3) | Navigation to all pages with content. S2: Dio client + interceptors. S1: Firebase sign-in. S4: database integration and encryption. Others: own tables and repositories connected. Test case list. Tag `MS2`. |
| **Final** (Req. #1–#6) | Real implementations swapped in, sync, notifications, voice, all tests, auto-test script, report, video, APK. Tag `Final`. |

---

## 5. Running the app

```bash
flutter pub get
flutter run --dart-define=ENV=dev      # dev: logging interceptor on
flutter run --dart-define=ENV=prod     # prod
```

Friend challenges need two emulators (or an emulator and a phone) signed in as different players.

Tests (details will be in `scripts/README.md`):

```powershell
flutter test                                   # unit + widget tests
.\scripts\run_tests.ps1                        # full auto-test run with adb, writes a log file
```
