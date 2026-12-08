import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import 'view_models/game_view_model.dart';
import 'views/question_screen.dart';

/// Part 3's providers. Register Part 3's tables (matches, match_answers) on
/// `deps.database` here.
List<SingleChildWidget> gameProviders(AppDependencies deps) => [];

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
          playerUid: player?.uid,
          playerName: player?.nickname,
        )..load();
      },
      child: const QuestionScreen(),
    );
  }
}
