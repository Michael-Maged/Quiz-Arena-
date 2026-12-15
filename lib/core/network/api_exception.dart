/// The errors our network code can throw, each with a message a player understands.
///
/// Dio reports failures as `DioException` (with a technical type such as
/// `connectionError`). The error-mapping interceptor (step 7) turns each one into
/// one of the classes below, so screens and view-models never deal with Dio:
/// they just show [ApiException.userMessage]. Owner: Part 2.
library;

/// The parent of all our network errors.
///
/// `sealed` means every kind of [ApiException] is listed in this file. A `switch`
/// over an [ApiException] then knows all the cases, and the analyzer warns if one
/// is forgotten.
sealed class ApiException implements Exception {
  const ApiException(this.userMessage, {this.cause});

  /// Short text to show on screen (in a SnackBar or under the categories).
  final String userMessage;

  /// The original error (usually a `DioException`), kept for logs and debugging.
  /// Never shown to the player.
  final Object? cause;

  /// What appears in logs and test failures, for example
  /// `NoInternetException: No internet. Playing with saved questions.`
  @override
  String toString() => '$runtimeType: $userMessage';
}

/// The phone has no connection (Dio: `connectionError`).
class NoInternetException extends ApiException {
  const NoInternetException({super.cause})
      : super('No internet. Playing with saved questions.');
}

/// The server took too long to connect or to answer
/// (Dio: `connectionTimeout` or `receiveTimeout`).
///
/// Not called `TimeoutException`: Dart already has a class with that name in
/// `dart:async`, and a file importing both would not know which one is meant.
class ApiTimeoutException extends ApiException {
  const ApiTimeoutException({super.cause})
      : super('The server is slow. Try again.');
}

/// Too many requests: HTTP 429, or the API's `response_code` 5
/// (more than 1 request every 5 seconds).
class RateLimitException extends ApiException {
  const RateLimitException({super.cause})
      : super('Too many requests. Wait a few seconds.');
}

/// The API's `response_code` 1: there aren't enough questions for this
/// category / difficulty / amount.
class NotEnoughQuestionsException extends ApiException {
  const NotEnoughQuestionsException({super.cause})
      : super(
          'Not enough questions here. Try fewer questions or another difficulty.',
        );
}

/// Anything else that went wrong on the server's side or in our request:
/// HTTP 5xx, or the API's `response_code` 2 (invalid parameter).
class ServerException extends ApiException {
  const ServerException({super.cause})
      : super('Something went wrong. Try again later.');
}
