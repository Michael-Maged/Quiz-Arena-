import '../../../core/contracts/contracts.dart';
import 'lifelines.dart';

/// One player's running score in a match. In pass-and-play each player has their own
/// score, streak and lifelines. Owner: Part 3.
class PlayerProgress {
  PlayerProgress(this.name);

  final String name;

  int score = 0;

  /// Correct answers in a row. Back to 0 after a wrong answer or a timeout;
  /// kept after a skip.
  int streak = 0;

  final lifelines = LifelineUse();

  final List<AnswerRecord> _answers = [];

  List<AnswerRecord> get answers => List.unmodifiable(_answers);

  int get correctCount => _answers.where((a) => a.isCorrect).length;

  void record(AnswerRecord answer) {
    _answers.add(answer);
    score += answer.points;
  }
}
