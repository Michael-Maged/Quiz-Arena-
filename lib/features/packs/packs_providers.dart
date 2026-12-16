import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/fakes/fake_challenge_repository.dart';
import '../../core/fakes/fake_notification_service.dart';
import '../../core/notifications/notification_service.dart';
import '../challenges/repositories/firestore_friend_challenge_repository.dart';
import '../challenges/repositories/friend_challenge_repository.dart';
import '../challenges/sync/challenge_result_sync_service.dart';
import '../challenges/sync/pending_challenge_results_store.dart';
import '../challenges/sync/pending_challenge_results_tables.dart';
import '../challenges/view_models/challenges_view_model.dart';
import 'data_sources/pack_tables.dart';
import 'repositories/firestore_shared_pack_repository.dart';
import 'repositories/question_pack_repository.dart';
import 'repositories/question_pack_repository_impl.dart';
import 'repositories/shared_pack_repository.dart';
import 'view_models/question_packs_view_model.dart';

/// Part 5's providers. Swap a fake for the real version here, in one line.
List<SingleChildWidget> packsProviders(AppDependencies deps) {
  deps.database.registerTables(packTables);
  deps.database.registerTables(pendingChallengeResultsTables);
  final packs = QuestionPackRepositoryImpl(deps.database);
  final sharedPacks = deps.firebaseReady
      ? FirestoreSharedPackRepository(
          firestore: FirebaseFirestore.instance,
          localPacks: packs,
        )
      : const SharedPackUnavailableRepository();
  final firestoreChallenges = deps.firebaseReady
      ? FirestoreFriendChallengeRepository(FirebaseFirestore.instance)
      : null;
  final FriendChallengeRepository friendChallenges =
      firestoreChallenges ?? const UnavailableFriendChallengeRepository();
  final challengeResultSync = ChallengeResultSyncService(
    store: PendingChallengeResultsStore(deps.database),
    uploader: firestoreChallenges,
  );
  final ChallengeRepository challengeResults = deps.firebaseReady
      ? challengeResultSync
      : FakeChallengeRepository();

  return [
    Provider<QuestionPackRepository>.value(value: packs),
    Provider<SharedPackRepository>.value(value: sharedPacks),
    Provider<FriendChallengeRepository>.value(value: friendChallenges),
    ChangeNotifierProvider<ChallengesViewModel>(
      create: (context) => ChallengesViewModel(
        challenges: friendChallenges,
        trivia: context.read<TriviaRepository>(),
        auth: context.read<AuthRepository>(),
      ),
    ),
    ChangeNotifierProvider<QuestionPacksViewModel>(
      create: (_) => QuestionPacksViewModel(packs, sharedPacks)..load(),
    ),
    Provider<ChallengeResultSyncService>.value(value: challengeResultSync),
    Provider<ChallengeRepository>.value(value: challengeResults),
    Provider<NotificationRuntime?>.value(value: deps.notificationRuntime),
    if (firestoreChallenges != null && deps.notificationRuntime != null)
      Provider<ChallengeNotificationListener>(
        lazy: false,
        create: (context) {
          final listener = ChallengeNotificationListener(
            firestore: FirebaseFirestore.instance,
            auth: context.read<AuthRepository>(),
            notifications: deps.notificationRuntime!.service,
            preferences: deps.preferences,
          );
          listener.start();
          return listener;
        },
        dispose: (_, listener) => listener.dispose(),
      ),
    Provider<NotificationService>.value(
      value: deps.notificationRuntime?.service ?? FakeNotificationService(),
    ),
  ];
}
