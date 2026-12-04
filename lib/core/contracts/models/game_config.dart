import 'enums.dart';
import 'question.dart';

/// Everything the game screen needs to start a match.
///
/// Passed as the `extra` of the `/game` route.
class GameConfig {
  const GameConfig({
    required this.mode,
    required this.questionCount,
    this.categoryId,
    this.difficulty,
    this.playerNames = const ['Player'],
    this.presetQuestions,
    this.challengeId,
    this.packId,
  });

  final GameMode mode;
  final int? categoryId;

  /// `null` means any difficulty.
  final Difficulty? difficulty;

  /// 5–50.
  final int questionCount;

  /// 1 name for solo, 2–4 names for pass-and-play.
  final List<String> playerNames;

  /// Filled for challenges, packs and the daily challenge: play exactly these questions.
  final List<Question>? presetQuestions;

  /// Filled when answering a friend challenge.
  final String? challengeId;

  /// Filled when playing a custom pack.
  final String? packId;

  Map<String, Object?> toMap() => {
        'mode': mode.name,
        'categoryId': categoryId,
        'difficulty': difficulty?.name,
        'questionCount': questionCount,
        'playerNames': playerNames,
        'presetQuestions': presetQuestions?.map((q) => q.toMap()).toList(),
        'challengeId': challengeId,
        'packId': packId,
      };

  factory GameConfig.fromMap(Map<String, Object?> map) => GameConfig(
        mode: GameMode.parse(map['mode'] as String),
        categoryId: map['categoryId'] as int?,
        difficulty: Difficulty.tryParse(map['difficulty'] as String?),
        questionCount: map['questionCount'] as int,
        playerNames: List<String>.from(map['playerNames'] as List? ?? const []),
        presetQuestions: (map['presetQuestions'] as List?)
            ?.map((q) => Question.fromMap(Map<String, Object?>.from(q as Map)))
            .toList(),
        challengeId: map['challengeId'] as String?,
        packId: map['packId'] as String?,
      );
}
