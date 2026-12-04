import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/fakes/fake_challenge_repository.dart';
import '../../core/fakes/fake_notification_service.dart';

/// Part 5's providers. Swap a fake for the real version here, in one line.
/// Register Part 5's tables (question_packs, pack_questions, ...) on `deps.database` here too.
List<SingleChildWidget> packsProviders(AppDependencies deps) => [
      Provider<ChallengeRepository>.value(value: FakeChallengeRepository()),
      Provider<NotificationService>.value(value: FakeNotificationService()),
    ];
