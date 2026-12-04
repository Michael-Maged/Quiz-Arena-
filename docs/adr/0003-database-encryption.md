# 0003 – Encrypt the database, keep the key in secure storage, close it in the background

- **Status:** Accepted
- **Part:** 4 · PR #2
- **Requirement:** #3 – "the local database must be encrypted when the app is inactive"

## Context

The database holds the player's matches, answers and queued scores. If someone copies the
`.db` file off the phone (backup, rooted phone, `adb`), they must not be able to read it.
The requirement says "encrypted when the app is **inactive**", so it is not enough to encrypt
once: nothing decrypted should stay open while the app is in the background.

## Decision

Three layers:

### 1. The file is always encrypted – SQLCipher

- Package `sqflite_sqlcipher`: the same API as `sqflite`, but every page of the file is
  encrypted with AES-256 by SQLCipher.
- `AppDatabase` (ADR 0002) takes a `passwordProvider`. When it is set, the database is opened
  with `SqlCipherOpenDatabaseOptions(password: key)`. Without the key the file is random bytes;
  "DB Browser for SQLite" can't open it.
- The provider is called **every time** the database opens (also after a close/reopen), so the
  key is not kept in `AppDatabase`.

### 2. The key – `lib/core/database/db_key_store.dart`

- `SecretStore` – a tiny interface (`read`, `write`) so tests can use a map instead of the phone.
- `SecureStorageSecretStore` – the real one, using `flutter_secure_storage`. On Android it
  encrypts the value with a key kept in the **Android Keystore** (hardware-backed on most
  phones), so the database key never sits on disk in plain text.
- `DbKeyStore.getOrCreateKey()`:
  1. read `quiz_arena_db_key`; if it exists, return it;
  2. otherwise generate **32 random bytes** with `Random.secure()` (a cryptographically secure
     generator), encode them as base64url, save them, return them.
  - The result is cached in a `Future`, so parallel callers share one lookup and **two
    different keys can never be created** (that would lock us out of our own database).
- The key is never hard-coded: a hard-coded key is inside the APK, and anyone can extract it.

`lib/main.dart` wires it:

```dart
final keyStore = DbKeyStore(const SecureStorageSecretStore());
final database = AppDatabase(
  databaseFactory: databaseFactory,          // SQLCipher's
  path: p.join(await databaseFactory.getDatabasesPath(), 'quiz_arena.db'),
  passwordProvider: keyStore.getOrCreateKey,
);
```

### 3. Closed while inactive – `lib/core/database/db_lifecycle.dart`

- `DatabaseLifecycleGuard` listens with Flutter's `AppLifecycleListener`:
  - `onPause` (app in the background) and `onDetach` (app being destroyed) → `database.close()`.
- Nothing is needed on resume: the next `run`/`db` call reopens the database with the key
  (ADR 0002). A screen that comes back simply queries as usual.
- `close()` **waits for running queries** (`run` counts them in `_active`, and `close` waits
  until it is 0). So a query that is writing a match when the user presses Home is never cut
  off half-way; the database closes right after it finishes.
- A `db` call that arrives while a close is in progress waits for the close and then reopens,
  so nobody gets a closed database.
- The guard is created in `sync_providers.dart` as a non-lazy `Provider` (so it starts with the
  app) and disposed with it.

### Android settings – `android/app/build.gradle.kts`

- `minSdk = maxOf(flutter.minSdkVersion, 23)`: `flutter_secure_storage` needs Android 6
  (API 23) for the Keystore features it uses.

## Alternatives considered

- **Encrypt only some columns ourselves.** Easy to forget a column, and indexes on encrypted
  columns don't work. SQLCipher encrypts everything, including indexes and the schema.
- **Key from the user's password.** Guests have no password, and a forgotten password would
  lose all local history.
- **Hard-coded key or key in `shared_preferences`.** Readable by anyone with the APK or the files.
- **Keep the database open in the background.** Simpler, but then the decrypted connection
  lives in memory while the app is inactive, which is what the requirement forbids.

## Consequences

- The `.db` file pulled with `adb` can't be opened without the key (shown on demo day).
- An unencrypted database from an old build can't be opened with a key: uninstall once
  (noted in `main.dart`).
- If the user clears the app's data, the key is gone together with the database – nothing is lost
  that wasn't already gone.
- Every query should go through `run` so the "wait for running queries" guarantee holds.
- Tests: `test/core/database/encryption_test.dart` (ADR 0011).
