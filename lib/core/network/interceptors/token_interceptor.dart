import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Adds the Open Trivia DB **session token** to every question request, and
/// repairs it when the API says it is bad. Owner: Part 2.
///
/// Why a token? With a token, the API remembers which questions it already gave
/// us and never sends the same one twice (until we reset it).
///
/// - Before a question request (`/api.php`): if we have no token yet, ask for one
///   (`/api_token.php?command=request`), keep it, then add `token=...` to the query.
/// - After the answer, look at the API's `response_code`:
///   - **3** (token not found, for example expired after 6 hours): get a **new**
///     token and send the same request again;
///   - **4** (token empty: every question for this query was already given):
///     **reset** the token and send the same request again.
/// - Each request is retried **once** only, so a broken token can't loop forever.
class TokenInterceptor extends Interceptor {
  /// [dio] is the client this interceptor is added to; it is used to ask for and
  /// reset tokens. [preferences] keeps the token between app starts (`null` in
  /// tests that don't need it: the token then lives in memory only).
  ///
  /// (`this._dio` makes a named parameter called `dio`: `TokenInterceptor(dio: ...)`.)
  TokenInterceptor({required this._dio, this._preferences});

  /// Where the token is saved in `shared_preferences`.
  static const prefsKey = 'opentdb_token';

  /// Put on our own token requests, so this interceptor lets them pass untouched
  /// (otherwise asking for a token would first ask for a token...).
  static const skipKey = 'skipToken';

  /// Put on a request that was already sent again once.
  static const retriedKey = 'tokenRetried';

  static const _questionsPath = '/api.php';
  static const _tokenPath = '/api_token.php';

  final Dio _dio;
  final SharedPreferences? _preferences;

  /// The current token, or `null` until the first one is received.
  /// Starts as the one saved last time, read the first time it is needed (`late`).
  late String? _token = _preferences?.getString(prefsKey);

  /// While a token request is on its way, the requests that need it wait for this
  /// same one, instead of each asking for their own token.
  Future<String>? _pendingToken;

  /// The current token (for tests and debugging).
  String? get token => _token;

  bool _needsToken(RequestOptions options) =>
      options.uri.path == _questionsPath && options.extra[skipKey] != true;

  // ---------------------------------------------------------------- before sending

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_needsToken(options)) return handler.next(options);
    try {
      final token = _token ?? await _requestNewToken();
      options.queryParameters['token'] = token;
      handler.next(options);
    } on DioException catch (e) {
      // No token could be fetched (for example no internet): the question request
      // fails with the same error, and the error-mapping interceptor explains it.
      handler.reject(e);
    }
  }

  // ---------------------------------------------------------------- after the answer

  @override
  Future<void> onResponse(Response response, ResponseInterceptorHandler handler) async {
    final options = response.requestOptions;
    final code = _responseCode(response.data);
    final tokenProblem = code == 3 || code == 4;
    final alreadyRetried = options.extra[retriedKey] == true;
    if (!_needsToken(options) || !tokenProblem || alreadyRetried) {
      return handler.next(response); // nothing to repair
    }

    try {
      final token = code == 3 ? await _requestNewToken() : await _resetToken();
      options
        ..extra[retriedKey] = true
        ..queryParameters['token'] = token;
      // Send the same request again. It goes through all the interceptors again,
      // so it is logged, spaced and error-mapped like any other request.
      final retried = await _dio.fetch<dynamic>(options);
      handler.resolve(retried);
    } on DioException catch (e) {
      handler.reject(e);
    }
  }

  // ---------------------------------------------------------------- token requests

  /// Asks the API for a brand-new token: `GET /api_token.php?command=request`.
  /// Requests that arrive meanwhile share the same answer.
  Future<String> _requestNewToken() {
    return _pendingToken ??= () async {
      try {
        final token = await _tokenCall({'command': 'request'});
        await _save(token);
        return token;
      } finally {
        _pendingToken = null; // the next call may ask again
      }
    }();
  }

  /// Empties the token's memory of given questions:
  /// `GET /api_token.php?command=reset&token=abc`. The token itself stays the same.
  Future<String> _resetToken() async {
    final current = _token;
    if (current == null) return _requestNewToken();
    final token = await _tokenCall({'command': 'reset', 'token': current});
    await _save(token);
    return token;
  }

  /// One call to `/api_token.php`. Returns the `token` from the answer
  /// `{"response_code": 0, "token": "abc..."}`.
  Future<String> _tokenCall(Map<String, String> query) async {
    final response = await _dio.get<Map<String, dynamic>>(
      _tokenPath,
      queryParameters: query,
      options: Options(extra: {skipKey: true}),
    );
    final token = response.data?['token'];
    if (token is! String || token.isEmpty) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
        message: 'The API did not return a session token',
      );
    }
    return token;
  }

  Future<void> _save(String token) async {
    _token = token;
    await _preferences?.setString(prefsKey, token);
  }

  /// The API's own status from the JSON body, or `null` if there is none.
  static int? _responseCode(Object? data) {
    if (data is! Map) return null;
    final code = data['response_code'];
    return code is int ? code : null;
  }
}
