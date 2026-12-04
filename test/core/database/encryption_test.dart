import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/database/db_key_store.dart';
import 'package:quiz_arena/core/database/db_lifecycle.dart';
import 'package:quiz_arena/core/database/table_definition.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MemorySecretStore implements SecretStore {
  final values = <String, String>{};
  int writes = 0;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    writes++;
    values[key] = value;
  }
}

const _notes = TableDefinition(
  name: 'notes',
  createStatements: ['CREATE TABLE IF NOT EXISTS notes (id INTEGER PRIMARY KEY, text TEXT)'],
);

void main() {
  setUpAll(sqfliteFfiInit);

  group('DbKeyStore', () {
    test('creates a 32-byte key the first time and stores it', () async {
      final store = _MemorySecretStore();

      final key = await DbKeyStore(store).getOrCreateKey();

      expect(base64Url.decode(key), hasLength(DbKeyStore.keyLengthBytes));
      expect(store.values[DbKeyStore.keyName], key);
    });

    test('returns the stored key on later launches', () async {
      final store = _MemorySecretStore();
      final first = await DbKeyStore(store).getOrCreateKey();

      final second = await DbKeyStore(store).getOrCreateKey(); // a new app launch

      expect(second, first);
      expect(store.writes, 1);
    });

    test('parallel callers never create two keys', () async {
      final store = _MemorySecretStore();
      final keyStore = DbKeyStore(store);

      final keys = await Future.wait(List.generate(5, (_) => keyStore.getOrCreateKey()));

      expect(keys.toSet(), hasLength(1));
      expect(store.writes, 1);
    });
  });

  group('AppDatabase with a password', () {
    test('asks for the key every time it opens', () async {
      var calls = 0;
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        passwordProvider: () async {
          calls++;
          return 'secret';
        },
      )..registerTables(_notes);

      await appDb.db;
      await appDb.close();
      await appDb.db;

      expect(calls, 2);
      await appDb.close();
    });

    test('close() waits for a running query to finish', () async {
      final appDb = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
        ..registerTables(_notes);
      final release = Completer<void>();
      var queryFinished = false;

      final running = appDb.run((db) async {
        await db.insert('notes', {'text': 'hello'});
        await release.future; // the query is still "running"
        queryFinished = true;
      });
      await Future<void>.delayed(Duration.zero);

      final closing = appDb.close();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(appDb.isOpen, isTrue, reason: 'must not close in the middle of a query');

      release.complete();
      await running;
      await closing;

      expect(queryFinished, isTrue);
      expect(appDb.isOpen, isFalse);
    });
  });

  testWidgets('DatabaseLifecycleGuard closes the database when the app goes to the background',
      (tester) async {
    final appDb = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(_notes);
    final guard = DatabaseLifecycleGuard(appDb);
    await tester.runAsync(() => appDb.db);
    expect(appDb.isOpen, isTrue);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));

    expect(appDb.isOpen, isFalse);

    // Back in the app: the next query opens it again.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final reopened = await tester.runAsync(() => appDb.tableExists('notes'));
    expect(reopened, isTrue);

    guard.dispose();
    await tester.runAsync(appDb.close);
  });
}
