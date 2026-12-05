import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/auth/data_sources/players_store.dart';
import 'package:quiz_arena/features/auth/data_sources/players_tables.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase database;
  late PlayersStore store;

  setUp(() {
    database = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(playersTables);
    store = PlayersStore(database, clock: () => DateTime(2026, 12, 5));
  });

  tearDown(() => database.close());

  test('saves a player and finds them again', () async {
    await store.save(const PlayerProfile(uid: 'u1', nickname: 'Ali'));

    final found = await store.find('u1');
    expect(found?.nickname, 'Ali');
    expect(found?.isGuest, isFalse);
  });

  test('an unknown uid is not found', () async {
    expect(await store.find('nobody'), isNull);
  });

  test('saving again updates the nickname and keeps the avatar', () async {
    await store.save(const PlayerProfile(uid: 'u1', nickname: 'Ali'));
    await store.setAvatar('u1', 'rocket');

    await store.save(const PlayerProfile(uid: 'u1', nickname: 'Ali_2'));

    expect((await store.find('u1'))?.nickname, 'Ali_2');
    expect(await store.avatar('u1'), 'rocket');
  });

  test('guests are saved with their flag', () async {
    await store.save(const PlayerProfile(uid: 'g1', nickname: 'Guest_ab12', isGuest: true));
    expect((await store.find('g1'))?.isGuest, isTrue);
  });

  test('the index refuses the same nickname in another case', () async {
    await store.save(const PlayerProfile(uid: 'u1', nickname: 'Ali'));
    final db = await database.db;

    expect(
      () => db.insert('players', {'uid': 'u2', 'nickname': 'ALI', 'created_at': 0}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('an out-of-date row with the same nickname is replaced', () async {
    await store.save(const PlayerProfile(uid: 'old', nickname: 'Ali'));

    await store.save(const PlayerProfile(uid: 'new', nickname: 'ali'));

    expect(await store.find('old'), isNull);
    expect((await store.find('new'))?.nickname, 'ali');
  });
}
