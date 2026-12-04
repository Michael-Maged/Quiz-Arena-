# 0004 – One Firebase project, config kept in the repository

- **Status:** Accepted
- **Part:** 4 (for the whole team) · PR #3 and `.firebaserc` in PR #6
- **Requirement:** #2 – online leaderboards and sync need a backend

## Context

Leaderboards, sign-in (Part 1) and challenges (Part 5) all use Firebase. All five students
must talk to the **same** project, and the app must still start if Firebase isn't available
(e.g. while the project was not configured yet).

## Decision

- One Firebase project: **`quiz-arena-fdd83`**, with Firestore (production mode) and
  Authentication.
- `flutterfire configure --project=quiz-arena-fdd83 --platforms=android` registered the
  Android app `com.michaelmaged.quiz_arena` and generated:
  - `lib/firebase_options.dart` – `DefaultFirebaseOptions.currentPlatform` (API key, app id,
    project id) for Dart;
  - `android/app/google-services.json` – the same for the Android build;
  - `firebase.json` – which files flutterfire generated (and, since PR #5, where
    `firestore.rules` is).
- `android/settings.gradle.kts` and `android/app/build.gradle.kts` add the
  `com.google.gms.google-services` Gradle plugin, which reads `google-services.json`.
- `.firebaserc` sets `quiz-arena-fdd83` as the **default project**, so
  `firebase deploy --only firestore:rules` works without `--project`.
- `lib/main.dart` starts Firebase inside `try/catch`:
  ```dart
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  ```
  It returns `firebaseReady`, which is passed to every part in `AppDependencies`. When it is
  `false`, parts keep using their fakes / offline versions instead of crashing. For Part 4:
  - no `FirestoreScoreUploader` → scores just wait in the queue (ADR 0005);
  - `EmptyLeaderboardRepository` → empty boards (ADR 0008);
  - no connectivity watcher.

### About the GitHub "secret" alert

GitHub's secret scanning flagged the **Google API key** in `firebase_options.dart` and
`google-services.json`. This key is **not a secret**: Firebase ships it inside every app (anyone
can read it from the APK). It only identifies the project. What protects the data is
**`firestore.rules`** (ADR 0007). The alert can be closed as "won't fix"; optionally the key can
be restricted to the Android app in Google Cloud Console → Credentials.

## Alternatives considered

- **Every student runs `flutterfire configure` and the files are git-ignored.** Five chances to
  pick the wrong project, and the key ends up in the APK anyway.
- **One project per student.** Leaderboards would not be shared, and the demo with two emulators
  would not work.

## Consequences

- Cloning the repo is enough to run against the shared backend.
- Security depends on the rules, not on hiding the key, so the rules must be deployed after every
  change (`firebase deploy --only firestore:rules`).
- Uploads are accepted only from real signed-in (non-anonymous) accounts, which needs Part 1's
  real `AuthRepository`.
