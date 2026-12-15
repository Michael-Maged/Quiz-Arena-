import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Prints every request and its result to the console: method, URL, status and
/// how long it took. Owner: Part 2.
///
/// Added to the [Dio] only in dev (`AppConfig.enableLogging`), never in prod.
///
/// Example output:
/// ```
/// → GET https://opentdb.com/api_category.php
/// ← 200 GET https://opentdb.com/api_category.php (183 ms)
/// → GET https://opentdb.com/api.php?amount=10&type=multiple&encode=base64
/// ← 200 GET https://opentdb.com/api.php?amount=10&type=multiple&encode=base64 (241 ms) response_code=0
/// ✗ connectionError GET https://opentdb.com/api.php?amount=10 (12 ms)
/// ```
class LoggingInterceptor extends Interceptor {
  /// [log] and [clock] are only replaced in tests (to read the lines, and to
  /// control the time). The app uses `debugPrint` and the real time.
  LoggingInterceptor({void Function(String line)? log, DateTime Function()? clock})
      : _log = log ?? ((line) => debugPrint(line)),
        _now = clock ?? DateTime.now;

  final void Function(String line) _log;
  final DateTime Function() _now;

  /// Where the start time of a request is kept until its answer arrives.
  /// `extra` is a Map that Dio carries along with the request.
  static const _startKey = 'loggingStart';

  /// Runs before the request is sent.
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = _now();
    _log('→ ${options.method} ${options.uri}');
    handler.next(options); // let the request continue
  }

  /// Runs when an answer arrives (HTTP 2xx).
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final options = response.requestOptions;
    final apiCode = _apiResponseCode(response.data);
    _log(
      '← ${response.statusCode} ${options.method} ${options.uri} (${_elapsed(options)})'
      '${apiCode == null ? '' : ' response_code=$apiCode'}',
    );
    handler.next(response); // let the answer continue
  }

  /// Runs when the request fails (no internet, timeout, HTTP 4xx/5xx...).
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    // The HTTP status when the server answered, otherwise what went wrong.
    final what = err.response?.statusCode?.toString() ?? err.type.name;
    _log('✗ $what ${options.method} ${options.uri} (${_elapsed(options)})');
    handler.next(err); // let the error continue to the code that called
  }

  /// Time since [onRequest], for example `183 ms`.
  String _elapsed(RequestOptions options) {
    final start = options.extra[_startKey];
    if (start is! DateTime) return '? ms';
    return '${_now().difference(start).inMilliseconds} ms';
  }

  /// The Open Trivia DB puts its own status in the JSON (`response_code`), even
  /// when the HTTP status is 200. Worth seeing in the logs.
  static Object? _apiResponseCode(Object? data) =>
      data is Map ? data['response_code'] : null;
}
