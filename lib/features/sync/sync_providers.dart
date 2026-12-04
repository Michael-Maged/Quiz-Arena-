import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/database/app_database.dart';
import '../../core/database/db_lifecycle.dart';
import '../../core/fakes/fake_match_history_repository.dart';
import '../../core/fakes/fake_score_submitter.dart';

/// Part 4's providers. Swap a fake for the real version here, in one line.
/// Register Part 4's tables (pending_scores) on `deps.database` here too.
List<SingleChildWidget> syncProviders(AppDependencies deps) => [
      Provider<AppDatabase>.value(value: deps.database),
      // Closes the database while the app is in the background.
      Provider<DatabaseLifecycleGuard>(
        create: (_) => DatabaseLifecycleGuard(deps.database),
        dispose: (_, guard) => guard.dispose(),
        lazy: false,
      ),
      Provider<ScoreSubmitter>.value(value: FakeScoreSubmitter()),
      Provider<MatchHistoryRepository>.value(value: FakeMatchHistoryRepository()),
    ];
