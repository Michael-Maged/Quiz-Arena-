import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/category.dart';
import 'package:quiz_arena/core/contracts/models/enums.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/setup/data_sources/question_cache.dart';
import 'package:quiz_arena/features/setup/data_sources/trivia_tables.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const science = Category(id: 17, name: 'Science & Nature');
const history = Category(id: 23, name: 'History');

/// [n] questions `<prefix>1`, `<prefix>2`, ... of one category and difficulty.
List<Question> questions(
  String prefix,
  int n, {
  int categoryId = 17,
  Difficulty difficulty = Difficulty.easy,
}) =>
    [
      for (var i = 1; i <= n; i++)
        Question(
          id: '$prefix$i',
          categoryId: categoryId,
          difficulty: difficulty,
          text: 'Question $prefix$i?',
          correctAnswer: 'Right $i',
          incorrectAnswers: ['Wrong A$i', 'Wrong B$i', 'Wrong C$i'],
        ),
    ];

Set<String> ids(List<Question> list) => {for (final q in list) q.id};

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase database;
  late QuestionCache cache;

  /// How many questions of [categoryId] are marked used right now.
  Future<int> usedCount(int categoryId) => database.run((db) async {
        final rows = await db.rawQuery(
          'SELECT COUNT(*) AS n FROM cached_questions WHERE category_id = ? AND used = 1',
          [categoryId],
        );
        return rows.first['n'] as int;
      });

  setUp(() async {
    // A fresh in-memory database for every test (closed again in tearDown).
    database = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(triviaTables);
    cache = QuestionCache(database: database, clock: () => DateTime.utc(2026, 12, 15));
    await cache.saveCategories([science, history]);
  });

  tearDown(() => database.close());

  group('tables', () {
    test('both tables and the index are created', () async {
      expect(await database.tableExists('categories'), isTrue);
      expect(await database.tableExists('cached_questions'), isTrue);
      final index = await database.run((db) => db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name = 'idx_cached_q_cat_used'",
          ));
      expect(index, hasLength(1));
    });
  });

  group('categories', () {
    test('saved and read back, A → Z', () async {
      expect(await cache.categories(), [history, science]);
    });

    test('saving again updates the name, with no duplicate, and keeps the questions',
        () async {
      await cache.saveQuestions(questions('s', 2));

      await cache.saveCategories([const Category(id: 17, name: 'Science')]);

      expect(await cache.categories(),
          [history, const Category(id: 17, name: 'Science')]);
      expect(await cache.takeQuestions(categoryId: 17, count: 5), hasLength(2));
    });

    test('fetched_at comes from the clock', () async {
      final rows = await database.run((db) => db.query('categories', limit: 1));
      expect(rows.single['fetched_at'], DateTime.utc(2026, 12, 15).millisecondsSinceEpoch);
    });
  });

  group('questions', () {
    test('a question comes back exactly as it was saved', () async {
      final original = Question(
        id: 'q1',
        categoryId: 17,
        difficulty: Difficulty.hard,
        text: 'Which planet is "red"?',
        correctAnswer: 'Mars',
        incorrectAnswers: const ['Venus', 'Jupiter', "Saturn's moon"],
      );
      await cache.saveQuestions([original]);

      final back = (await cache.takeQuestions(count: 1)).single;

      expect(back.toMap(), original.toMap());
    });

    test('the same question saved twice is stored once and keeps its used mark',
        () async {
      await cache.saveQuestions(questions('s', 3));
      await cache.takeQuestions(categoryId: 17, count: 3); // all 3 used now

      await cache.saveQuestions(questions('s', 3)); // downloaded again

      expect(await usedCount(17), 3);
      final rows = await database.run((db) => db.query('cached_questions'));
      expect(rows, hasLength(3));
    });

    test('a question with no category is skipped', () async {
      await cache.saveQuestions([
        const Question(id: 'x', text: 'No category?', correctAnswer: 'a',
            incorrectAnswers: ['b', 'c', 'd']),
      ]);

      expect(await cache.takeQuestions(count: 5), isEmpty);
    });

    test('category and difficulty filters, and null means "any"', () async {
      await cache.saveQuestions([
        ...questions('se', 3),
        ...questions('sh', 2, difficulty: Difficulty.hard),
        ...questions('he', 4, categoryId: 23),
      ]);

      expect(ids(await cache.takeQuestions(categoryId: 17, difficulty: Difficulty.hard, count: 10)),
          {'sh1', 'sh2'});
      expect(ids(await cache.takeQuestions(categoryId: 23, count: 10)),
          {'he1', 'he2', 'he3', 'he4'});
      expect(await cache.takeQuestions(difficulty: Difficulty.easy, count: 10), hasLength(7));
    });

    test('questionCounts: saved questions per category, used ones included', () async {
      await cache.saveQuestions([
        ...questions('s', 32),
        ...questions('h', 10, categoryId: 23),
      ]);
      await cache.takeQuestions(categoryId: 17, count: 5);

      expect(await cache.questionCounts(), {17: 32, 23: 10});
    });

    test('an empty cache gives an empty list', () async {
      expect(await cache.takeQuestions(categoryId: 17, count: 10), isEmpty);
    });
  });

  group('no-repeat rule', () {
    test('30 cached, 10 per game: no repeat in 3 games, then a new cycle', () async {
      await cache.saveQuestions(questions('s', 30));

      final game1 = await cache.takeQuestions(categoryId: 17, count: 10);
      final game2 = await cache.takeQuestions(categoryId: 17, count: 10);
      final game3 = await cache.takeQuestions(categoryId: 17, count: 10);

      expect({...ids(game1), ...ids(game2), ...ids(game3)}, hasLength(30));
      expect(await usedCount(17), 30);

      // Everything was used: the 4th game starts a new cycle.
      final game4 = await cache.takeQuestions(categoryId: 17, count: 10);
      expect(ids(game4), hasLength(10));
      expect(await usedCount(17), 10);
    });

    test('"4 left, want 10": takes the 4, resets, then 6 others (never those 4)',
        () async {
      await cache.saveQuestions(questions('s', 14));
      final game1 = await cache.takeQuestions(categoryId: 17, count: 10);
      final leftover = ids(questions('s', 14)).difference(ids(game1));
      expect(leftover, hasLength(4));

      final game2 = await cache.takeQuestions(categoryId: 17, count: 10);

      expect(ids(game2), hasLength(10), reason: 'no question twice in one game');
      expect(ids(game2).containsAll(leftover), isTrue, reason: 'the 4 unused come first');
      expect(ids(game2).difference(leftover), hasLength(6),
          reason: '6 more from the new cycle, none of them one of the 4');
      // New cycle: the 10 of game 2 are used, the other 4 are fresh again.
      expect(await usedCount(17), 10);
    });

    test('fewer cached than asked: gives them all once, never twice', () async {
      await cache.saveQuestions(questions('s', 3));

      final game = await cache.takeQuestions(categoryId: 17, count: 10);

      expect(game, hasLength(3));
      expect(ids(game), hasLength(3));
    });

    test('a new cycle in one category does not touch another category', () async {
      await cache.saveQuestions([
        ...questions('s', 5),
        ...questions('h', 5, categoryId: 23),
      ]);
      await cache.takeQuestions(categoryId: 23, count: 3);

      await cache.takeQuestions(categoryId: 17, count: 5); // all of science
      await cache.takeQuestions(categoryId: 17, count: 2); // science: new cycle

      expect(await usedCount(23), 3, reason: 'history keeps its marks');
    });

    test('two games taken at the same time never share a question', () async {
      await cache.saveQuestions(questions('s', 10));

      final results = await Future.wait([
        cache.takeQuestions(categoryId: 17, count: 5),
        cache.takeQuestions(categoryId: 17, count: 5),
      ]);

      expect({...ids(results[0]), ...ids(results[1])}, hasLength(10));
    });
  });
}
