import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/fakes/fake_challenge_repository.dart';
import '../../core/fakes/fake_notification_service.dart';
import 'data_sources/pack_tables.dart';
import 'repositories/question_pack_repository.dart';
import 'repositories/question_pack_repository_impl.dart';
import 'view_models/question_packs_view_model.dart';

/// Part 5's providers. Swap a fake for the real version here, in one line.
List<SingleChildWidget> packsProviders(AppDependencies deps) {
  deps.database.registerTables(packTables);
  final packs = QuestionPackRepositoryImpl(deps.database);

  return [
    Provider<QuestionPackRepository>.value(value: packs),
    ChangeNotifierProvider<QuestionPacksViewModel>(
      create: (_) => QuestionPacksViewModel(packs)..load(),
    ),
    Provider<ChallengeRepository>.value(value: FakeChallengeRepository()),
    Provider<NotificationService>.value(value: FakeNotificationService()),
  ];
}
