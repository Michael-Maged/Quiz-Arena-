import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/network/dio_client.dart';
import 'data_sources/opentdb_api.dart';
import 'data_sources/question_cache.dart';
import 'data_sources/trivia_tables.dart';
import 'repositories/trivia_repository_impl.dart';
import 'view_models/setup_view_model.dart';

/// Part 2's providers. Swap a fake for the real version here, in one line.
List<SingleChildWidget> setupProviders(AppDependencies deps) {
  // Before the database is first opened. After Part 1's players table, before
  // the tables that point to categories.
  deps.database.registerTables(triviaTables);

  // The one DioClient of the app (AppConfig.current: dev or prod). The
  // preferences keep the session token between app starts.
  final client = DioClient(preferences: deps.preferences);
  final trivia = TriviaRepositoryImpl(
    api: OpenTdbApi(dio: client.dio),
    cache: QuestionCache(database: deps.database),
  );

  return [
    Provider<TriviaRepository>.value(value: trivia),
    // Above the router, so the Setup choices survive rotation and are still there
    // the next time Setup opens.
    ChangeNotifierProvider<SetupViewModel>(
      create: (context) => SetupViewModel(
        trivia: context.read<TriviaRepository>(),
        auth: context.read<AuthRepository>(),
      ),
    ),
  ];
}
