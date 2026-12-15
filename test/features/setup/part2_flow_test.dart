/// Part 2 from end to end, like on demo day, with no real internet:
/// the real DioClient (all interceptors), OpenTdbApi, QuestionCache (SQLite in
/// memory), TriviaRepositoryImpl and SetupViewModel, talking to a fake server.
///
/// Online → categories and questions from the API → airplane mode → Setup shows
/// the saved categories with "(N offline)" → games still start, with no repeats.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/config/app_config.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/network/api_exception.dart';
import 'package:quiz_arena/core/network/dio_client.dart';
import 'package:quiz_arena/core/network/interceptors/token_interceptor.dart';
import 'package:quiz_arena/features/setup/data_sources/opentdb_api.dart';
import 'package:quiz_arena/features/setup/data_sources/question_cache.dart';
import 'package:quiz_arena/features/setup/data_sources/trivia_tables.dart';
import 'package:quiz_arena/features/setup/repositories/trivia_repository_impl.dart';
import 'package:quiz_arena/features/setup/view_models/setup_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../core/network/fake_api_server.dart';
import 'api_fixtures.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('online → airplane mode → Setup and games still work from the cache', () async {
    // --- The app, built like setup_providers.dart does (prod: no logs). ---
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final database = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(triviaTables);
    addTearDown(database.close);

    var online = true;
    final tokens = FakeTokenEndpoint();
    final server = FakeApiServer((uri) {
      if (!online) return null;
      return switch (uri.path) {
        '/api_token.php' => tokens(uri),
        '/api_category.php' => (200, {
            'trivia_categories': [
              {'id': 17, 'name': 'Science & Nature'},
              {'id': 23, 'name': 'History'},
            ],
          }),
        _ => (200, {
            'response_code': 0,
            'results': [
              for (var i = 1; i <= 10; i++)
                apiQuestion(category: 'Science & Nature', question: 'Q$i?'),
            ],
          }),
      };
    });
    final client = DioClient(config: AppConfig.prod, preferences: preferences);
    client.dio.httpClientAdapter = server;
    final trivia = TriviaRepositoryImpl(
      api: OpenTdbApi(dio: client.dio),
      cache: QuestionCache(database: database),
    );
    final setup = SetupViewModel(trivia: trivia, auth: FakeAuthRepository());
    addTearDown(setup.dispose);

    // --- 1. Online: Setup lists every category. ---
    await setup.loadCategories();
    expect(setup.offline, isFalse);
    expect(setup.categories, hasLength(2));

    // --- 2. A game online: 10 questions from the API, with the session token. ---
    final online10 = await trivia.getQuestions(categoryId: 17, count: 10);
    expect(online10, hasLength(10));
    expect(online10.first.text, 'Q1?', reason: 'base64 decoded');
    expect(server.requestsTo('/api.php').single.queryParameters['token'], 'T1');
    expect(preferences.getString(TokenInterceptor.prefsKey), 'T1', reason: 'token saved');

    // --- 3. Airplane mode: only saved categories, with their counts. ---
    online = false;
    await setup.loadCategories(force: true); // what Setup does when it opens
    expect(setup.offline, isTrue);
    expect(setup.categories.map((c) => c.id), [17]);
    expect(setup.categoryLabel(setup.categories.single), 'Science & Nature (10 offline)');

    // --- 4. Games still start offline, with no repeats until all 10 are used. ---
    final game1 = await trivia.getQuestions(categoryId: 17, count: 5);
    final game2 = await trivia.getQuestions(categoryId: 17, count: 5);
    expect({...game1.map((q) => q.id), ...game2.map((q) => q.id)}, hasLength(10));

    // --- 5. Nothing saved for History: the player gets a clear message. ---
    await expectLater(
      trivia.getQuestions(categoryId: 23, count: 5),
      throwsA(isA<NoInternetException>().having(
        (e) => e.userMessage,
        'userMessage',
        'No internet. Playing with saved questions.',
      )),
    );

    // --- 6. Back online: the full list again. ---
    online = true;
    await setup.loadCategories(force: true);
    expect(setup.offline, isFalse);
    expect(setup.categories, hasLength(2));
  });
}
