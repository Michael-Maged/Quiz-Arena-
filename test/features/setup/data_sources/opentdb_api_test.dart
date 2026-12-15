import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/config/app_config.dart';
import 'package:quiz_arena/core/contracts/models/enums.dart';
import 'package:quiz_arena/core/network/api_exception.dart';
import 'package:quiz_arena/core/network/dio_client.dart';
import 'package:quiz_arena/features/setup/data_sources/opentdb_api.dart';

import '../../../core/network/fake_api_server.dart';
import '../api_fixtures.dart';

/// The real stack: DioClient (all interceptors) talking to a fake server.
/// Prod config, so the console stays quiet.
(OpenTdbApi, FakeApiServer) realStack(FakeReply? Function(Uri uri) apiPhp) {
  final tokens = FakeTokenEndpoint();
  final server = FakeApiServer(
    (uri) => uri.path == '/api_token.php' ? tokens(uri) : apiPhp(uri),
  );
  final client = DioClient(config: AppConfig.prod);
  client.dio.httpClientAdapter = server;
  return (OpenTdbApi(dio: client.dio), server);
}

/// A plain Dio with no interceptors, to check OpenTdbApi still throws our
/// exceptions on its own. (Also used for HTTP 500: the real stack would retry
/// it with 1-2-4 s waits.)
OpenTdbApi plainApi(FakeReply? Function(Uri uri) reply) {
  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))
    ..httpClientAdapter = FakeApiServer(reply);
  return OpenTdbApi(dio: dio);
}

FakeReply questionsReply(List<Map<String, Object?>> results) =>
    (200, {'response_code': 0, 'results': results});

void main() {
  group('with the real DioClient', () {
    test('fetchCategories reads the category list', () async {
      final (api, _) = realStack((uri) => (200, {
            'trivia_categories': [
              {'id': 9, 'name': 'General Knowledge'},
              {'id': 18, 'name': 'Science: Computers'},
            ],
          }));

      final categories = await api.fetchCategories();

      expect(categories.map((c) => (c.id, c.name)),
          [(9, 'General Knowledge'), (18, 'Science: Computers')]);
    });

    test('fetchQuestions sends the right query, token included', () async {
      final (api, server) = realStack((uri) => questionsReply([apiQuestion()]));

      await api.fetchQuestions(amount: 10, categoryId: 18, difficulty: Difficulty.hard);

      expect(server.requestsTo('/api.php').single.queryParameters, {
        'amount': '10',
        'category': '18',
        'difficulty': 'hard',
        'type': 'multiple',
        'encode': 'base64',
        'token': 'T1',
      });
    });

    test('"any" category and difficulty are left out of the URL', () async {
      final (api, server) = realStack((uri) => questionsReply([apiQuestion()]));

      await api.fetchQuestions(amount: 5);

      final query = server.requestsTo('/api.php').single.queryParameters;
      expect(query.containsKey('category'), isFalse);
      expect(query.containsKey('difficulty'), isFalse);
      expect(query['amount'], '5');
    });

    test('more than 50 asks for 50', () async {
      final (api, server) = realStack((uri) => questionsReply([apiQuestion()]));

      await api.fetchQuestions(amount: 80);

      expect(server.requestsTo('/api.php').single.queryParameters['amount'], '50');
    });

    test('questions come back decoded, and true/false ones are dropped', () async {
      final (api, _) = realStack((uri) => questionsReply([
            apiQuestion(),
            apiQuestion(type: 'boolean', correct: 'True', incorrect: ['False']),
          ]));

      final questions = await api.fetchQuestions(amount: 2);

      expect(questions.single.text, 'What does CPU stand for?');
      expect(questions.single.correctAnswer, 'Central Processing Unit');
    });

    test('response_code 1 → NotEnoughQuestionsException', () async {
      final (api, _) = realStack((uri) => (200, {'response_code': 1, 'results': []}));

      await expectLater(
        api.fetchQuestions(amount: 50, categoryId: 30, difficulty: Difficulty.hard),
        throwsA(isA<NotEnoughQuestionsException>()),
      );
    });

    test('offline → NoInternetException (never a DioException)', () async {
      final (api, _) = realStack((uri) => null);

      await expectLater(api.fetchCategories(), throwsA(isA<NoInternetException>()));
      await expectLater(
          api.fetchQuestions(amount: 10), throwsA(isA<NoInternetException>()));
    });
  });

  group('with a plain Dio (no interceptors)', () {
    test('response_code is still checked', () async {
      final api = plainApi((uri) => (200, {'response_code': 1, 'results': []}));

      await expectLater(
          api.fetchQuestions(amount: 10), throwsA(isA<NotEnoughQuestionsException>()));
    });

    test('offline → NoInternetException', () async {
      final api = plainApi((uri) => null);

      await expectLater(api.fetchCategories(), throwsA(isA<NoInternetException>()));
    });

    test('HTTP 500 → ServerException', () async {
      final api = plainApi((uri) => (500, {'error': 'boom'}));

      await expectLater(api.fetchCategories(), throwsA(isA<ServerException>()));
    });

    test('text that is not base64 → ServerException', () async {
      final api = plainApi(
        (uri) => questionsReply([
          {...apiQuestion(), 'question': 'not base64!'},
        ]),
      );

      await expectLater(api.fetchQuestions(amount: 1), throwsA(isA<ServerException>()));
    });

    test('a broken answer (results is not a list) → ServerException', () async {
      final api = plainApi((uri) => (200, {'response_code': 0, 'results': 'oops'}));

      await expectLater(api.fetchQuestions(amount: 1), throwsA(isA<ServerException>()));
    });
  });
}
