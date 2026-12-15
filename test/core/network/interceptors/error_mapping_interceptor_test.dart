import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/config/app_config.dart';
import 'package:quiz_arena/core/network/api_exception.dart';
import 'package:quiz_arena/core/network/dio_client.dart';
import 'package:quiz_arena/core/network/interceptors/error_mapping_interceptor.dart';
import 'package:quiz_arena/core/network/interceptors/logging_interceptor.dart';
import 'package:quiz_arena/core/network/interceptors/retry_interceptor.dart';
import 'package:quiz_arena/core/network/interceptors/token_interceptor.dart';

import '../fake_api_server.dart';

final _request = RequestOptions(path: '/api.php');

/// A Dio with only the error-mapping interceptor, answering [reply] to everything.
Dio _dioAnswering(FakeReply? reply) {
  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))
    ..httpClientAdapter = FakeApiServer((_) => reply);
  dio.interceptors.add(ErrorMappingInterceptor());
  return dio;
}

/// The ApiException that a request to [dio] ends with.
Future<ApiException> _failureOf(Dio dio) async {
  try {
    await dio.get<Object>('/api.php');
  } on DioException catch (e) {
    return e.apiException;
  }
  fail('the request should have failed');
}

void main() {
  group('Dio failures (the rows of the plan)', () {
    test('connectionError → NoInternetException', () async {
      final error = await _failureOf(_dioAnswering(null)); // null = offline
      expect(error, isA<NoInternetException>());
      expect(error.userMessage, 'No internet. Playing with saved questions.');
    });

    test('connectionTimeout and receiveTimeout → ApiTimeoutException', () {
      const timeout = Duration(seconds: 10);
      for (final err in [
        DioException.connectionTimeout(timeout: timeout, requestOptions: _request),
        DioException.receiveTimeout(timeout: timeout, requestOptions: _request),
      ]) {
        final mapped = ErrorMappingInterceptor.map(err);
        expect(mapped, isA<ApiTimeoutException>());
        expect(mapped.userMessage, 'The server is slow. Try again.');
      }
    });

    test('HTTP 429 → RateLimitException', () async {
      final error = await _failureOf(_dioAnswering((429, {})));
      expect(error, isA<RateLimitException>());
      expect(error.userMessage, 'Too many requests. Wait a few seconds.');
    });

    test('HTTP 5xx → ServerException', () async {
      final error = await _failureOf(_dioAnswering((503, {})));
      expect(error, isA<ServerException>());
      expect(error.userMessage, 'Something went wrong. Try again later.');
    });

    test('other HTTP 4xx → ServerException', () async {
      expect(await _failureOf(_dioAnswering((404, {}))), isA<ServerException>());
    });

    test('the original DioException is kept as the cause', () async {
      final error = await _failureOf(_dioAnswering((500, {})));
      expect(error.cause, isA<DioException>());
    });
  });

  group("the API's response_code (HTTP 200)", () {
    Future<ApiException> failureFor(int code) =>
        _failureOf(_dioAnswering((200, {'response_code': code, 'results': []})));

    test('1 → NotEnoughQuestionsException', () async {
      final error = await failureFor(1);
      expect(error, isA<NotEnoughQuestionsException>());
      expect(
        error.userMessage,
        'Not enough questions here. Try fewer questions or another difficulty.',
      );
    });

    test('2 → ServerException', () async {
      expect(await failureFor(2), isA<ServerException>());
    });

    test('5 → RateLimitException', () async {
      expect(await failureFor(5), isA<RateLimitException>());
    });

    test('4 (still empty after a reset) → NotEnoughQuestionsException', () async {
      expect(await failureFor(4), isA<NotEnoughQuestionsException>());
    });

    test('0 and answers without a response_code pass through untouched', () async {
      final ok = await _dioAnswering((200, {'response_code': 0, 'results': []}))
          .get<Map<String, dynamic>>('/api.php');
      expect(ok.data!['response_code'], 0);

      final categories = await _dioAnswering((200, {'trivia_categories': []}))
          .get<Map<String, dynamic>>('/api_category.php');
      expect(categories.data!['trivia_categories'], isEmpty);
    });
  });

  test('an error that is already an ApiException is left as it is', () {
    const original = RateLimitException();
    final err = DioException(requestOptions: _request, error: original);
    expect(err.apiException, same(original));
  });

  group('in the real DioClient', () {
    test('the interceptors are in the planned order', () {
      final ours = DioClient(config: AppConfig.dev)
          .dio
          .interceptors
          .skip(Dio().interceptors.length) // Dio's own built-in one
          .map((i) => i.runtimeType)
          .toList();
      expect(ours, [TokenInterceptor, RetryInterceptor, ErrorMappingInterceptor, LoggingInterceptor]);
    });

    test('offline: asking for questions ends with NoInternetException', () async {
      final client = DioClient(config: AppConfig.prod);
      client.dio.httpClientAdapter = FakeApiServer((_) => null); // offline

      // The token request fails first; its mapped error reaches the caller.
      final error = await _failureOf(client.dio);
      expect(error, isA<NoInternetException>());
    });
  });
}
