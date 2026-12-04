import 'enums.dart';

/// One multiple-choice question with exactly one correct answer and three wrong ones.
///
/// Used everywhere: questions from the API, cached questions, custom pack
/// questions and challenge question sets.
class Question {
  const Question({
    required this.id,
    required this.text,
    required this.correctAnswer,
    required this.incorrectAnswers,
    this.categoryId,
    this.difficulty = Difficulty.medium,
  });

  /// Stable ID (for example a hash of the question text) used to de-duplicate.
  final String id;
  final int? categoryId;
  final Difficulty difficulty;
  final String text;
  final String correctAnswer;

  /// Always exactly 3 items.
  final List<String> incorrectAnswers;

  /// All four options in a fixed order: the correct answer first.
  /// The game shuffles them before showing them.
  List<String> get allAnswers => [correctAnswer, ...incorrectAnswers];

  Map<String, Object?> toMap() => {
        'id': id,
        'categoryId': categoryId,
        'difficulty': difficulty.name,
        'text': text,
        'correctAnswer': correctAnswer,
        'incorrectAnswers': incorrectAnswers,
      };

  factory Question.fromMap(Map<String, Object?> map) => Question(
        id: map['id'] as String,
        categoryId: map['categoryId'] as int?,
        difficulty:
            Difficulty.tryParse(map['difficulty'] as String?) ?? Difficulty.medium,
        text: map['text'] as String,
        correctAnswer: map['correctAnswer'] as String,
        incorrectAnswers: List<String>.from(map['incorrectAnswers'] as List),
      );

  @override
  String toString() => 'Question($id, $text)';
}
