import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/network/api_exception.dart';
import 'package:quiz_arena/features/setup/data_sources/opentdb_api.dart';
import 'package:quiz_arena/features/setup/data_sources/question_cache.dart';
import 'package:quiz_arena/features/setup/data_sources/trivia_tables.dart';
import 'package:quiz_arena/features/setup/repositories/trivia_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../core/network/fake_api_server.dart';
import '../api_fixtures.dart';

/// [n] API questions of "Science & Nature": `<prefix>1?`, `<prefix>2?`, ...
List<Map<String, Object?>> scienceQuestions(String prefix, int n) => [
      for (var i = 1; i <= n; i++)
        apiQuestion(category: 'Science & Nature', question: '$prefix$i?'),
    ];

Set<String> texts(List<Question> questions) => {for (final q in questions) q.text};

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase database;
  late QuestionCache cache;
  late TriviaRepositoryImpl repository;

  // What the fake API does; each test changes these.
  late bool online;
  late FakeReply questionsReply;

  setUp(() {
    online = true;
    questionsReply = (200, {'response_code': 0, 'results': scienceQuestions('Q', 10)});

    final server = FakeApiServer((uri) {
      if (!online) return null; // no internet
      if (uri.path == '/api_category.php') {
        return (200, {
          'trivia_categories': [
            {'id': 17, 'name': 'Science & Nature'},
            {'id': 23, 'name': 'History'},
          ],
        });
      }
      return questionsReply;
    });
    // A plain Dio: these tests are about the repository, not the interceptors
    // (and the retry interceptor's waits would slow them down).
    final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))..httpClientAdapter = server;

    database = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(triviaTables);
    cache = QuestionCache(database: database);
    repository = TriviaRepositoryImpl(api: OpenTdbApi(dio: dio), cache: cache);
  });

  tearDown(() => database.close());

  group('categories', () {
    test('online: from the API, and saved in the cache', () async {
      final categories = await repository.getCategories();

      expect(categories.map((c) => c.name), ['Science & Nature', 'History']);
      expect(await cache.categories(), hasLength(2));
      expect(repository.offlineQuestionCounts, isNull, reason: 'online');
    });

    test('offline: only saved categories that have saved questions, with counts',
        () async {
      await repository.getCategories();
      await repository.getQuestions(categoryId: 17, count: 10); // 10 science saved
      online = false;

      final categories = await repository.getCategories();

      expect(categories.map((c) => c.id), [17], reason: 'History has no questions');
      expect(repository.offlineQuestionCounts, {17: 10});
    });

    test('back online: the full list again, and no offline counts', () async {
      await repository.getCategories();
      await repository.getQuestions(categoryId: 17, count: 10);
      online = false;
      await repository.getCategories();
      online = true;

      expect(await repository.getCategories(), hasLength(2));
      expect(repository.offlineQuestionCounts, isNull);
    });

    test('offline with categories but no questions saved: NoInternetException',
        () async {
      await repository.getCategories();
      online = false;

      await expectLater(repository.getCategories(), throwsA(isA<NoInternetException>()));
    });

    test('offline with nothing saved: NoInternetException', () async {
      online = false;

      await expectLater(repository.getCategories(), throwsA(isA<NoInternetException>()));
    });
  });

  group('questions online', () {
    test('from the API, with the requested category, and saved in the cache', () async {
      await repository.getCategories();

      final questions = await repository.getQuestions(categoryId: 17, count: 10);

      expect(questions, hasLength(10));
      expect(questions.first.text, 'Q1?');
      expect(questions.every((q) => q.categoryId == 17), isTrue);
      expect(await cache.takeQuestions(categoryId: 17, count: 50), hasLength(10));
    });

    test('"any category": the id is found from the category name', () async {
      await repository.getCategories();

      final questions = await repository.getQuestions(count: 10);

      expect(questions.first.categoryId, 17);
    });

    test('unknown category name: still played, but not saved', () async {
      // Categories never loaded, so "Science & Nature" has no known id.
      final questions = await repository.getQuestions(count: 10);

      expect(questions, hasLength(10));
      expect(questions.first.categoryId, isNull);
      expect(await cache.takeQuestions(count: 50), isEmpty);
    });

    test('response_code 1: NotEnoughQuestionsException, even with questions saved',
        () async {
      await repository.getCategories();
      await repository.getQuestions(categoryId: 17, count: 10); // 10 saved
      questionsReply = (200, {'response_code': 1, 'results': <Object?>[]});

      await expectLater(
        repository.getQuestions(categoryId: 17, count: 10),
        throwsA(isA<NotEnoughQuestionsException>()),
      );
    });
  });

  group('questions offline (or the API fails)', () {
    /// Goes online once to save [n] science questions, then goes offline.
    Future<void> saveThenGoOffline(int n) async {
      questionsReply = (200, {'response_code': 0, 'results': scienceQuestions('Q', n)});
      await repository.getCategories();
      await repository.getQuestions(categoryId: 17, count: n);
      online = false;
    }

    test('offline: from the cache, no repeat across games', () async {
      await saveThenGoOffline(10);

      final game1 = await repository.getQuestions(categoryId: 17, count: 5);
      final game2 = await repository.getQuestions(categoryId: 17, count: 5);

      expect({...texts(game1), ...texts(game2)}, hasLength(10));
    });

    test('no-repeat rule, "4 left, want 10": the 4 + 6 others, none twice', () async {
      await saveThenGoOffline(14);
      final game1 = await repository.getQuestions(categoryId: 17, count: 10);
      final leftover = {for (var i = 1; i <= 14; i++) 'Q$i?'}.difference(texts(game1));

      final game2 = await repository.getQuestions(categoryId: 17, count: 10);

      expect(texts(game2), hasLength(10));
      expect(texts(game2).containsAll(leftover), isTrue);
    });

    test('server error (HTTP 500): saved questions are used too', () async {
      await saveThenGoOffline(10);
      online = true;
      questionsReply = (500, {'error': 'down'});

      expect(await repository.getQuestions(categoryId: 17, count: 5), hasLength(5));
    });

    test('offline with nothing saved for this choice: NoInternetException', () async {
      await saveThenGoOffline(10);

      await expectLater(
        repository.getQuestions(categoryId: 23, count: 10), // History: nothing saved
        throwsA(isA<NoInternetException>()),
      );
    });
  });
}
