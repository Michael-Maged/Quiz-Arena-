import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:quiz_arena/core/config/app_config.dart';
import 'package:quiz_arena/core/network/dio_client.dart';
import 'package:quiz_arena/core/network/interceptors/logging_interceptor.dart';
import 'package:quiz_arena/core/network/interceptors/token_interceptor.dart';

void main() {
  group('options come from AppConfig', () {
    test('dev: base URL, timeouts and headers', () {
      final options = DioClient(config: AppConfig.dev).dio.options;

      expect(options.baseUrl, AppConfig.dev.baseUrl);
      expect(options.connectTimeout, AppConfig.dev.connectTimeout);
      expect(options.receiveTimeout, AppConfig.dev.receiveTimeout);
      expect(options.headers['Accept'], 'application/json');
      expect(options.responseType, ResponseType.json);
    });

    test('prod: its own timeouts', () {
      final client = DioClient(config: AppConfig.prod);

      expect(client.config, same(AppConfig.prod));
      expect(client.dio.options.connectTimeout, AppConfig.prod.connectTimeout);
      expect(client.dio.options.receiveTimeout, AppConfig.prod.receiveTimeout);
    });

    test('without a config it uses AppConfig.current', () {
      expect(DioClient().config, same(AppConfig.current));
    });
  });

  test('a request goes to the base URL and comes back as a Map', () async {
    final client = DioClient(config: AppConfig.dev);
    // A fake server inside the test: no internet is used.
    final server = DioAdapter(dio: client.dio);
    server.onGet(
      '/api_category.php',
      (request) => request.reply(200, {
        'trivia_categories': [
          {'id': 9, 'name': 'General Knowledge'},
        ],
      }),
    );

    final response = await client.dio.get<Map<String, dynamic>>('/api_category.php');

    expect(response.realUri.toString(), 'https://opentdb.com/api_category.php');
    expect(response.data!['trivia_categories'], hasLength(1));
  });

  test('the token interceptor is the first one we add, in dev and prod', () {
    for (final config in [AppConfig.dev, AppConfig.prod]) {
      final ours = DioClient(config: config)
          .dio
          .interceptors
          .skip(Dio().interceptors.length); // skip Dio's own built-in one
      expect(ours.first, isA<TokenInterceptor>(), reason: config.name);
    }
  });

  group('logging interceptor', () {
    test('is added in dev', () {
      final interceptors = DioClient(config: AppConfig.dev).dio.interceptors;
      expect(interceptors.whereType<LoggingInterceptor>(), hasLength(1));
    });

    test('is not added in prod (ENV=prod)', () {
      final interceptors = DioClient(config: AppConfig.prod).dio.interceptors;
      expect(interceptors.whereType<LoggingInterceptor>(), isEmpty);
    });
  });
}
