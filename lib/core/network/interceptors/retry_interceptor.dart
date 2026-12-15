import 'package:dio/dio.dart';

/// Keeps us under the API's rate limit, and tries again when a failure is likely
/// to be temporary. Owner: Part 2.
///
/// 1. **Spacing**: the Open Trivia DB allows 1 question request (`/api.php`) every
///    5 seconds per phone. Before each one, we wait until 5 s have passed since the
///    previous one, so the limit is never hit in normal use.
/// 2. **Backoff**: on a timeout, an HTTP 5xx, an HTTP 429 or the API's
///    `response_code` 5 (rate limit), wait 1 s, then 2 s, then 4 s and try again.
///    After 3 retries we give up and let the error-mapping interceptor explain it.
///
/// Never retried: other 4xx errors (the request itself is wrong, trying again
/// won't fix it) and "no internet" (we'd rather fall back to the cache at once).
class RetryInterceptor extends Interceptor {
  /// [clock] and [sleep] are only replaced in tests, so they don't really wait.
  RetryInterceptor({
    required this._dio,
    DateTime Function()? clock,
    Future<void> Function(Duration)? sleep,
  })  : _now = clock ?? DateTime.now,
        _sleep = sleep ?? Future<void>.delayed;

  /// The minimum time between two question requests.
  static const spacing = Duration(seconds: 5);

  /// How long to wait before retry 1, 2 and 3. Doubling each time ("exponential
  /// backoff") gives a struggling server more and more room.
  static const backoff = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  /// How many retries this request already had (kept in `options.extra`).
  static const attemptKey = 'retryAttempt';

  static const _questionsPath = '/api.php';

  final Dio _dio;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _sleep;

  /// The time slot booked for the latest question request.
  DateTime? _lastSlot;

  // ---------------------------------------------------------------- 1. spacing

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.uri.path == _questionsPath) {
      final now = _now();
      final last = _lastSlot;
      // The first free slot: now, or 5 s after the previous request.
      final slot = last == null || now.isAfter(last.add(spacing)) ? now : last.add(spacing);
      // Booked before waiting, so a second request arriving meanwhile takes the
      // slot after this one instead of the same one.
      _lastSlot = slot;
      final wait = slot.difference(now);
      if (wait > Duration.zero) await _sleep(wait);
    }
    handler.next(options);
  }

  // ---------------------------------------------------------------- 2. backoff

  /// Failures: timeouts, HTTP 5xx and 429.
  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (!_isTemporary(err) || !_canRetry(err.requestOptions)) {
      return handler.next(err); // give up: the error-mapping interceptor takes over
    }
    try {
      handler.resolve(await _retry(err.requestOptions));
    } on DioException catch (e) {
      // The retry went through all the interceptors already: pass its error on as it is.
      handler.reject(e);
    }
  }

  /// Answers with HTTP 200 but the API's own `response_code` 5 (rate limit).
  @override
  Future<void> onResponse(Response response, ResponseInterceptorHandler handler) async {
    final data = response.data;
    final rateLimited = data is Map && data['response_code'] == 5;
    if (!rateLimited || !_canRetry(response.requestOptions)) {
      return handler.next(response);
    }
    try {
      handler.resolve(await _retry(response.requestOptions));
    } on DioException catch (e) {
      handler.reject(e);
    }
  }

  bool _canRetry(RequestOptions options) => _attempt(options) < backoff.length;

  static int _attempt(RequestOptions options) => (options.extra[attemptKey] as int?) ?? 0;

  /// Waits 1 s / 2 s / 4 s, then sends the same request again. The new attempt
  /// goes through every interceptor (token, spacing, logging...) like a new request.
  Future<Response<dynamic>> _retry(RequestOptions options) async {
    final attempt = _attempt(options);
    await _sleep(backoff[attempt]);
    options.extra[attemptKey] = attempt + 1;
    return _dio.fetch<dynamic>(options);
  }

  /// Worth trying again: the server was slow or had a temporary problem.
  static bool _isTemporary(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return true;
      case DioExceptionType.badResponse:
        final status = err.response?.statusCode ?? 0;
        return status >= 500 || status == 429;
      default:
        return false; // no internet, cancelled, bad certificate, ...
    }
  }
}
