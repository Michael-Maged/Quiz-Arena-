import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/config/app_config.dart';

void main() {
  group('AppConfig.forEnvironment', () {
    test('"prod" gives the production settings', () {
      final config = AppConfig.forEnvironment('prod');
      expect(config.name, 'prod');
      expect(config.enableLogging, isFalse);
    });

    test('"dev" gives the development settings, with logging on', () {
      final config = AppConfig.forEnvironment('dev');
      expect(config.name, 'dev');
      expect(config.enableLogging, isTrue);
    });

    test('an unknown value falls back to dev', () {
      expect(AppConfig.forEnvironment('production'), same(AppConfig.dev));
      expect(AppConfig.forEnvironment(''), same(AppConfig.dev));
    });
  });

  group('the settings', () {
    test('both environments call the Open Trivia Database and ask for JSON', () {
      for (final config in [AppConfig.dev, AppConfig.prod]) {
        expect(config.baseUrl, 'https://opentdb.com');
        expect(config.defaultHeaders['Accept'], 'application/json');
        expect(config.connectTimeout, greaterThan(Duration.zero));
        expect(config.receiveTimeout, greaterThan(Duration.zero));
      }
    });

    test('prod is at least as patient as dev', () {
      expect(AppConfig.prod.connectTimeout, greaterThanOrEqualTo(AppConfig.dev.connectTimeout));
      expect(AppConfig.prod.receiveTimeout, greaterThanOrEqualTo(AppConfig.dev.receiveTimeout));
    });
  });

  test('current is dev when no --dart-define=ENV is given (as in plain `flutter test`)', () {
    expect(AppConfig.current, same(AppConfig.dev));
  });
}
