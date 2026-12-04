# Quiz Arena – Trivia Challenge Platform

CSE 431 & CSE 442 – Mobile Programming – Fall 2026 – Major Task (Option 2)

A competitive Flutter trivia game: timed rounds from the Open Trivia Database, pass-and-play,
friend challenges, global and weekly leaderboards, and custom question packs. Works offline:
scores are queued in SQLite and uploaded when the connection returns.

---

## 1. The five parts

The work is split into **five parts**. Each part is owned end to end by one team member:
its screens, view-models, repositories, data sources, SQLite tables, Firestore collections,
tests and report sections. Choose who takes which part, then write it in the table below.

| Part | Taken by | What it covers | Main screens | Detailed plan |
|------|----------|----------------|--------------|---------------|
| **Part 1** | | Auth, Profile, Theme and Voice | Splash & Auth, Home, Profile & Settings tab | [docs/part-1-auth-profile-theme-voice.md](docs/part-1-auth-profile-theme-voice.md) |
| **Part 2** | | Networking and Question Supply (Dio + Open Trivia DB) | Game Setup | [docs/part-2-networking-and-questions.md](docs/part-2-networking-and-questions.md) |
| **Part 3** | | Game Engine (playing a match) | Question, Results & Review | [docs/part-3-game-engine.md](docs/part-3-game-engine.md) |
| **Part 4** | | Local Database, Offline Sync and Leaderboards | Leaderboards, History & Stats tabs | [docs/part-4-database-sync-leaderboards.md](docs/part-4-database-sync-leaderboards.md) |
| **Part 5** | | Social: Challenges, Packs and Notifications | Question Packs, Challenges tab | [docs/part-5-challenges-packs-notifications.md](docs/part-5-challenges-packs-notifications.md) |

Before anyone starts their part, the whole team does the **shared setup** together:
[docs/shared-setup.md](docs/shared-setup.md).

Why split it like this:

- each person can demo working features and answer questions about every layer of their own code (individual mark),
- the Git history shows each person's contribution clearly,
- **nobody waits for anybody else's code** (section 3).

> Screen 6 ("Leaderboards & Profile") is one screen with tabs. Part 4 owns the screen and the
> Leaderboard and History & Stats tabs, Part 5 builds the Challenges tab and Part 1 builds the
> Profile & Settings tab. Each tab is a separate widget file, so nobody edits another person's file.

### Workload check

| Part | Screens | Core logic | Data / cloud | Report / delivery |
|------|---------|-----------|--------------|-------------------|
| 1 | 3 + 1 tab | theme, voice, daily challenge, validation | Firebase Auth, players | intro, UI design, video, report assembly, Git report |
| 2 | 1 | 4 interceptors, decoding, no-repeat rule | Dio, env config, 2 tables | literature review (15 refs), HTTP analysis |
| 3 | 2 | state machine, scoring, lifelines, rotation | 2 tables | code description, navigation |
| 4 | 1 + 2 tabs | sync, conflict strategy, encryption | AppDatabase, queue, Firestore leaderboards | DB design, conflicts, test scoreboard |
| 5 | 2 + 1 tab | challenges, validation, notifications | 3 tables, Firestore challenges and packs | auto-test script + README, survey, known bugs |

If one part turns out bigger during the work, move a **whole item** (for example the daily
reminder notification, or the History tab) to another person instead of sharing files.

---

## 2. Architecture

**MVVM with Provider**: views → view-models (`ChangeNotifier`) → repositories → data sources (Dio API, Firebase, SQLite).
Navigation with `go_router`.

```
lib/
  main.dart                 # only wires things together
  app/                      # MaterialApp, router, routes
  core/
    config/                 # env config (Part 2)
    contracts/              # interfaces + shared models, agreed in the shared setup
    database/               # AppDatabase + encryption (Part 4)
    network/                # Dio client + interceptors (Part 2)
    theme/                  # light/dark themes, spacing extension (Part 1)
    voice/                  # VoiceService (Part 1)
    notifications/          # notification service (Part 5)
    fakes/                  # fake implementations of every contract
  features/
    auth/        home/       profile/          # Part 1
    setup/                                      # Part 2
    game/        results/                       # Part 3
    arena/       leaderboard/ history/ sync/    # Part 4
    challenges/  packs/                         # Part 5
test/   integration_test/   scripts/run_tests.ps1
```

Each feature folder has the same layers: `views/`, `view_models/`, `repositories/`, `data_sources/`, `models/`.

---

## 3. How we avoid waiting for each other

1. **Shared setup**: the team agrees on shared models, interfaces (contracts), route names and packages, and writes a **fake** version of every interface. See [docs/shared-setup.md](docs/shared-setup.md).
2. After the shared setup, **everyone builds against the fakes**. Part 3 can play a full game with fake questions before Part 2's API code exists. When the real code is ready, its owner swaps it in with **one line** in their own provider file.
3. **Only touch your own folders.** Shared files (`pubspec.yaml`, `main.dart`, `app/routes.dart`, `core/contracts/`) change only through a pull request that the whole team sees.
4. Each part registers its providers in its own file (`features/<x>/<x>_providers.dart`) and its SQLite tables in its own `*_tables.dart` file.
5. One branch per part/feature (`p1/auth`, `p2/dio-client`, ...), small pull requests, merged to `main` often. **Commit regularly from the start**: a few commits near the deadline give 0 marks.

---

## 4. Running the app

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
