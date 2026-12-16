import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/database/app_database.dart';
import '../../core/database/db_lifecycle.dart';
import '../challenges/sync/challenge_result_sync_service.dart';
import '../history/repositories/match_history_repository_impl.dart';
import '../history/view_models/history_view_model.dart';
import '../leaderboard/data_sources/firestore_leaderboard.dart';
import '../leaderboard/repositories/leaderboard_repository.dart';
import '../leaderboard/view_models/leaderboard_view_model.dart';
import 'pending_scores_store.dart';
import 'pending_scores_tables.dart';
import 'score_submitter_impl.dart';
import 'score_uploader.dart';
import 'sync_service.dart';
import 'sync_triggers.dart';

/// Part 4's providers. Swap a fake for the real version here, in one line.
List<SingleChildWidget> syncProviders(AppDependencies deps) {
  deps.database.registerTables(pendingScoresTables);

  return [
    Provider<AppDatabase>.value(value: deps.database),
    // Closes the database while the app is in the background.
    Provider<DatabaseLifecycleGuard>(
      create: (_) => DatabaseLifecycleGuard(deps.database),
      dispose: (_, guard) => guard.dispose(),
      lazy: false,
    ),
    // Without Firebase the queue still works; scores just wait until it is configured.
    ChangeNotifierProvider<SyncService>(
      create: (_) => SyncService(
        store: PendingScoresStore(deps.database),
        uploader: deps.firebaseReady ? FirestoreScoreUploader(FirebaseFirestore.instance) : null,
      ),
    ),
    Provider<SyncTriggers>(
      create: (context) {
        final scoreSync = context.read<SyncService>();
        final challengeSync = context.read<ChallengeResultSyncService>();
        return SyncTriggers(
          sync: () {
            unawaited(scoreSync.syncNow());
            unawaited(challengeSync.syncNow());
          },
          connectivityChanges:
              deps.firebaseReady ? Connectivity().onConnectivityChanged : null,
        );
      },
      dispose: (_, triggers) => triggers.dispose(),
      lazy: false,
    ),
    Provider<ScoreSubmitter>(
      create: (context) => ScoreSubmitterImpl(
        sync: context.read<SyncService>(),
        auth: context.read<AuthRepository>(),
      ),
    ),
    // Reads Part 3's match tables; empty until they exist.
    Provider<MatchHistoryRepository>.value(value: MatchHistoryRepositoryImpl(deps.database)),
    ChangeNotifierProvider<HistoryViewModel>(
      create: (context) => HistoryViewModel(
        repository: context.read<MatchHistoryRepository>(),
        auth: context.read<AuthRepository>(),
      ),
    ),
    Provider<LeaderboardRepository>.value(
      value: deps.firebaseReady
          ? FirestoreLeaderboardRepository(FirebaseFirestore.instance)
          : const EmptyLeaderboardRepository(),
    ),
    // Above the Arena screen, so the Global / This week choice survives rotation.
    ChangeNotifierProvider<LeaderboardViewModel>(
      create: (context) => LeaderboardViewModel(
        repository: context.read<LeaderboardRepository>(),
        auth: context.read<AuthRepository>(),
        sync: context.read<SyncService>(),
      ),
    ),
  ];
}
