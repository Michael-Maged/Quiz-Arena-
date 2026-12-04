import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/database/table_definition.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _parents = TableDefinition(
  name: 'parents',
  createStatements: [
    'CREATE TABLE IF NOT EXISTS parents (id TEXT PRIMARY KEY, name TEXT NOT NULL)',
  ],
);

const _children = TableDefinition(
  name: 'children',
  createStatements: [
    'CREATE TABLE IF NOT EXISTS children ('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'parent_id TEXT NOT NULL REFERENCES parents(id) ON DELETE CASCADE)',
    'CREATE INDEX IF NOT EXISTS idx_children_parent ON children(parent_id)',
  ],
);

AppDatabase _memoryDb({int version = 1, String path = inMemoryDatabasePath}) =>
    AppDatabase(databaseFactory: databaseFactoryFfi, path: path, version: version);

void main() {
  setUpAll(sqfliteFfiInit);

  test('creates every registered table and index', () async {
    final appDb = _memoryDb()
      ..registerTables(_parents)
      ..registerTables(_children);

    expect(await appDb.tableExists('parents'), isTrue);
    expect(await appDb.tableExists('children'), isTrue);
    expect(await appDb.tableExists('missing'), isFalse);

    final indexes = await (await appDb.db).rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'idx_children_parent'",
    );
    expect(indexes, hasLength(1));
    await appDb.close();
  });

  test('foreign keys are enforced and cascade on delete', () async {
    final appDb = _memoryDb()
      ..registerTables(_parents)
      ..registerTables(_children);
    final db = await appDb.db;

    await expectLater(
      db.insert('children', {'parent_id': 'nobody'}),
      throwsA(isA<DatabaseException>()),
    );

    await db.insert('parents', {'id': 'p1', 'name': 'Parent'});
    await db.insert('children', {'parent_id': 'p1'});
    await db.delete('parents', where: 'id = ?', whereArgs: ['p1']);

    expect(await db.query('children'), isEmpty);
    await appDb.close();
  });

  test('registering the same table twice is ignored', () {
    final appDb = _memoryDb()
      ..registerTables(_parents)
      ..registerTables(_parents);

    expect(appDb.tables, hasLength(1));
  });

  test('registering after the database is open throws', () async {
    final appDb = _memoryDb()..registerTables(_parents);
    await appDb.db;

    expect(() => appDb.registerTables(_children), throwsStateError);
    await appDb.close();
  });

  test('parallel callers get the same opened database', () async {
    final appDb = _memoryDb()..registerTables(_parents);

    final both = await Future.wait([appDb.db, appDb.db]);

    expect(identical(both[0], both[1]), isTrue);
    await appDb.close();
  });

  test('close() then db opens it again', () async {
    final appDb = _memoryDb()..registerTables(_parents);
    final first = await appDb.db;

    await appDb.close();
    expect(first.isOpen, isFalse);

    final second = await appDb.db;
    expect(second.isOpen, isTrue);
    await appDb.close();
  });

  test('upgrading runs migrations and creates tables added later', () async {
    // A real file is needed here: an in-memory database disappears when closed.
    final path = '${await databaseFactoryFfi.getDatabasesPath()}/upgrade_test.db';
    await databaseFactoryFfi.deleteDatabase(path);

    final v1 = _memoryDb(path: path)..registerTables(_parents);
    await v1.db;
    await v1.close();

    const parentsV2 = TableDefinition(
      name: 'parents',
      createStatements: [
        'CREATE TABLE IF NOT EXISTS parents (id TEXT PRIMARY KEY, name TEXT NOT NULL)',
      ],
      migrations: {
        2: ['ALTER TABLE parents ADD COLUMN age INTEGER'],
      },
    );
    final v2 = _memoryDb(path: path, version: 2)
      ..registerTables(parentsV2)
      ..registerTables(_children);
    final db = await v2.db;

    await db.insert('parents', {'id': 'p1', 'name': 'Parent', 'age': 40});
    expect(await v2.tableExists('children'), isTrue);

    await v2.close();
    await databaseFactoryFfi.deleteDatabase(path);
  });
}
