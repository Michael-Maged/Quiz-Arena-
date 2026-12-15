/// Settings that change between development and the real (production) app.
///
/// The environment is picked when the app is **built**, not while it runs:
///
/// ```
/// flutter run --dart-define=ENV=dev    // development (the default)
/// flutter run --dart-define=ENV=prod   // production
/// ```
///
/// The rest of the app never writes a URL or a timeout itself: it reads them from
/// [AppConfig.current]. Owner: Part 2.
library;

/// The value of `--dart-define=ENV=...`, or `'dev'` when it isn't given.
///
/// `String.fromEnvironment` is read by the compiler, so it must be `const`.
const _env = String.fromEnvironment('ENV', defaultValue: 'dev');

/// One set of settings for talking to the Open Trivia Database.
class AppConfig {
  const AppConfig({
    required this.name,
    required this.baseUrl,
    required this.connectTimeout,
    required this.receiveTimeout,
    required this.defaultHeaders,
    required this.enableLogging,
  });

  /// `'dev'` or `'prod'`, handy in logs and tests.
  final String name;

  /// The start of every API address, for example `https://opentdb.com`.
  final String baseUrl;

  /// How long to wait for the server to accept the connection.
  final Duration connectTimeout;

  /// How long to wait for the server's answer once connected.
  final Duration receiveTimeout;

  /// Headers sent with every request.
  final Map<String, String> defaultHeaders;

  /// Whether the logging interceptor is added (dev only: logs are for us, not players).
  final bool enableLogging;

  /// Development: short timeouts so problems show up quickly, and logging on.
  static const dev = AppConfig(
    name: 'dev',
    baseUrl: 'https://opentdb.com',
    connectTimeout: Duration(seconds: 10),
    receiveTimeout: Duration(seconds: 10),
    defaultHeaders: {'Accept': 'application/json'},
    enableLogging: true,
  );

  /// Production: a bit more patience on slow phone networks, and no logging.
  static const prod = AppConfig(
    name: 'prod',
    baseUrl: 'https://opentdb.com',
    connectTimeout: Duration(seconds: 15),
    receiveTimeout: Duration(seconds: 20),
    defaultHeaders: {'Accept': 'application/json'},
    enableLogging: false,
  );

  /// The settings for the environment this app was built with.
  static AppConfig get current => forEnvironment(_env);

  /// `'prod'` gives [prod]; anything else (including a typo) gives [dev].
  ///
  /// Separate from [current] so tests can check both environments: a test can't
  /// change `--dart-define` while it runs.
  static AppConfig forEnvironment(String env) => env == 'prod' ? prod : dev;
}
