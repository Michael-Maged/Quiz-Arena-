import 'dart:math';

import '../../../core/contracts/contracts.dart';

/// The two lifelines. Each one can be used **once per match** (once per player in
/// pass-and-play). Owner: Part 3.
enum Lifeline {
  fiftyFifty('50/50'),
  skip('Skip');

  const Lifeline(this.label);

  final String label;
}

/// The 50/50 lifeline: the two options to hide.
///
/// Picks **exactly two** of the question's incorrect answers at random. It only ever
/// picks from `incorrectAnswers`, so the correct answer can never be hidden.
/// [random] is a parameter so tests can use a fixed seed.
List<String> fiftyFifty(Question question, Random random) {
  final wrong = question.incorrectAnswers;
  if (wrong.length < 2) {
    throw ArgumentError.value(question, 'question', 'needs at least 2 incorrect answers');
  }
  final shuffled = [...wrong]..shuffle(random);
  return shuffled.take(2).toList();
}

/// Which lifelines one player has already used.
class LifelineUse {
  final Set<Lifeline> _used = {};

  bool isUsed(Lifeline lifeline) => _used.contains(lifeline);

  bool isAvailable(Lifeline lifeline) => !isUsed(lifeline);

  /// Marks [lifeline] as used. Returns `false` (and changes nothing) when it was
  /// already used, so a second 50/50 or skip is refused.
  bool use(Lifeline lifeline) => _used.add(lifeline);
}
