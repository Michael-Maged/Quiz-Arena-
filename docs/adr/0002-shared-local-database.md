# 0002 – One shared SQLite database (`AppDatabase`)

- **Status:** Accepted
- **Part:** 4 · PRs #1 (tests, `tableExists`) and the shared setup on `main`
- **Requirement:** #3 – local database with relationships, indexes and versioning

## Context

Four parts store data locally: Part 1 (`players`), Part 2 (`categories`, `cached_questions`),
Part 3 (`matches`, `match_answers`), Part 5 (packs, pending challenge results) and Part 4
(`pending_scores`). The tables point at each other with foreign keys
(`match_answers.match_id → matches.id`). The requirements are:

1. **One** database file, so foreign keys work across parts.
2. Every part can build and test its tables **without waiting** for the others.
3. Foreign keys are enforced, indexes are created, and the schema can be versioned.
4. Repository tests run on a computer, without a phone.

## Decision

Part 4 owns one class, `AppDatabase`. Every part **registers** its tables on it at start-up,
in its own provider file, before the database is opened. `AppDatabase` then creates
everything in one place.

### `lib/core/database/table_definition.dart`

```dart
class TableDefinition {
  final String name;                          // unique, e.g. 'matches'
  final List<String> createStatements;        // CREATE TABLE + CREATE INDEX
  final Map<int, List<String>> migrations;    // version → SQL to run when upgrading to it
}
```

- Statements use `CREATE TABLE IF NOT EXISTS` / `CREATE INDEX IF NOT EXISTS`, so running them
  again is harmless (this is what makes upgrades simple, see below).
- It is `const`, so a part declares its tables as a constant (e.g. `pendingScoresTables`).

### `lib/core/database/app_database.dart`

Constructor:

| Parameter | Meaning |
|-----------|---------|
| `databaseFactory` | Where SQLite comes from. The app passes SQLCipher's `databaseFactory`; tests pass `databaseFactoryFfi` (desktop SQLite). |
| `path` | The file. The app uses `<databases dir>/quiz_arena.db`; tests use `inMemoryDatabasePath`. |
| `version` | Schema version (default 1). Bumped when a migration is added. |
| `passwordProvider` | Returns the encryption key (ADR 0003). `null` = not encrypted (tests). |

Public API:

| Member | What it does |
|--------|--------------|
| `registerTables(def)` | Adds a part's tables. Throws a `StateError` if the database was **ever** opened (tables registered later would silently not exist). A second registration with the same name is ignored, so calling a provider builder twice is safe. Order matters: tables with foreign keys after the tables they point to. |
| `tables` | The registered definitions (read-only). |
| `db` | The open `Database`. Opens it when needed. Parallel callers share **one** opening (`_opening` future), so the file is never opened twice. If a `close()` is in progress, it waits for it first, then reopens. |
| `run((db) => ...)` | Preferred way to query. Same as `db`, but counts the query as "running" (`_active`), so `close()` waits for it (ADR 0003). |
| `tableExists(name)` | Looks the name up in `sqlite_master`. Lets Part 4 read Part 3's tables safely before Part 3 has merged them (ADR 0009). |
| `isOpen` | Whether the database is open right now. |
| `close()` | Waits for an opening in progress and for every running `run`, then closes. Parallel calls share one close (`_closing`). The next `db`/`run` opens it again. |

What happens when the database opens (`_open`):

1. Ask `passwordProvider` for the key (if any) and choose `SqlCipherOpenDatabaseOptions`
   (with `password`) or plain `OpenDatabaseOptions`.
2. `onConfigure`: `PRAGMA foreign_keys = ON`. SQLite turns foreign keys **off** by default,
   and the setting is per connection, so it must run every time the database opens.
3. `onCreate` (first launch): run every registered statement in **one batch** (`_createAll`).
4. `onUpgrade(from, to)`: first `_createAll` again – thanks to `IF NOT EXISTS` this only
   creates tables/indexes that are **new** in this version – then, for each version
   `from+1 … to`, run every table's `migrations[v]` in order (e.g. `ALTER TABLE … ADD COLUMN`).

### How a part uses it

```dart
// in the part's provider file
deps.database.registerTables(matchTables);
// in a repository
final rows = await appDatabase.run((db) => db.query('matches', where: ...));
```

The app's registration order is fixed in `lib/app/providers.dart`:
auth (Part 1) → setup (Part 2) → game (Part 3) → packs (Part 5) → sync (Part 4), which gives
players → categories → cached_questions → matches → match_answers → packs → pending tables.

### Where it is created and provided

- `lib/main.dart` creates the one `AppDatabase` and passes it in `AppDependencies`
  (`lib/app/app_dependencies.dart`) to every part's provider builder.
- `lib/features/sync/sync_providers.dart` (Part 4's provider file) registers
  `pending_scores` and exposes `Provider<AppDatabase>` so any widget can read it.

## Alternatives considered

- **One database per part.** No foreign keys between parts (`match_answers` → `players`),
  more files to encrypt and close, more open connections.
- **An ORM / code generator (drift, floor).** More setup and build steps for five students,
  and the course asks us to show the SQL, indexes and relationships ourselves.
- **Each part opens the database itself.** Nobody would own the version number, and two parts
  could open the file at the same time.
- **Real migrations from day one.** While tables are still being designed, bumping the
  version and reinstalling is simpler. `migrations` is there for after all parts are merged.

## Consequences

- Every part's tables live in one file with real foreign keys and indexes.
- Parts can't add tables after start-up (by design; it throws loudly instead of failing silently).
- Part 4 reviews every schema change (version bump + migration).
- Repository tests of every part run on in-memory SQLite on a laptop (ADR 0011).
