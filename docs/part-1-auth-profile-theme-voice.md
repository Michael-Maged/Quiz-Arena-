# Part 1 – Auth, Profile, Theme and Voice

## In one sentence

You build **how the player gets in** (splash, login, register, guest), **the first screen they
see** (Home), **how the app looks** (light/dark themes) and **how it talks and listens** (voice).

---

## 1. What you own

**Screens**
| Screen | What is on it |
|--------|---------------|
| Splash | App logo with a loading animation. Checks if the player is signed in and goes to Home or Login. |
| Login | Email + password, "Forgot password?", "Register", "Play as guest". |
| Register | Email, password, confirm password, nickname. |
| Forgot password | Email field, sends the Firebase reset email. |
| Home | Daily challenge card, current day streak, buttons for the 4 game modes (solo, pass-and-play, challenge a friend, custom pack), mic button. |
| Profile & Settings **tab** (inside screen 6) | Nickname, avatar, theme switch (light / dark / system), voice on/off and speech rate, logout. |

**Folders**
```
lib/core/theme/          app_theme.dart, spacing.dart, theme_view_model.dart
lib/core/voice/          voice_service.dart, voice_answer_parser.dart, voice_commands.dart
lib/features/auth/       views/, view_models/, repositories/, data_sources/
lib/features/home/       views/, view_models/
lib/features/profile/    views/profile_tab.dart, view_models/
lib/features/auth/auth_providers.dart  (your provider file)
```

---

## 2. What you give and what you use

**You give** (write the interface + fake in the shared setup, the real one later):
- `AuthRepository`: everyone needs the current player.
- `VoiceService`: Part 3 uses it on the Question screen, and the main screens use it for voice commands.
- The **themes**: everyone uses them.

**You use** (use the fake until the real one is ready):
- `MatchHistoryRepository` (Part 4): to calculate the day streak.
- `TriviaRepository` (Part 2): to get the daily challenge questions.
- `NotificationService` (Part 5): to schedule the daily reminder and the "streak about to end" reminder.

---

## 3. Step-by-step plan

### Shared setup (with the team)
- [ ] Create the Firebase project and run `flutterfire configure` (see the shared setup plan).
- [ ] Write `AuthRepository` and `VoiceService` interfaces + fakes.
- [ ] Add empty `AppTheme.light` / `AppTheme.dark` and the `Spacing` extension so the team can use them.

### Screens and layouts (Requirement #1)
- [ ] **Themes**: build both themes with `ColorScheme.fromSeed(...)`, a full `TextTheme`, and a `Spacing` `ThemeExtension` (`xs, sm, md, lg, xl`). Set `useMaterial3: true`.
- [ ] Write the **theme rule** for the team in `lib/core/theme/README.md`: *no `Color(...)`, `Colors.x`, `TextStyle(...)` or magic numbers for padding inside widgets.* Show examples:
  ```dart
  // ✗ wrong
  Text('Score', style: TextStyle(fontSize: 18, color: Colors.orange));
  // ✓ right
  Text('Score', style: Theme.of(context).textTheme.titleMedium);
  Padding(padding: EdgeInsets.all(context.spacing.md));
  ```
- [ ] Build the Splash, Login, Register, Forgot password and Home screens with fake data.
- [ ] Build the Profile & Settings tab widget (Part 4 places it in the Arena screen).
- [ ] **Responsive**: on tablets or in landscape, Login shows the logo on the left and the form on the right; Home shows the mode buttons as a grid instead of a list. Use `LayoutBuilder` with a breakpoint (for example `width >= 600`).
- [ ] **Rotation keeps data**: text fields keep their text when rotating (controllers live in the `State` or the view-model, not created in `build`).
- [ ] Screenshots of all your screens in light + dark, phone + tablet.

### Firebase and data (Requirements #2, #3)
- [ ] **Firebase Auth**: email/password register and login, password reset, guest (`signInAnonymously`), logout.
- [ ] Map Firebase errors to clear messages (`wrong-password` → "Wrong email or password", `email-already-in-use`, `network-request-failed`, ...).
- [ ] **Player profile**: on register, create `players/{uid}` in Firestore and a row in the SQLite `players` table.
- [ ] **Unique nickname** (see section 5).
- [ ] **Theme choice saved**: save `light / dark / system` in `shared_preferences`, load it before `runApp` so the first frame already has the right theme.
- [ ] Splash decides the first route from `authChanges`.
- [ ] Swap `FakeAuthRepository` → `FirebaseAuthRepository` in your provider file.

### Voice, daily challenge and finishing
- [ ] **VoiceService** real version:
  - `speak(text)` with `flutter_tts` (language `en-US`, rate from settings).
  - `listen()` with `speech_to_text`; ask for microphone permission the first time.
- [ ] **Voice answer parser** (section 6), used by Part 3.
- [ ] **Voice commands on main screens**: a mic button on Home, Setup and Arena. Commands: "start solo game", "pass and play", "open leaderboard", "my profile", "daily challenge", "go home". Put the command list in `voice_commands.dart` and map each to a route.
- [ ] **Daily challenge** (section 6).
- [ ] **Day streak** on Home (section 6) + schedule the two reminders through `NotificationService`.
- [ ] Guest mode limits: guests can play solo and pass-and-play, but not challenges or leaderboards (show "Create an account to ...").
- [ ] Tests (section 7), report sections (section 8), collect everyone's screenshots, record the 2-minute video, put the report together, create the Git tags.

---

## 4. Data

**SQLite** (your table, in `features/auth/data_sources/players_tables.dart`, registered with `AppDatabase`):
```sql
CREATE TABLE players (
  uid          TEXT PRIMARY KEY,
  nickname     TEXT NOT NULL,
  is_guest     INTEGER NOT NULL DEFAULT 0,
  avatar       TEXT,
  created_at   INTEGER NOT NULL
);
CREATE UNIQUE INDEX idx_players_nickname ON players(nickname COLLATE NOCASE);
```

**Firestore**
```
players/{uid}             { nickname, nicknameLower, avatar, createdAt }
nicknames/{nicknameLower} { uid }          ← makes nicknames unique
daily/{yyyy-MM-dd}        { questions: [...] }  ← the same daily challenge for everyone
```

---

## 5. Unique nickname – how it works

Rules: **3–15 characters** and **unique**.

1. Check length and allowed characters locally first (letters, digits, `_`), with a clear message.
2. Uniqueness can't be checked with a simple "does it exist?" query, because two people could
   register "Ali" at the same moment. Instead use a **Firestore transaction**:
   - read `nicknames/ali`;
   - if it exists → "This nickname is taken";
   - if not → create `nicknames/ali = {uid}` and `players/{uid}` in the **same** transaction.
3. Compare in lowercase, so "Ali" and "ali" are the same nickname.

---

## 6. The tricky logic explained

### Voice answer parser
`parseAnswer(spoken, options)` returns the index 0–3, or `null` if not understood.

| Player says | Result |
|-------------|--------|
| "A", "option A", "answer a", "letter A" | 0 |
| "B", "be", "bee" | 1 |
| "C", "see", "sea" | 2 |
| "D", "dee" | 3 |
| "Paris" (and option C is "Paris") | 2 |
| "um I don't know" | `null` → ask again |

Steps: lowercase and trim → remove words like "option", "answer", "letter", "the" → check
single letters and their sound-alikes → otherwise compare with each option's text (exact match
first, then "contains"). Speech recognition often hears "be" or "see" instead of "B" or "C", which is why the sound-alikes are needed.

### Daily challenge
- Same 10 questions for every player on the same day.
- On Home: read `daily/{today}`. If it does not exist, get 10 questions from `TriviaRepository`
  and create the document in a **transaction** (only the first player of the day creates it).
- Tapping the card opens `/game` with `GameConfig(mode: daily, presetQuestions: ...)`.
- One attempt per day (remember it in `shared_preferences`).

### Day streak
- Number of **consecutive days** the player finished at least one match, counting back from today (or from yesterday, if today has no match yet).
- Comes from `MatchHistoryRepository.playedDays()`.
- Example: played on 1, 2, 3 Dec, today is 4 Dec and not played yet → streak = 3, and the "streak about to end" reminder fires at 20:00 today.

---

## 7. Tests you write

| Type | Test |
|------|------|
| Unit | Nickname validator: 2 chars ✗, 3 ✓, 15 ✓, 16 ✗, spaces/symbols ✗. |
| Unit | Voice answer parser: every row of the table above. |
| Unit | Voice command matcher: "open the leaderboard please" → `/arena?tab=leaderboard`. |
| Unit | Streak calculation: gaps, today played/not played, empty history. |
| Unit | Auth view-model with a mocked `AuthRepository`: loading → success, wrong password → error message. |
| Unit | Theme view-model: saves the choice and loads it again. |
| Widget | Login screen: empty fields show errors; valid input calls `signIn`. |
| Widget | Home screen shows the streak and the 4 mode buttons; dark theme renders. |

---

## 8. Report sections you write

- **Introduction**.
- **UI Design**: a description and screenshots of every screen (collect them from everyone, both themes, phone + tablet).
- Your own **code description** for this part.
- The **Git activity report** (screenshot of the commit graph + repo link) and the `MS1`, `MS2`, `Final` tags.
- Putting the final report together, and recording the **2-minute video**.

---

## 9. Demo day

**Show**: register with a nickname that is already taken → error; register correctly; logout; login;
guest mode; switch dark/light and restart the app (choice kept); rotate the login screen (text
kept); voice command "open leaderboard"; daily challenge and streak.

**Be ready to answer**
- How does Firebase Auth keep the player signed in after the app restarts?
- How do you guarantee a unique nickname if two people register at the same time?
- What is a `ThemeExtension` and why not hard-code colours?
- How does `speech_to_text` work on the emulator? (Tip: turn on the emulator's microphone in Extended controls → Microphone → "Virtual microphone uses host audio input".)
- Why is the theme loaded before `runApp`?

---

## 10. Done when

- [ ] All 5 screens + the profile tab work in light/dark, phone/tablet, and survive rotation.
- [ ] No hard-coded colours or text styles anywhere in your code.
- [ ] Register, login, reset password, guest, logout all work with Firebase.
- [ ] Nickname is unique and 3–15 characters.
- [ ] Theme choice survives an app restart.
- [ ] Voice commands work on the main screens; the parser is used by Part 3.
- [ ] Daily challenge and streak are shown on Home.
- [ ] All your tests pass; report sections written.
