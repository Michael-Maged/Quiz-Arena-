import '../../../core/contracts/contracts.dart';

/// How many points one answer is worth. Pure functions, so every row of the
/// scoring table can be unit-tested. Owner: Part 3.
///
/// | Thing                         | Value                                   |
/// |-------------------------------|-----------------------------------------|
/// | Base points                   | easy 100, medium 150, hard 200          |
/// | Time bonus                    | 5 points for each full second left      |
/// | Streak multiplier             | 1–2 in a row ×1, 3–4 ×1.5, 5 or more ×2 |
/// | Wrong answer / time ran out   | 0 points, streak back to 0              |
/// | Skip (lifeline)               | 0 points, streak kept                   |
///
/// `points = (base + timeBonus) × multiplier`, rounded.
abstract final class Scoring {
  /// Time to answer one question.
  static const questionTime = Duration(seconds: 20);

  static const bonusPerSecond = 5;

  static int basePoints(Difficulty difficulty) => switch (difficulty) {
        Difficulty.easy => 100,
        Difficulty.medium => 150,
        Difficulty.hard => 200,
      };

  /// 5 points for each **full** second left: 12.9 s left gives 12 × 5 = 60.
  static int timeBonus(Duration timeLeft) {
    final seconds = timeLeft.inSeconds.clamp(0, questionTime.inSeconds);
    return seconds * bonusPerSecond;
  }

  /// [streak] counts the correct answers in a row **including** this one.
  static double multiplier(int streak) {
    if (streak >= 5) return 2;
    if (streak >= 3) return 1.5;
    return 1;
  }

  /// Points for a correct answer. Wrong answers, timeouts and skips are worth 0.
  ///
  /// Example: medium, 12 s left, 3rd correct in a row → (150 + 60) × 1.5 = 315.
  static int pointsFor({
    required Difficulty difficulty,
    required Duration timeLeft,
    required int streak,
  }) =>
      ((basePoints(difficulty) + timeBonus(timeLeft)) * multiplier(streak)).round();
}
