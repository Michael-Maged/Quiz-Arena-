import 'dart:async';

import 'package:sqflite_sqlcipher/sqlite_api.dart';

import 'table_definition.dart';

/// The one local SQLite database of the app. Owner: Part 4.
///
/// Every part registers its tables **before** the database is first opened:
/// ```dart
/// appDatabase.registerTables(matchTables);
/// final rows = await appDatabase.run((db) => db.query('matches'));
/// ```
/// The [databaseFactory] is the SQLCipher one in the app and `databaseFactoryFfi`
/// (with [inMemoryDatabasePath]) in tests, so repository tests run without a phone.
///
/// **Encryption**: with a [passwordProvider] the file is encrypted with SQLCipher,
/// so it can't be read without the key. `DatabaseLifecycleGuard` also closes the
/// database while the app is in the background, so nothing decrypted stays open.
class AppDatabase {
  AppDatabase({
    required this.databaseFactory,
    required this.path,
    this.version = 1,
    this.passwordProvider,
  });

  final DatabaseFactory databaseFactory;
  final String path;

  /// Bump this when a part adds a migration.
  final int version;

  /// Returns the SQLCipher key. `null` (as in tests) means no encryption.
  final Future<String> Function()? passwordProvider;

  final List<TableDefinition> _tables = [];
  Database? _db;
  Future<Database>? _opening;
  Future<void>? _closing;
  bool _everOpened = false;

  /// Number of [run] calls in progress. [close] waits until it is 0.
  int _active = 0;
  Completer<void>? _idle;

  /// The registered tables, in registration order.
  List<TableDefinition> get tables => List.unmodifiable(_tables);

  /// Whether the database is open right now.
  bool get isOpen => _db?.isOpen ?? false;

  /// Adds a part's tables. Must be called before the database is first opened.
  /// Tables with foreign keys must be registered after the tables they point to.
  void registerTables(TableDefinition definition) {
    if (_everOpened || _opening != null) {
      throw StateError(
        'registerTables(${definition.name}) was called after the database was opened. '
        'Register all tables at start-up.',
      );
    }
    if (_tables.any((t) => t.name == definition.name)) return;
    _tables.add(definition);
  }

  /// The open database. Opens it when needed (only once, even with parallel callers).
  ///
  /// Prefer [run], which also makes [close] wait for your query to finish.
  Future<Database> get db async {
    final closing = _closing;
    if (closing != null) await closing;
    final current = _db;
    if (current != null && current.isOpen) return current;
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  /// Runs [action] on the open database. While any [run] is in progress,
  /// [close] waits, so a query is never cut off when the app goes to the background.
  Future<T> run<T>(Future<T> Function(Database db) action) async {
    final database = await db;
    _active++;
    try {
      return await action(database);
    } finally {
      _active--;
      if (_active == 0) {
        _idle?.complete();
        _idle = null;
      }
    }
  }

  Future<Database> _open() async {
    final password = await passwordProvider?.call();

    Future<void> onConfigure(Database db) => db.execute('PRAGMA foreign_keys = ON');
    Future<void> onCreate(Database db, int _) => _createAll(db);
    Future<void> onUpgrade(Database db, int from, int to) async {
      await _createAll(db);
      for (var v = from + 1; v <= to; v++) {
        for (final table in _tables) {
          for (final sql in table.migrations[v] ?? const <String>[]) {
            await db.execute(sql);
          }
        }
      }
    }

    final options = password == null
        ? OpenDatabaseOptions(
            version: version,
            onConfigure: onConfigure,
            onCreate: onCreate,
            onUpgrade: onUpgrade,
          )
        : SqlCipherOpenDatabaseOptions(
            version: version,
            onConfigure: onConfigure,
            onCreate: onCreate,
            onUpgrade: onUpgrade,
            password: password,
          );

    final database = await databaseFactory.openDatabase(path, options: options);
    _db = database;
    _everOpened = true;
    return database;
  }

  Future<void> _createAll(Database db) async {
    final batch = db.batch();
    for (final table in _tables) {
      for (final sql in table.createStatements) {
        batch.execute(sql);
      }
    }
    await batch.commit(noResult: true);
  }

  /// Whether a table exists. Lets a part read another part's table safely
  /// before that part has registered it (for example history before `matches` exists).
  Future<bool> tableExists(String table) => run((db) async {
        final rows = await db.rawQuery(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
          [table],
        );
        return rows.isNotEmpty;
      });

  /// Waits for running [run] calls, then closes the database.
  /// The next call to [db] or [run] opens it again.
  Future<void> close() => _closing ??= _close().whenComplete(() => _closing = null);

  Future<void> _close() async {
    final opening = _opening;
    if (opening != null) await opening;
    if (_active > 0) {
      _idle ??= Completer<void>();
      await _idle!.future;
    }
    final current = _db;
    _db = null;
    if (current != null && current.isOpen) await current.close();
  }
}
