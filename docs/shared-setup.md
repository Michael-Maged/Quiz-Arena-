# Shared Setup (whole team)

## In one sentence

Before anyone builds their own part, the team sits together once and agrees on **everything
that more than one part touches**, so that afterwards nobody waits for anybody.

## Why this matters

If Part 3 needs questions from Part 2, Part 3 would normally have to wait for Part 2's API code.
Instead, in the shared setup we write down **exactly what a question looks like** and **which functions
return questions**, and we write a **fake** that returns 10 hard-coded questions. Part 3 uses the fake
right away. When Part 2 is done, one line switches to the real code. Nothing else changes.

---

## Step-by-step

Do these in order, on one branch (`shared/setup`), and merge it to `main` at the end.

### 1. Packages (one person types, everyone watches)

- [ ] Add **all** packages to `pubspec.yaml` at once, so nobody edits it later:

  | Package | Used by | For |
  |---------|---------|-----|
  | `provider` | all | state management |
  | `go_router` | all | navigation |
  | `dio` | Part 2 | REST API |
  | `sqflite_sqlcipher`, `path` | Part 4 (+ all tables) | encrypted SQLite |
  | `sqflite_common_ffi` (dev) | all tests | in-memory SQLite in unit tests |
  | `firebase_core`, `firebase_auth`, `cloud_firestore` | Parts 1, 4, 5 | Firebase |
  | `flutter_tts`, `speech_to_text` | Part 1 (+ Part 3) | voice |
  | `flutter_local_notifications`, `timezone` | Part 5 | notifications |
  | `connectivity_plus` | Part 4 | online / offline detection |
  | `flutter_secure_storage` | Part 4 | database key |
  | `shared_preferences` | Part 1 | theme choice |
  | `fl_chart` | Part 4 | charts |
  | `uuid` | Parts 3, 4, 5 | device-generated IDs |
  | `intl` | all | dates |
  | `mocktail`, `http_mock_adapter` (dev) | all tests | mocking |
  | `integration_test` (dev, from SDK) | Part 4, Part 5 | integration tests |

- [ ] Run `flutter pub get` and check that the app still runs.

### 2. Firebase project (Part 1 leads)

- [ ] Create one Firebase project (free **Spark** plan; never upgrade to Blaze).
- [ ] Enable **Authentication** → Email/Password and Anonymous.
- [ ] Create **Cloud Firestore** in test mode (Part 4 writes proper rules later).
- [ ] Run `flutterfire configure`, commit `lib/firebase_options.dart`.
- [ ] Add every team member to the Firebase project.

### 3. Folder structure

- [ ] Create the folders from the main README (`lib/app`, `lib/core/...`, `lib/features/...`) with an empty `.gitkeep` in each, so everyone sees where their code goes.

### 4. Shared models (`lib/core/contracts/models/`)

Plain Dart classes, with `toMap()` / `fromMap()`. Agree on the fields **now**:

```dart
enum Difficulty { easy, medium, hard }
enum GameMode { solo, passAndPlay, challenge, pack, daily }

class Category { final int id; final String name; }

class Question {
  final String id;            // stable ID (hash of the text) so we can de-duplicate
  final int? categoryId;
  final Difficulty difficulty;
  final String text;
  final String correctAnswer;
  final List<String> incorrectAnswers;  // exactly 3
}

class GameConfig {
  final GameMode mode;
  final int? categoryId;
  final Difficulty? difficulty;
  final int questionCount;              // 5–50
  final List<String> playerNames;       // 1 for solo, 2–4 for pass-and-play
  final List<Question>? presetQuestions; // filled for challenges, packs, daily challenge
  final String? challengeId;            // filled when answering a friend challenge
  final String? packId;                 // filled when playing a custom pack
}

class AnswerRecord {
  final String questionId;
  final String? chosenAnswer;  // null = skipped or time ran out
  final bool isCorrect;
  final int timeTakenMs;
}

class MatchResult {
  final String matchId;        // UUID created on the device
  final GameConfig config;
  final String playerName;
  final int score;
  final List<AnswerRecord> answers;
  final DateTime finishedAt;
}

class PlayerProfile { final String uid; final String nickname; final bool isGuest; }
class Challenge { /* Part 5 fills the fields in the shared setup */ }
class QuestionPack { /* Part 5 fills the fields in the shared setup */ }
```

### 5. Contracts (interfaces) and fakes

Each interface goes in `lib/core/contracts/`, and its fake in `lib/core/fakes/`.
The **owner** writes the interface and the fake in the shared setup, then the real version during their part.

| Interface | Main methods | Owner | Used by |
|-----------|--------------|-------|---------|
| `AuthRepository` | `currentPlayer`, `signIn`, `register`, `signInAsGuest`, `signOut`, `authChanges` | Part 1 | everyone |
| `VoiceService` | `speak(text)`, `stop()`, `listen() → String`, `parseAnswer(spoken, options) → int?` | Part 1 | Part 3, all main screens |
| `TriviaRepository` | `getCategories()`, `getQuestions(categoryId, difficulty, count)` | Part 2 | Parts 1, 3, 5 |
| `ScoreSubmitter` | `submit(MatchResult)` (queues the score for upload; Part 3 has already saved the match) | Part 4 | Part 3 |
| `MatchHistoryRepository` | `recentMatches()`, `playedDays()`, `accuracyByCategory()` (reads Part 3's `matches` tables) | Part 4 | Parts 1, 4 |
| `ChallengeRepository` | `submitChallengeResult(challengeId, MatchResult)` | Part 5 | Part 3 |
| `NotificationService` | `show(type, payload)`, `schedule(...)`, `cancel(id)` | Part 5 | Part 1 |
| `AppDatabase` | `registerTables(TableDefinition)`, `db` | Part 4 | everyone with tables |

Example of a fake:

```dart
class FakeTriviaRepository implements TriviaRepository {
  @override
  Future<List<Question>> getQuestions(int? categoryId, Difficulty? d, int count) async {
    return List.generate(count, (i) => Question(
      id: 'fake-$i', categoryId: 9, difficulty: Difficulty.easy,
      text: 'Fake question $i?', correctAnswer: 'Right',
      incorrectAnswers: ['Wrong 1', 'Wrong 2', 'Wrong 3'],
    ));
  }
  // ...
}
```

### 6. Routes (`lib/app/routes.dart`)

- [ ] Agree on route names and create a **placeholder page** for each, so navigation works right away:

  | Route | Screen | Owner |
  |-------|--------|-------|
  | `/splash` | Splash | Part 1 |
  | `/login`, `/register`, `/forgot-password` | Auth | Part 1 |
  | `/home` | Home | Part 1 |
  | `/setup?mode=solo\|pass` | Game Setup | Part 2 |
  | `/game` (extra: `GameConfig`) | Question | Part 3 |
  | `/results` (extra: match ID) | Results & Review | Part 3 |
  | `/arena?tab=leaderboard\|history\|challenges\|profile` | Leaderboards & Profile | Part 4 (shell) |
  | `/packs`, `/packs/edit/:id` | Question Packs | Part 5 |
  | `/challenge/new`, `/challenge/:id` | Challenge flow | Part 5 |

### 7. Theme and providers

- [ ] Part 1 adds empty light/dark themes and a `Spacing` theme extension, so everyone can use `Theme.of(context)` right away.
- [ ] `main.dart` creates a `MultiProvider` from a list of provider files, one per part (`features/<x>/<x>_providers.dart`). At first every file provides the **fake** versions.

### 8. Team rules (write them in the first commit)

- [ ] Branch names: `p1/...`, `p2/...`, ... One pull request per feature, merged to `main` often.
- [ ] Shared files (`pubspec.yaml`, `main.dart`, `app/routes.dart`, `core/contracts/`) only change through a pull request the whole team sees.
- [ ] Commit small and often, all through the project.

---

## Done when

- [ ] `main` has all packages, the Firebase config, the folders, models, contracts, fakes, routes and placeholder pages.
- [ ] The app runs and you can navigate to every placeholder page.
- [ ] Everyone has pulled `main` and created their own branch.
