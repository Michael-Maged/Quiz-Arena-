import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/core/contracts/models/question_pack.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/packs/data_sources/pack_tables.dart';
import 'package:quiz_arena/features/packs/repositories/question_pack_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Question _question(String id, {String? text}) => Question(
  id: id,
  text: text ?? 'Question $id?',
  correctAnswer: 'Correct $id',
  incorrectAnswers: ['Wrong $id A', 'Wrong $id B', 'Wrong $id C'],
);

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase database;
  late QuestionPackRepositoryImpl repository;

  setUp(() {
    database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    )..registerTables(packTables);
    repository = QuestionPackRepositoryImpl(database);
  });

  tearDown(() => database.close());

  test(
    'creates an owned pack and reads questions in their saved order',
    () async {
      final pack = await repository.createPack(
        title: '  Space  ',
        ownerUid: 'player-1',
        description: '  Planets and stars  ',
        questions: [_question('q-2'), _question('q-1')],
      );

      final loaded = (await repository.getPack(pack.id))!;
      expect(loaded.title, 'Space');
      expect(loaded.description, 'Planets and stars');
      expect(loaded.ownerUid, 'player-1');
      expect(loaded.isImported, isFalse);
      expect(loaded.createdAt, pack.createdAt);
      expect(loaded.updatedAt, pack.updatedAt);
      expect(loaded.questions.map((question) => question.id), ['q-2', 'q-1']);
      expect(loaded.questions.first.text, 'Question q-2?');
      expect(loaded.questions.first.allAnswers, [
        'Correct q-2',
        'Wrong q-2 A',
        'Wrong q-2 B',
        'Wrong q-2 C',
      ]);
    },
  );

  test('allows empty draft packs and filters imported packs', () async {
    final owned = await repository.createPack(title: 'My draft');
    final imported = await repository.createPack(
      title: 'Shared pack',
      imported: true,
      shareCode: 'AB12CD',
    );

    expect((await repository.getPacks(imported: false)).map((p) => p.id), [
      owned.id,
    ]);
    expect((await repository.getPacks(imported: true)).map((p) => p.id), [
      imported.id,
    ]);
    expect(imported.shareCode, 'AB12CD');
    expect(imported.isImported, isTrue);
    expect((await repository.getPack(owned.id))!.questions, isEmpty);
    expect(await repository.getPack('missing'), isNull);
  });

  test(
    'updates pack fields and replaces its questions transactionally',
    () async {
      final original = await repository.createPack(
        title: 'Old title',
        description: 'Old description',
        questions: [_question('q-old')],
      );
      final changed = QuestionPack(
        id: original.id,
        ownerUid: original.ownerUid,
        title: 'New title',
        description: 'New description',
        shareCode: original.shareCode,
        isImported: original.isImported,
        questions: [_question('q-new-1'), _question('q-new-2')],
        createdAt: original.createdAt,
        updatedAt: original.updatedAt,
      );

      final updated = await repository.updatePack(changed);
      final loaded = (await repository.getPack(original.id))!;

      expect(updated.createdAt, original.createdAt);
      expect(updated.updatedAt.isBefore(original.updatedAt), isFalse);
      expect(loaded.title, 'New title');
      expect(loaded.description, 'New description');
      expect(loaded.questions.map((question) => question.id), [
        'q-new-1',
        'q-new-2',
      ]);

      final storedQuestions = await database.run(
        (db) => db.query('pack_questions'),
      );
      expect(storedQuestions, hasLength(2));
    },
  );

  test('deleting a pack cascades to its questions', () async {
    final pack = await repository.createPack(
      title: 'Delete me',
      questions: [_question('q-1'), _question('q-2')],
    );

    await repository.deletePack(pack.id);

    expect(await repository.getPack(pack.id), isNull);
    expect(await database.run((db) => db.query('pack_questions')), isEmpty);
  });

  test('rejects invalid titles and malformed question content', () async {
    await expectLater(
      repository.createPack(title: '  '),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      repository.createPack(
        title: 'Invalid question',
        questions: [
          Question(
            id: 'bad',
            text: 'Question?',
            correctAnswer: 'Same',
            incorrectAnswers: ['same', 'Other', 'Another'],
          ),
        ],
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(await repository.getPacks(), isEmpty);
  });

  test('updating a missing pack fails explicitly', () async {
    final missing = QuestionPack(
      id: 'missing',
      title: 'Missing',
      questions: const [],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

    await expectLater(repository.updatePack(missing), throwsStateError);
  });
}
