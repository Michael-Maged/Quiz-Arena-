import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/packs/data_sources/pack_tables.dart';
import 'package:quiz_arena/features/packs/repositories/firestore_shared_pack_repository.dart';
import 'package:quiz_arena/features/packs/repositories/question_pack_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

Question _question(String id) => Question(
  id: id,
  text: 'Question $id?',
  correctAnswer: 'Correct $id',
  incorrectAnswers: ['Wrong $id A', 'Wrong $id B', 'Wrong $id C'],
);

List<Question> _questions([int count = 5, String prefix = 'q']) => [
  for (var index = 0; index < count; index++) _question('$prefix-$index'),
];

String _firstCode(int seed) {
  final random = Random(seed);
  return List.generate(
    6,
    (_) => _alphabet[random.nextInt(_alphabet.length)],
  ).join();
}

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase database;
  late QuestionPackRepositoryImpl localPacks;
  late FakeFirebaseFirestore firestore;
  late FirestoreSharedPackRepository repository;

  setUp(() {
    database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    )..registerTables(packTables);
    localPacks = QuestionPackRepositoryImpl(database);
    firestore = FakeFirebaseFirestore();
    repository = FirestoreSharedPackRepository(
      firestore: firestore,
      localPacks: localPacks,
      random: Random(17),
    );
  });

  tearDown(() async {
    await database.close();
    await firestore.clearPersistence();
  });

  test('shares an eligible pack and persists its code locally', () async {
    final pack = await localPacks.createPack(
      title: 'Space',
      description: 'Planets',
      questions: _questions(),
    );

    final code = await repository.sharePack(
      packId: pack.id,
      ownerUid: 'owner-1',
      ownerNickname: 'StarPlayer',
    );

    expect(code, hasLength(6));
    final local = (await localPacks.getPack(pack.id))!;
    expect(local.shareCode, code);
    expect(local.ownerUid, 'owner-1');
    final remote = (await firestore.collection('shared_packs').doc(code).get())
        .data()!;
    expect(remote['title'], 'Space');
    expect(remote['description'], 'Planets');
    expect(remote['ownerUid'], 'owner-1');
    expect(remote['ownerNickname'], 'StarPlayer');
    expect(remote['questions'], hasLength(5));
    expect(remote['createdAt'], isA<Timestamp>());
  });

  test(
    'never overwrites a different owner when a generated code collides',
    () async {
      final collisionCode = _firstCode(17);
      await firestore.collection('shared_packs').doc(collisionCode).set({
        'title': 'Existing pack',
        'ownerUid': 'someone-else',
        'ownerNickname': 'Other',
        'questions': [],
        'description': null,
        'createdAt': Timestamp.now(),
      });
      final pack = await localPacks.createPack(
        title: 'My pack',
        questions: _questions(),
      );

      final code = await repository.sharePack(
        packId: pack.id,
        ownerUid: 'owner-1',
        ownerNickname: 'StarPlayer',
      );

      expect(code, isNot(collisionCode));
      expect(
        (await firestore.collection('shared_packs').doc(collisionCode).get())
            .data()?['title'],
        'Existing pack',
      );
    },
  );

  test('reuses an existing code when the same owner shares again', () async {
    final pack = await localPacks.createPack(
      title: 'My pack',
      questions: _questions(),
    );
    final code = await repository.sharePack(
      packId: pack.id,
      ownerUid: 'owner-1',
      ownerNickname: 'StarPlayer',
    );
    final createdAt =
        (await firestore.collection('shared_packs').doc(code).get())
            .data()!['createdAt'];

    final reusedCode = await repository.sharePack(
      packId: pack.id,
      ownerUid: 'owner-1',
      ownerNickname: 'NewNickname',
    );
    final remote = (await firestore.collection('shared_packs').doc(code).get())
        .data()!;

    expect(reusedCode, code);
    expect(remote['ownerNickname'], 'NewNickname');
    expect(remote['createdAt'], createdAt);
  });

  test('requires 5 to 50 questions before sharing', () async {
    for (final count in [4, 51]) {
      final pack = await localPacks.createPack(
        title: 'Draft $count',
        questions: _questions(count, 'draft-$count'),
      );

      await expectLater(
        repository.sharePack(
          packId: pack.id,
          ownerUid: 'owner-1',
          ownerNickname: 'StarPlayer',
        ),
        throwsA(isA<ArgumentError>()),
      );
    }
    expect((await firestore.collection('shared_packs').get()).docs, isEmpty);
  });

  test(
    'imports a shared pack into SQLite and repeated imports are idempotent',
    () async {
      final code = 'ABC234';
      await firestore.collection('shared_packs').doc(code).set({
        'title': 'Imported space',
        'description': 'A shared description',
        'ownerUid': 'owner-1',
        'ownerNickname': 'StarPlayer',
        'questions': [for (final question in _questions()) question.toMap()],
        'createdAt': Timestamp.fromDate(DateTime.utc(2026, 1, 1)),
      });

      final first = await repository.importPack(' abc234 ');
      await firestore.collection('shared_packs').doc(code).delete();
      final second = await repository.importPack(code);

      expect(first.id, second.id);
      expect(first.title, 'Imported space');
      expect(first.ownerUid, 'owner-1');
      expect(first.description, 'A shared description');
      expect(first.shareCode, code);
      expect(first.isImported, isTrue);
      expect(first.questions, hasLength(5));

      await firestore.collection('shared_packs').doc('XYZ234').set({
        'title': 'Another shared pack',
        'description': null,
        'ownerUid': 'owner-1',
        'ownerNickname': 'StarPlayer',
        'questions': [for (final question in _questions()) question.toMap()],
        'createdAt': Timestamp.now(),
      });
      final otherPack = await repository.importPack('XYZ234');
      expect(otherPack.questions, hasLength(5));
      expect(await localPacks.getPacks(imported: true), hasLength(2));
    },
  );

  test(
    'rejects invalid codes, missing packs, and malformed shared data',
    () async {
      await expectLater(
        repository.importPack('bad'),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        repository.importPack('ABC234'),
        throwsA(isA<SharedPackNotFoundException>()),
      );
      await firestore.collection('shared_packs').doc('ABC234').set({
        'title': 'Malformed',
        'ownerUid': 'owner-1',
      });
      await expectLater(
        repository.importPack('ABC234'),
        throwsA(isA<FormatException>()),
      );
      expect(await localPacks.getPacks(), isEmpty);
    },
  );
}
