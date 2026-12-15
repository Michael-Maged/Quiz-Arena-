import 'package:dio/dio.dart';

import '../api_exception.dart';

/// Turns every failure into **our** [ApiException], with a message a player
/// understands. Owner: Part 2.
///
/// | From                                     | To                            |
/// |------------------------------------------|-------------------------------|
/// | `connectionError` (no internet)          | [NoInternetException]         |
/// | `connectionTimeout` / `receiveTimeout`   | [ApiTimeoutException]         |
/// | HTTP 429, or `response_code` 5           | [RateLimitException]          |
/// | `response_code` 1 (and 4 after a reset)  | [NotEnoughQuestionsException] |
/// | `response_code` 2 or 3, HTTP 5xx, others | [ServerException]             |
///
/// Dio always throws a `DioException`, so the [ApiException] is put **inside** it
/// (in `error`). The code that calls Dio reads it with `e.apiException` (see
/// [DioExceptionToApi] at the bottom of this file).
///
/// It comes after the token and retry interceptors, so it only sees what they
/// couldn't repair.
class ErrorMappingInterceptor extends Interceptor {
  /// A failed request (no answer, or HTTP 4xx/5xx).
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Already ours (for example a retry that failed): nothing to do.
    // Cancelled on purpose: not an error to explain.
    if (err.error is ApiException || err.type == DioExceptionType.cancel) {
      return handler.next(err);
    }
    final mapped = map(err);
    handler.next(err.copyWith(error: mapped, message: mapped.userMessage));
  }

  /// An answer with HTTP 200 whose JSON says something went wrong (`response_code`).
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final mapped = fromResponseCode(response.data, cause: response);
    if (mapped == null) return handler.next(response); // all good

    // Turn the "successful" answer into an error the caller can catch.
    handler.reject(
      DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
        error: mapped,
        message: mapped.userMessage,
      ),
      true, // still let the logging interceptor see it
    );
  }

  /// Which [ApiException] a Dio failure becomes.
  static ApiException map(DioException err) => switch (err.type) {
        DioExceptionType.connectionError => NoInternetException(cause: err),
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          ApiTimeoutException(cause: err),
        DioExceptionType.badResponse when err.response?.statusCode == 429 =>
          RateLimitException(cause: err),
        _ => ServerException(cause: err), // 5xx, other 4xx, bad certificate, unknown
      };

  /// Which [ApiException] the API's own `response_code` means, or `null` for
  /// 0 (success) and for answers without a `response_code` (like categories).
  static ApiException? fromResponseCode(Object? data, {Object? cause}) {
    if (data is! Map) return null;
    final code = data['response_code'];
    return switch (code) {
      null || 0 => null,
      1 => NotEnoughQuestionsException(cause: cause),
      // 4 here means: still "token empty" after the token interceptor reset it,
      // so there really are no more questions for this choice.
      4 => NotEnoughQuestionsException(cause: cause),
      5 => RateLimitException(cause: cause),
      _ => ServerException(cause: cause), // 2 (invalid parameter), 3, unknown codes
    };
  }
}

/// Lets the code that calls Dio get our exception back:
///
/// ```dart
/// try {
///   await dio.get('/api.php', ...);
/// } on DioException catch (e) {
///   throw e.apiException; // for example NoInternetException
/// }
/// ```
extension DioExceptionToApi on DioException {
  /// The [ApiException] put in this error by [ErrorMappingInterceptor]. If the
  /// interceptor wasn't used (for example in a test), it is worked out here.
  ApiException get apiException {
    final inner = error;
    return inner is ApiException ? inner : ErrorMappingInterceptor.map(this);
  }
}
