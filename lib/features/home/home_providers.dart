import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import 'repositories/daily_challenge_repository.dart';
import 'view_models/home_view_model.dart';

/// Part 1's Home providers. They come **last** in `buildProviders`, because Home
/// reads the match history (Part 4), the notifications (Part 5) and the trivia
/// repository (Part 2), which must be provided above it.
List<SingleChildWidget> homeProviders(AppDependencies deps) => [
      Provider<DailyChallengeRepository>(
        create: (context) => DailyChallengeRepository(
          trivia: context.read<TriviaRepository>(),
          firestore: deps.firebaseReady ? FirebaseFirestore.instance : null,
          preferences: deps.preferences,
        ),
      ),
      ChangeNotifierProvider<HomeViewModel>(
        create: (context) => HomeViewModel(
          auth: context.read<AuthRepository>(),
          history: context.read<MatchHistoryRepository>(),
          daily: context.read<DailyChallengeRepository>(),
          notifications: context.read<NotificationService>(),
        ),
      ),
    ];
