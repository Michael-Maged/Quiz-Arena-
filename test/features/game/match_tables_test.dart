import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/game/data_sources/match_tables.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

AppDatabase _memoryDb() =>
    AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(matchTables);

Future<List<String>> _names(Database db, String type) async => [
      for (final row in await db.rawQuery(
        'SELECT name FROM sqlite_master WHERE type = ? ORDER BY name',
        [type],
      ))
        row['name']! as String,
    ];

Future<List<String>> _columns(Database db, String table) async => [
      for (final row in await db.rawQuery('PRAGMA table_info($table)')) row['name']! as String,
    ];

Map<String, Object?> _match(String id, {String? playerUid = 'uid-1'}) => {
      'id': id,
      'player_uid': playerUid,
      'mode': 'solo',
      'category_id': 9,
      'difficulty': 'easy',
      'question_count': 1,
      'started_at': 1000,
      'finished_at': 2000,
    };

Map<String, Object?> _answer(String matchId) => {
      'match_id': matchId,
      'player_name': 'Sara',
      'question_order': 0,
      'question_text': 'Sample question?',
      'correct_answer': 'Right',
      'chosen_answer': 'Right',
      'is_correct': 1,
      'time_taken_ms': 4000,
      'points': 180,
    };

void main() {
  setUpAll(sqfliteFfiInit);

  test('creates both tables and both indexes', () async {
    final appDb = _memoryDb();
    final db = await appDb.db;

    expect(await _names(db, 'table'), containsAll(['matches', 'match_answers']));
    expect(
      await _names(db, 'index'),
      containsAll(['idx_matches_player_time', 'idx_answers_match']),
    );
    await appDb.close();
  });

  test('has the exact column names Part 4 reads', () async {
    final appDb = _memoryDb();
    final db = await appDb.db;

    expect(await _columns(db, 'matches'), [
      'id',
      'player_uid',
      'mode',
      'category_id',
      'difficulty',
      'question_count',
      'challenge_id',
      'pack_id',
      'started_at',
      'finished_at',
    ]);
    expect(await _columns(db, 'match_answers'), [
      'id',
      'match_id',
      'player_name',
      'question_order',
      'question_text',
      'correct_answer',
      'chosen_answer',
      'is_correct',
      'time_taken_ms',
      'points',
    ]);
    await appDb.close();
  });

  test('the create statements can run twice (IF NOT EXISTS)', () async {
    final appDb = _memoryDb();
    final db = await appDb.db;

    for (final sql in matchTables.createStatements) {
      await db.execute(sql);
    }
    await appDb.close();
  });

  test('an answer needs its match, and deleting the match deletes its answers', () async {
    final appDb = _memoryDb();
    final db = await appDb.db;

    await expectLater(
      db.insert('match_answers', _answer('missing')),
      throwsA(isA<DatabaseException>()),
    );

    await db.insert('matches', _match('m1'));
    await db.insert('match_answers', _answer('m1'));
    await db.delete('matches', where: 'id = ?', whereArgs: ['m1']);

    expect(await db.query('match_answers'), isEmpty);
    await appDb.close();
  });

  test('player_uid may be NULL (pass-and-play) or a uid not in players', () async {
    final appDb = _memoryDb();
    final db = await appDb.db;

    await db.insert('matches', _match('m1', playerUid: null));
    await db.insert('matches', _match('m2', playerUid: 'fake-uid'));

    expect(await db.query('matches'), hasLength(2));
    await appDb.close();
  });
}
