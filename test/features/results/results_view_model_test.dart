import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/results/view_models/results_view_model.dart';

AnswerRecord _answer({required bool correct, String? chosen = 'X', int ms = 4000, int points = 0}) =>
    AnswerRecord(
      questionId: 'q',
      questionText: 'Q?',
      correctAnswer: 'A',
      chosenAnswer: correct ? 'A' : chosen,
      isCorrect: correct,
      timeTakenMs: ms,
      points: points,
    );

MatchResult _result(String name, int score, List<AnswerRecord> answers, {GameMode mode = GameMode.solo}) =>
    MatchResult(
      matchId: 'm1',
      config: GameConfig(mode: mode, questionCount: answers.length),
      playerUid: null,
      playerName: name,
      score: score,
      answers: answers,
      finishedAt: DateTime(2026, 12, 8, 10),
    );

GameOutcome _outcome(List<MatchResult> results, {GameMode mode = GameMode.solo}) => GameOutcome(
      config: GameConfig(mode: mode, questionCount: results.first.answers.length),
      results: results,
      startedAt: DateTime(2026, 12, 8, 9, 58),
    );

void main() {
  test('no outcome: nothing to show', () {
    final vm = ResultsViewModel();
    expect(vm.hasResult, isFalse);
    expect(vm.selected, isNull);
    expect(vm.ranking, isEmpty);
    expect(vm.canPlayAgain, isFalse);
  });

  test('solo: the one result, its accuracy', () {
    final vm = ResultsViewModel(
      outcome: _outcome([
        _result('Tester', 400, [
          _answer(correct: true, points: 250),
          _answer(correct: true, points: 150),
          _answer(correct: false),
          _answer(correct: false),
        ]),
      ]),
    );
    expect(vm.isPassAndPlay, isFalse);
    expect(vm.selected!.playerName, 'Tester');
    expect(vm.accuracy, 0.5);
    expect(vm.canPlayAgain, isTrue);
  });

  test('pass-and-play: ranked by score, the winner shown first, others selectable', () {
    final vm = ResultsViewModel(
      outcome: _outcome(mode: GameMode.passAndPlay, [
        _result('Sara', 100, [_answer(correct: true, points: 100)]),
        _result('Omar', 300, [_answer(correct: true, points: 300)]),
        _result('Lina', 0, [_answer(correct: false)]),
      ]),
    );
    expect(vm.ranking.map((r) => r.playerName), ['Omar', 'Sara', 'Lina']);
    expect(vm.selected!.playerName, 'Omar');

    var notified = 0;
    vm.addListener(() => notified++);
    vm.select(2);
    expect(vm.selected!.playerName, 'Lina');
    expect(notified, 1);

    vm.select(9); // out of range: ignored
    expect(vm.selected!.playerName, 'Lina');
    expect(notified, 1);
  });

  test('a challenge or the daily challenge cannot be played again', () {
    for (final mode in [GameMode.challenge, GameMode.daily]) {
      final vm = ResultsViewModel(
        outcome: _outcome(mode: mode, [_result('Tester', 0, [_answer(correct: false)], mode: mode)]),
      );
      expect(vm.canPlayAgain, isFalse, reason: '$mode');
    }
  });

  test('skipped and timed-out answers are told apart by the time taken', () {
    expect(AnswerOutcome.of(_answer(correct: true)), AnswerOutcome.correct);
    expect(AnswerOutcome.of(_answer(correct: false)), AnswerOutcome.wrong);
    expect(AnswerOutcome.of(_answer(correct: false, chosen: null, ms: 3000)), AnswerOutcome.skipped);
    expect(AnswerOutcome.of(_answer(correct: false, chosen: null, ms: 20000)), AnswerOutcome.timedOut);
  });

  test('durations', () {
    expect(formatDuration(4200), '4.2 s');
    expect(formatDuration(59900), '59.9 s');
    expect(formatDuration(65000), '1 min 05 s');
  });
}
