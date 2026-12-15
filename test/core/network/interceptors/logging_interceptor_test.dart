import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:quiz_arena/core/network/interceptors/logging_interceptor.dart';

/// A Dio with only the logging interceptor and a fake server.
/// The clock moves forward 183 ms every time it is read, so the times are exact.
({Dio dio, DioAdapter server, List<String> lines}) _setUp() {
  final lines = <String>[];
  var now = DateTime(2026, 12, 15, 10);
  DateTime clock() {
    final time = now;
    now = now.add(const Duration(milliseconds: 183));
    return time;
  }

  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'));
  final server = DioAdapter(dio: dio);
  dio.interceptors.add(LoggingInterceptor(log: lines.add, clock: clock));
  return (dio: dio, server: server, lines: lines);
}

void main() {
  test('logs the request, then the status and the time taken', () async {
    final (:dio, :server, :lines) = _setUp();
    server.onGet('/api_category.php', (request) => request.reply(200, {'trivia_categories': []}));

    await dio.get<Object>('/api_category.php');

    expect(lines, [
      '→ GET https://opentdb.com/api_category.php',
      '← 200 GET https://opentdb.com/api_category.php (183 ms)',
    ]);
  });

  test("shows the API's own response_code when there is one", () async {
    final (:dio, :server, :lines) = _setUp();
    server.onGet(
      '/api.php',
      (request) => request.reply(200, {'response_code': 1, 'results': []}),
      queryParameters: {'amount': 10},
    );

    await dio.get<Object>('/api.php', queryParameters: {'amount': 10});

    expect(lines.last, '← 200 GET https://opentdb.com/api.php?amount=10 (183 ms) response_code=1');
  });

  test('logs a failure with its HTTP status, and still lets the error through', () async {
    final (:dio, :server, :lines) = _setUp();
    server.onGet('/api.php', (request) => request.reply(500, {'error': 'down'}));

    await expectLater(dio.get<Object>('/api.php'), throwsA(isA<DioException>()));

    expect(lines.last, '✗ 500 GET https://opentdb.com/api.php (183 ms)');
  });

  test('logs a failure without an answer by its type (no internet)', () async {
    final (:dio, server: _, :lines) = _setUp();
    dio.httpClientAdapter = _NoInternetAdapter();

    await expectLater(dio.get<Object>('/api.php'), throwsA(isA<DioException>()));

    expect(lines.last, '✗ connectionError GET https://opentdb.com/api.php (183 ms)');
  });
}

/// Fails every request the way Dio does when the phone is offline.
class _NoInternetAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, _, _) async =>
      throw DioException.connectionError(requestOptions: options, reason: 'no network');

  @override
  void close({bool force = false}) {}
}
