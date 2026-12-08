import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/features/game/logic/lifelines.dart';

void main() {
  const wrong = ['Wrong 1', 'Wrong 2', 'Wrong 3'];
  const correct = 'Right';
  const question = Question(
    id: 'q',
    text: 'Which one is right?',
    correctAnswer: correct,
    incorrectAnswers: wrong,
  );

  group('50/50', () {
    test('1000 seeds: always exactly 2 options, never the correct one', () {
      for (var seed = 0; seed < 1000; seed++) {
        final hidden = fiftyFifty(question, Random(seed));
        expect(hidden, hasLength(2), reason: 'seed $seed');
        expect(hidden.toSet(), hasLength(2), reason: 'seed $seed: two different options');
        expect(hidden, isNot(contains(correct)), reason: 'seed $seed');
        expect(wrong, containsAll(hidden), reason: 'seed $seed');
      }
    });

    test('different seeds hide different pairs', () {
      final pairs = {
        for (var seed = 0; seed < 100; seed++) (fiftyFifty(question, Random(seed))..sort()).join('|'),
      };
      expect(pairs.length, greaterThan(1));
    });

    test('the same seed hides the same pair', () {
      expect(fiftyFifty(question, Random(7)), fiftyFifty(question, Random(7)));
    });

    test('does not change the question', () {
      final options = [...wrong];
      fiftyFifty(
        Question(id: 'q', text: '?', correctAnswer: correct, incorrectAnswers: options),
        Random(1),
      );
      expect(options, wrong);
    });
  });

  group('once per match', () {
    test('50/50 and skip can each be used only once', () {
      final use = LifelineUse();
      expect(use.isAvailable(Lifeline.fiftyFifty), isTrue);

      expect(use.use(Lifeline.fiftyFifty), isTrue);
      expect(use.use(Lifeline.fiftyFifty), isFalse);
      expect(use.isUsed(Lifeline.fiftyFifty), isTrue);

      expect(use.isAvailable(Lifeline.skip), isTrue, reason: 'separate from 50/50');
      expect(use.use(Lifeline.skip), isTrue);
      expect(use.use(Lifeline.skip), isFalse);
    });
  });
}
