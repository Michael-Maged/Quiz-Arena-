import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/features/game/logic/scoring.dart';

void main() {
  group('base points', () {
    test('easy 100, medium 150, hard 200', () {
      expect(Scoring.basePoints(Difficulty.easy), 100);
      expect(Scoring.basePoints(Difficulty.medium), 150);
      expect(Scoring.basePoints(Difficulty.hard), 200);
    });
  });

  group('time bonus', () {
    test('5 points for each full second left', () {
      expect(Scoring.timeBonus(const Duration(seconds: 12)), 60);
      expect(Scoring.timeBonus(const Duration(milliseconds: 12900)), 60);
      expect(Scoring.timeBonus(const Duration(milliseconds: 999)), 0);
    });

    test('at most +100 with the full 20 seconds, never negative', () {
      expect(Scoring.timeBonus(Scoring.questionTime), 100);
      expect(Scoring.timeBonus(const Duration(seconds: 25)), 100);
      expect(Scoring.timeBonus(const Duration(seconds: -3)), 0);
    });
  });

  group('streak multiplier', () {
    test('1–2 in a row ×1, 3–4 ×1.5, 5 or more ×2', () {
      expect(Scoring.multiplier(1), 1);
      expect(Scoring.multiplier(2), 1);
      expect(Scoring.multiplier(3), 1.5);
      expect(Scoring.multiplier(4), 1.5);
      expect(Scoring.multiplier(5), 2);
      expect(Scoring.multiplier(12), 2);
    });
  });

  group('points', () {
    test('the example from the plan: medium, 12 s left, 3rd in a row = 315', () {
      expect(
        Scoring.pointsFor(
          difficulty: Difficulty.medium,
          timeLeft: const Duration(seconds: 12),
          streak: 3,
        ),
        315,
      );
    });

    test('easy with no time left and no streak is just the base', () {
      expect(
        Scoring.pointsFor(difficulty: Difficulty.easy, timeLeft: Duration.zero, streak: 1),
        100,
      );
    });

    test('hard, full time, 5 in a row is doubled', () {
      expect(
        Scoring.pointsFor(difficulty: Difficulty.hard, timeLeft: Scoring.questionTime, streak: 5),
        600,
      );
    });

    test('a half point is rounded', () {
      // (100 + 5) × 1.5 = 157.5
      expect(
        Scoring.pointsFor(
          difficulty: Difficulty.easy,
          timeLeft: const Duration(seconds: 1),
          streak: 3,
        ),
        158,
      );
    });
  });
}
