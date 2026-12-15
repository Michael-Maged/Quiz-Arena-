import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import 'interceptors/error_mapping_interceptor.dart';
import 'interceptors/logging_interceptor.dart';
import 'interceptors/retry_interceptor.dart';
import 'interceptors/token_interceptor.dart';

/// The one Dio instance the app uses to talk to the Open Trivia Database.
/// Owner: Part 2.
///
/// It is built from [AppConfig], so the base URL, the timeouts and the headers are
/// set here once and never written anywhere else.
///
/// "One" client: the app creates a single [DioClient] in Part 2's provider file and
/// every API call goes through it. (It isn't a global singleton, so tests can make
/// their own with a fake config or a fake server.)
class DioClient {
  /// [config] defaults to [AppConfig.current], the environment chosen with
  /// `--dart-define=ENV=...`. Tests pass [AppConfig.dev] or [AppConfig.prod].
  ///
  /// [preferences] lets the session token survive app restarts (`null` in tests:
  /// the token is then kept in memory only).
  DioClient({AppConfig? config, SharedPreferences? preferences})
      : this._(config ?? AppConfig.current, preferences);

  DioClient._(this.config, SharedPreferences? preferences)
      : dio = _buildDio(config, preferences);

  /// The settings this client was built with.
  final AppConfig config;

  /// The configured Dio. The API data source (step 9) calls `dio.get(...)` on it.
  final Dio dio;

  static Dio _buildDio(AppConfig config, SharedPreferences? preferences) {
    final dio = Dio(
      BaseOptions(
        // Every path is added to this: get('/api.php') → https://opentdb.com/api.php
        baseUrl: config.baseUrl,
        connectTimeout: config.connectTimeout,
        receiveTimeout: config.receiveTimeout,
        headers: config.defaultHeaders,
        // Dio turns the JSON text into a Map for us.
        responseType: ResponseType.json,
      ),
    );

    // The interceptors, in this order (Dio runs them top to bottom for a request):
    //   1. TokenInterceptor        – adds the session token to /api.php requests
    //   2. RetryInterceptor        – 5 s spacing, and backoff on timeouts / 5xx
    //   3. ErrorMappingInterceptor – DioException → our ApiException
    //   4. LoggingInterceptor      – only in dev
    dio.interceptors.add(TokenInterceptor(dio: dio, preferences: preferences));
    dio.interceptors.add(RetryInterceptor(dio: dio));
    dio.interceptors.add(ErrorMappingInterceptor());
    if (config.enableLogging) {
      dio.interceptors.add(LoggingInterceptor());
    }

    return dio;
  }
}
