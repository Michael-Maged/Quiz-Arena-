import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import 'data_sources/match_tables.dart';
import 'repositories/match_repository.dart';
import 'view_models/game_view_model.dart';
import 'views/question_screen.dart';

/// Part 3's providers: the [MatchRepository] that saves and loads finished matches.
///
/// Also registers Part 3's tables (`matches`, `match_answers`) on `deps.database`. In
/// `buildProviders` this runs after Part 1's `players` and Part 2's tables, and before
/// Part 5's and Part 4's tables, because the database is opened only after every part
/// has registered its tables.
List<SingleChildWidget> gameProviders(AppDependencies deps) {
  deps.database.registerTables(matchTables);
  return [
    Provider<MatchRepository>.value(value: MatchRepository(deps.database)),
  ];
}

/// The match played when `/game` is opened without a [GameConfig].
const defaultGameConfig = GameConfig(mode: GameMode.solo, questionCount: 10);

/// The `/game` page: one [GameViewModel] per match, created **above** the Question
/// screen's layout switch. Rotating the device rebuilds the screen but not this
/// provider, so the question, the score and the timer's deadline stay.
class GamePage extends StatelessWidget {
  const GamePage({super.key, this.config});

  /// The `extra` of the `/game` route; [defaultGameConfig] when missing.
  final GameConfig? config;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<GameViewModel>(
      create: (context) {
        final player = context.read<AuthRepository>().currentPlayer;
        return GameViewModel(
          config: config ?? defaultGameConfig,
          trivia: context.read<TriviaRepository>(),
          matches: context.read<MatchRepository>(),
          scores: context.read<ScoreSubmitter>(),
          challenges: context.read<ChallengeRepository>(),
          notifications: context.read<NotificationService>(),
          playerUid: player?.uid,
          playerName: player?.nickname,
        )..load();
      },
      child: const QuestionScreen(),
    );
  }
}
