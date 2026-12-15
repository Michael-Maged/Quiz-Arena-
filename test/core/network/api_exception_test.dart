import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/network/api_exception.dart';

/// What a screen would do: pick an icon name for each kind of error.
/// Because [ApiException] is sealed, this switch needs no `default` case.
String iconFor(ApiException error) => switch (error) {
      NoInternetException() => 'wifi_off',
      ApiTimeoutException() => 'hourglass',
      RateLimitException() => 'timer',
      NotEnoughQuestionsException() => 'help',
      ServerException() => 'error',
    };

void main() {
  test('each exception has the message from the plan', () {
    final messages = {
      const NoInternetException(): 'No internet. Playing with saved questions.',
      const ApiTimeoutException(): 'The server is slow. Try again.',
      const RateLimitException(): 'Too many requests. Wait a few seconds.',
      const NotEnoughQuestionsException():
          'Not enough questions here. Try fewer questions or another difficulty.',
      const ServerException(): 'Something went wrong. Try again later.',
    };

    messages.forEach((error, message) {
      expect(error.userMessage, message, reason: '${error.runtimeType}');
    });
  });

  test('they are real Exceptions, so they can be thrown and caught', () {
    expect(() => throw const ServerException(), throwsA(isA<Exception>()));
    expect(
      () => throw const RateLimitException(),
      throwsA(isA<ApiException>().having((e) => e.userMessage, 'userMessage', contains('Wait'))),
    );
  });

  test('the original error is kept as the cause', () {
    final original = StateError('socket closed');
    final error = NoInternetException(cause: original);

    expect(error.cause, same(original));
    expect(const NoInternetException().cause, isNull);
  });

  test('toString shows the type and the message (for logs)', () {
    expect(
      const ApiTimeoutException().toString(),
      'ApiTimeoutException: The server is slow. Try again.',
    );
  });

  test('a switch over ApiException covers every kind', () {
    expect(iconFor(const NoInternetException()), 'wifi_off');
    expect(iconFor(const NotEnoughQuestionsException()), 'help');
  });
}
