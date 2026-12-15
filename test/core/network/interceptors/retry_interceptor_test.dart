import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/config/app_config.dart';
import 'package:quiz_arena/core/network/dio_client.dart';
import 'package:quiz_arena/core/network/interceptors/retry_interceptor.dart';
import 'package:quiz_arena/core/network/interceptors/token_interceptor.dart';

/// A fake clock: "sleeping" just moves the time forward and remembers how long.
class _FakeTime {
  DateTime now = DateTime(2026, 12, 15, 10);
  final waits = <Duration>[];

  DateTime clock() => now;

  Future<void> sleep(Duration duration) async {
    waits.add(duration);
    now = now.add(duration);
  }
}

/// A fake server that follows a script: one outcome per call
/// (the last one repeats). It also remembers *when* each call arrived.
class _ScriptedServer implements HttpClientAdapter {
  _ScriptedServer(this.script, this.time);

  /// `ok`, `timeout`, `offline`, `code5`, or an HTTP status such as `500`.
  final List<String> script;
  final _FakeTime time;
  final callTimes = <DateTime>[];

  int get calls => callTimes.length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, _, _) async {
    final outcome = script[calls < script.length ? calls : script.length - 1];
    callTimes.add(time.now);
    switch (outcome) {
      case 'timeout':
        throw DioException.receiveTimeout(
          timeout: const Duration(seconds: 10),
          requestOptions: options,
        );
      case 'offline':
        throw DioException.connectionError(requestOptions: options, reason: 'offline');
      case 'ok':
        return _json(200, '{"response_code":0,"results":[]}');
      case 'code5':
        return _json(200, '{"response_code":5,"results":[]}');
      default:
        return _json(int.parse(outcome), '{}');
    }
  }

  static ResponseBody _json(int status, String body) => ResponseBody.fromString(
        body,
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

({Dio dio, _ScriptedServer server, _FakeTime time}) _setUp(List<String> script) {
  final time = _FakeTime();
  final server = _ScriptedServer(script, time);
  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))..httpClientAdapter = server;
  dio.interceptors.add(RetryInterceptor(dio: dio, clock: time.clock, sleep: time.sleep));
  return (dio: dio, server: server, time: time);
}

void main() {
  // Backoff tests use the categories path, which has no 5 s spacing.
  const path = '/api_category.php';

  group('backoff', () {
    test('timeout twice then success → 3 calls, waiting 1 s then 2 s', () async {
      final (:dio, :server, :time) = _setUp(['timeout', 'timeout', 'ok']);

      final response = await dio.get<Map<String, dynamic>>(path);

      expect(response.statusCode, 200);
      expect(server.calls, 3);
      expect(time.waits, [const Duration(seconds: 1), const Duration(seconds: 2)]);
    });

    test('4 timeouts → gives up after 3 retries with the timeout error', () async {
      final (:dio, :server, :time) = _setUp(['timeout']);

      await expectLater(
        dio.get<Object>(path),
        throwsA(isA<DioException>().having((e) => e.type, 'type', DioExceptionType.receiveTimeout)),
      );
      expect(server.calls, 4); // 1 try + 3 retries
      expect(time.waits, RetryInterceptor.backoff); // 1 s, 2 s, 4 s
    });

    test('HTTP 500 and 429 are retried', () async {
      final (:dio, :server, time: _) = _setUp(['500', '429', 'ok']);

      await dio.get<Object>(path);

      expect(server.calls, 3);
    });

    test("the API's response_code 5 (rate limit) is retried", () async {
      final (:dio, :server, time: _) = _setUp(['code5', 'ok']);

      final response = await dio.get<Map<String, dynamic>>(path);

      expect(response.data!['response_code'], 0);
      expect(server.calls, 2);
    });

    test('other 4xx errors are not retried', () async {
      final (:dio, :server, :time) = _setUp(['404']);

      await expectLater(dio.get<Object>(path), throwsA(isA<DioException>()));
      expect(server.calls, 1);
      expect(time.waits, isEmpty);
    });

    test('no internet is not retried (we fall back to the cache at once)', () async {
      final (:dio, :server, time: _) = _setUp(['offline']);

      await expectLater(dio.get<Object>(path), throwsA(isA<DioException>()));
      expect(server.calls, 1);
    });
  });

  group('5 s spacing of question requests', () {
    test('two requests in a row are at least 5 s apart', () async {
      final (:dio, :server, :time) = _setUp(['ok']);

      await dio.get<Object>('/api.php');
      time.now = time.now.add(const Duration(seconds: 1)); // the player taps again 1 s later
      await dio.get<Object>('/api.php');

      expect(time.waits, [const Duration(seconds: 4)]); // waited the remaining 4 s
      expect(server.callTimes[1].difference(server.callTimes[0]), const Duration(seconds: 5));
    });

    test('no wait when 5 s have already passed', () async {
      final (:dio, server: _, :time) = _setUp(['ok']);

      await dio.get<Object>('/api.php');
      time.now = time.now.add(const Duration(seconds: 6));
      await dio.get<Object>('/api.php');

      expect(time.waits, isEmpty);
    });

    test('two requests at the same time: the second one waits 5 s', () async {
      final (:dio, :server, :time) = _setUp(['ok']);

      await Future.wait([dio.get<Object>('/api.php'), dio.get<Object>('/api.php')]);

      // The first goes at once; the second booked the next slot, 5 s later.
      // (Not checked with the call times: the fake clock jumps as soon as the
      // second request starts waiting, before the first one is recorded.)
      expect(time.waits, [RetryInterceptor.spacing]);
      expect(server.calls, 2);
    });

    test('other paths are not spaced', () async {
      final (:dio, server: _, :time) = _setUp(['ok']);

      await dio.get<Object>('/api.php');
      await dio.get<Object>('/api_category.php');

      expect(time.waits, isEmpty);
    });
  });

  test('DioClient adds it right after the token interceptor', () {
    final ours = DioClient(config: AppConfig.prod)
        .dio
        .interceptors
        .skip(Dio().interceptors.length) // Dio's own built-in one
        .toList();
    expect(ours[0], isA<TokenInterceptor>());
    expect(ours[1], isA<RetryInterceptor>());
  });
}
