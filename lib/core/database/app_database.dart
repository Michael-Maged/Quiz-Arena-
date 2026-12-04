import 'package:sqflite_sqlcipher/sqlite_api.dart';

import 'table_definition.dart';

/// The one local SQLite database of the app. Owner: Part 4.
///
/// Every part registers its tables **before** the database is first opened:
/// ```dart
/// appDatabase.registerTables(matchTables);
/// final db = await appDatabase.db;
/// ```
/// The [databaseFactory] is the SQLCipher one in the app and `databaseFactoryFfi`
/// (with [inMemoryDatabasePath]) in tests, so repository tests run without a phone.
class AppDatabase {
  AppDatabase({
    required this.databaseFactory,
    required this.path,
    this.version = 1,
  });

  final DatabaseFactory databaseFactory;
  final String path;

  /// Bump this when a part adds a migration.
  final int version;

  final List<TableDefinition> _tables = [];
  Database? _db;
  Future<Database>? _opening;

  /// The registered tables, in registration order.
  List<TableDefinition> get tables => List.unmodifiable(_tables);

  /// Adds a part's tables. Must be called before the database is opened.
  /// Tables with foreign keys must be registered after the tables they point to.
  void registerTables(TableDefinition definition) {
    if (_db != null || _opening != null) {
      throw StateError(
        'registerTables(${definition.name}) was called after the database was opened. '
        'Register all tables at start-up.',
      );
    }
    if (_tables.any((t) => t.name == definition.name)) return;
    _tables.add(definition);
  }

  /// The open database. Opens it the first time (only once, even with parallel callers).
  Future<Database> get db async {
    final current = _db;
    if (current != null && current.isOpen) return current;
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<Database> _open() async {
    final database = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) => _createAll(db),
        onUpgrade: (db, from, to) async {
          await _createAll(db);
          for (var v = from + 1; v <= to; v++) {
            for (final table in _tables) {
              for (final sql in table.migrations[v] ?? const <String>[]) {
                await db.execute(sql);
              }
            }
          }
        },
      ),
    );
    _db = database;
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
  Future<bool> tableExists(String table) async {
    final rows = await (await db).rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
      [table],
    );
    return rows.isNotEmpty;
  }

  /// Closes the database. The next call to [db] opens it again.
  Future<void> close() async {
    final current = _db;
    _db = null;
    if (current != null && current.isOpen) await current.close();
  }
}
