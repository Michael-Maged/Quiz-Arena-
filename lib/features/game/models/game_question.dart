import '../../../core/contracts/contracts.dart';

/// A question as it is shown in a match: the [question] and its four [options] in
/// the order they appear on screen (shuffled once when the match starts).
///
/// In pass-and-play every player sees the options in the same order.
class GameQuestion {
  const GameQuestion({required this.question, required this.options});

  final Question question;

  /// Always 4 options; one of them is `question.correctAnswer`.
  final List<String> options;

  /// Where the correct answer is in [options] (0–3).
  int get correctIndex => options.indexOf(question.correctAnswer);

  bool isCorrect(int index) => index == correctIndex;
}
