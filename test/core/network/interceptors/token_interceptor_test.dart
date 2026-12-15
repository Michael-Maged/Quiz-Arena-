import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/network/interceptors/token_interceptor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_api_server.dart';

/// A Dio with only the token interceptor, talking to a fake server.
///
/// [questions] answers `/api.php` (it receives the token that was sent);
/// `/api_token.php` is answered by [tokens].
({Dio dio, FakeApiServer server, TokenInterceptor interceptor}) _setUp({
  required FakeReply Function(String? token) questions,
  FakeTokenEndpoint? tokens,
  SharedPreferences? preferences,
}) {
  final tokenEndpoint = tokens ?? FakeTokenEndpoint();
  final server = FakeApiServer(
    (uri) => uri.path == '/api.php'
        ? questions(uri.queryParameters['token'])
        : tokenEndpoint(uri) ?? (200, {'trivia_categories': []}),
  );
  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))..httpClientAdapter = server;
  final interceptor = TokenInterceptor(dio: dio, preferences: preferences);
  dio.interceptors.add(interceptor);
  return (dio: dio, server: server, interceptor: interceptor);
}

/// A normal successful answer with no questions in it.
const FakeReply _ok = (200, {'response_code': 0, 'results': <Object>[]});

Future<Map<String, dynamic>> _getQuestions(Dio dio) async =>
    (await dio.get<Map<String, dynamic>>('/api.php', queryParameters: {'amount': 10})).data!;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('adding the token', () {
    test('asks for a token first, then adds it to /api.php requests', () async {
      final (:dio, :server, interceptor: _) = _setUp(questions: (_) => _ok);

      await _getQuestions(dio);

      expect(server.requests.map((u) => u.toString()), [
        'https://opentdb.com/api_token.php?command=request',
        'https://opentdb.com/api.php?amount=10&token=T1',
      ]);
    });

    test('reuses the same token for the next requests', () async {
      final (:dio, :server, interceptor: _) = _setUp(questions: (_) => _ok);

      await _getQuestions(dio);
      await _getQuestions(dio);

      expect(server.requestsTo('/api_token.php'), hasLength(1));
      expect(server.requestsTo('/api.php').map((u) => u.queryParameters['token']), ['T1', 'T1']);
    });

    test('two requests at the same time share one token request', () async {
      final (:dio, :server, interceptor: _) = _setUp(questions: (_) => _ok);

      await Future.wait([_getQuestions(dio), _getQuestions(dio)]);

      expect(server.requestsTo('/api_token.php'), hasLength(1));
    });

    test('other paths (categories) get no token', () async {
      final (:dio, :server, interceptor: _) = _setUp(questions: (_) => _ok);

      await dio.get<Object>('/api_category.php');

      expect(server.requests.single.toString(), 'https://opentdb.com/api_category.php');
    });

    test('no internet while asking for a token: the request fails with that error', () async {
      final server = FakeApiServer((_) => null); // every request: offline
      final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))..httpClientAdapter = server;
      dio.interceptors.add(TokenInterceptor(dio: dio));

      await expectLater(
        _getQuestions(dio),
        throwsA(isA<DioException>().having((e) => e.type, 'type', DioExceptionType.connectionError)),
      );
      expect(server.requestsTo('/api.php'), isEmpty); // never sent without a token
    });
  });

  group('response_code 3 (token not found)', () {
    test('gets a new token and the retried request succeeds', () async {
      // T1 has expired; T2 works.
      final (:dio, :server, :interceptor) = _setUp(
        questions: (token) => token == 'T1' ? (200, {'response_code': 3, 'results': []}) : _ok,
      );

      final data = await _getQuestions(dio);

      expect(data['response_code'], 0);
      expect(server.requestsTo('/api.php').map((u) => u.queryParameters['token']), ['T1', 'T2']);
      expect(interceptor.token, 'T2');
    });
  });

  group('response_code 4 (token empty)', () {
    test('resets the token and the retried request succeeds', () async {
      final tokens = FakeTokenEndpoint();
      late final FakeApiServer server;
      // Answers 4 until the token has been reset, then works.
      final setup = _setUp(
        tokens: tokens,
        questions: (_) {
          final wasReset = server.requests.any((u) => u.queryParameters['command'] == 'reset');
          return wasReset ? _ok : (200, {'response_code': 4, 'results': []});
        },
      );
      server = setup.server;

      final data = await _getQuestions(setup.dio);

      expect(data['response_code'], 0);
      expect(server.requests.map((u) => u.toString()), [
        'https://opentdb.com/api_token.php?command=request',
        'https://opentdb.com/api.php?amount=10&token=T1', // → response_code 4
        'https://opentdb.com/api_token.php?command=reset&token=T1',
        'https://opentdb.com/api.php?amount=10&token=T1', // → response_code 0
      ]);
      expect(tokens.issued, 1); // a reset keeps the same token: no new one
    });

    test('retries once only, even if the API keeps answering 4', () async {
      final (:dio, :server, interceptor: _) = _setUp(
        questions: (_) => (200, {'response_code': 4, 'results': []}),
      );

      final data = await _getQuestions(dio);

      // The second answer is handed back as it is: no endless loop.
      expect(data['response_code'], 4);
      expect(server.requestsTo('/api.php'), hasLength(2));
    });
  });

  group('saving the token', () {
    test('is saved in shared_preferences and reused after a restart', () async {
      final preferences = await SharedPreferences.getInstance();
      final first = _setUp(questions: (_) => _ok, preferences: preferences);
      await _getQuestions(first.dio);
      expect(preferences.getString(TokenInterceptor.prefsKey), 'T1');

      // "Restart": a new client with the same saved settings.
      final second = _setUp(questions: (_) => _ok, preferences: preferences);
      await _getQuestions(second.dio);

      expect(second.server.requestsTo('/api_token.php'), isEmpty);
      expect(second.server.requests.single.queryParameters['token'], 'T1');
    });
  });
}
