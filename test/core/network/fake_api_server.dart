import 'dart:convert';

import 'package:dio/dio.dart';

/// The answer of the fake server: an HTTP status and a JSON body.
typedef FakeReply = (int status, Map<String, Object?> body);

/// A fake Open Trivia DB for tests: no internet is used.
///
/// Put it in place of Dio's network part (`dio.httpClientAdapter = server`).
/// [reply] decides the answer for each request; returning `null` acts as if the
/// phone were offline. Every request is recorded in [requests].
class FakeApiServer implements HttpClientAdapter {
  FakeApiServer(this.reply);

  final FakeReply? Function(Uri uri) reply;

  /// Every request received, in order (with the final query, token included).
  final requests = <Uri>[];

  /// Only the requests to [path], for example `/api.php`.
  List<Uri> requestsTo(String path) => [
        for (final uri in requests)
          if (uri.path == path) uri,
      ];

  @override
  Future<ResponseBody> fetch(RequestOptions options, _, _) async {
    final uri = options.uri;
    requests.add(uri);
    final answer = reply(uri);
    if (answer == null) {
      throw DioException.connectionError(requestOptions: options, reason: 'offline');
    }
    final (status, body) = answer;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Answers `/api_token.php` like the real API: `command=request` gives a new token
/// each time (`T1`, `T2`, ...), `command=reset` gives back the same token.
/// Returns `null` for any other path.
class FakeTokenEndpoint {
  var _issued = 0;

  /// How many new tokens were handed out.
  int get issued => _issued;

  FakeReply? call(Uri uri) {
    if (uri.path != '/api_token.php') return null;
    final command = uri.queryParameters['command'];
    if (command == 'request') {
      _issued++;
      return (200, {'response_code': 0, 'token': 'T$_issued'});
    }
    if (command == 'reset') {
      return (200, {'response_code': 0, 'token': uri.queryParameters['token']});
    }
    return (200, {'response_code': 2});
  }
}
