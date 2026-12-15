import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/router.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/game/repositories/match_repository.dart';
import 'package:quiz_arena/features/results/view_models/results_view_model.dart';

import '../game/game_test_deps.dart';

const _phone = Size(390, 844);
const _phoneLandscape = Size(844, 390);

/// An in-memory repository whose reads wait for [gate] and can fail.
class _Matches extends InMemoryMatchRepository {
  _Matches() : super(GameTestDeps.inMemory().database);

  /// While set, [loadMatch] waits for it.
  Completer<void>? gate;
  bool fail = false;
  int loads = 0;

  @override
  Future<GameOutcome?> loadMatch(String matchId) async {
    loads++;
    await gate?.future;
    if (fail) throw Exception('database is locked');
    return super.loadMatch(matchId);
  }
}

/// A match as `loadMatch` gives it back: the config has no preset questions.
GameOutcome _match({
  String id = 'match-1',
  GameMode mode = GameMode.solo,
  Map<String, int> scores = const {'Tester': 250},
  List<Question>? presetQuestions,
}) {
  final config = GameConfig(
    mode: mode,
    questionCount: 2,
    playerNames: scores.keys.toList(),
    presetQuestions: presetQuestions,
  );
  return GameOutcome(
    config: config,
    startedAt: DateTime(2026, 12, 8, 9, 58),
    results: [
      for (final entry in scores.entries)
        MatchResult(
          matchId: id,
          config: config,
          playerUid: null,
          playerName: entry.key,
          score: entry.value,
          answers: [
            AnswerRecord(
              questionId: 'q0',
              questionText: 'Sample question 1?',
              correctAnswer: 'Right 1',
              chosenAnswer: 'Right 1',
              isCorrect: true,
              timeTakenMs: 4000,
              points: entry.value,
            ),
            const AnswerRecord(
              questionId: 'q1',
              questionText: 'Sample question 2?',
              correctAnswer: 'Right 2',
              chosenAnswer: 'Wrong 2',
              isCorrect: false,
              timeTakenMs: 6000,
              points: 0,
            ),
          ],
          finishedAt: DateTime(2026, 12, 8, 10),
        ),
    ],
  );
}

/// Opens the app's real `/results` route with a match id, the way the History tab
/// does: `context.push(Routes.results, extra: matchId)`.
Future<GoRouter> _open(WidgetTester tester, _Matches matches, String matchId) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _phone;
  addTearDown(tester.view.reset);

  final router = buildRouter(initialLocation: Routes.results);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    Provider<MatchRepository>.value(
      value: matches,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pump();
  unawaited(router.push(Routes.results, extra: matchId));
  await tester.pump();
  // The page transition; not pumpAndSettle, the loading indicator never settles.
  await tester.pump(const Duration(seconds: 1));
  return router;
}

void main() {
  late _Matches matches;

  setUp(() => matches = _Matches());

  testWidgets('shows a loading indicator, then the saved score and answers', (tester) async {
    await matches.saveMatch(_match());
    matches.gate = Completer<void>();
    await _open(tester, matches, 'match-1');

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const ValueKey('final-score')), findsNothing);
    expect(find.text('Play again'), findsNothing);

    matches.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
    expect(find.text('250'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('review-2')), 200);
    expect(find.text('Your answer: Wrong 2'), findsOneWidget);
    expect(find.text('Correct answer: Right 2'), findsOneWidget);
  });

  testWidgets('pass-and-play: the ranking, and rotating keeps the chosen player',
      (tester) async {
    await matches.saveMatch(
      _match(
        mode: GameMode.passAndPlay,
        scores: const {'Sara': 250, 'Omar': 600, 'Lina': 100},
      ),
    );
    await _open(tester, matches, 'match-1');
    await tester.pumpAndSettle();

    double top(String name) => tester.getTopLeft(find.byKey(ValueKey('ranking-$name'))).dy;
    expect(top('Omar'), lessThan(top('Sara')));
    expect(top('Sara'), lessThan(top('Lina')));

    final lina = find.byKey(const ValueKey('ranking-Lina'));
    await tester.ensureVisible(lina);
    await tester.pumpAndSettle();
    await tester.tap(lina);
    await tester.pumpAndSettle();

    tester.view.physicalSize = _phoneLandscape;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('results-review-pane')), findsOneWidget);
    expect(find.text('Review: Lina'), findsOneWidget);

    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Review: Lina'), 200);
    expect(find.text('Review: Lina'), findsOneWidget);
    expect(matches.loads, 1, reason: 'rotating does not load the match again');
  });

  testWidgets('an unknown id says the match was not found', (tester) async {
    await _open(tester, matches, 'no-such-match');
    await tester.pumpAndSettle();

    expect(find.textContaining('Match not found'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Play again'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Home'), findsOneWidget);
  });

  testWidgets('a failed load can be tried again', (tester) async {
    await matches.saveMatch(_match());
    matches.fail = true;
    await _open(tester, matches, 'match-1');
    await tester.pumpAndSettle();

    expect(find.text('Could not load this match.'), findsOneWidget);
    expect(find.byKey(const ValueKey('final-score')), findsNothing);

    matches
      ..fail = false
      ..gate = Completer<void>();
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    matches.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
    expect(matches.loads, 2);
  });

  testWidgets('a loaded solo match can be played again', (tester) async {
    await matches.saveMatch(_match());
    await _open(tester, matches, 'match-1');
    await tester.pumpAndSettle();
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('a loaded pack match only offers Home', (tester) async {
    await matches.saveMatch(_match(mode: GameMode.pack));
    await _open(tester, matches, 'match-1');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
    expect(find.text('Play again'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Home'), findsOneWidget);
  });

  testWidgets('leaving while the match is loading does not crash', (tester) async {
    await matches.saveMatch(_match());
    matches.gate = Completer<void>();
    final router = await _open(tester, matches, 'match-1');

    router.pop();
    await tester.pumpAndSettle(); // the page and its view-model are disposed
    matches.gate!.complete();
    await tester.pumpAndSettle();

    expect(matches.loads, 1);
    expect(tester.takeException(), isNull);
  });

  test('Play again: which matches offer it', () {
    const question = Question(
      id: 'p1',
      text: 'Sample pack question?',
      correctAnswer: 'Right',
      incorrectAnswers: ['Wrong 1', 'Wrong 2', 'Wrong 3'],
    );
    bool canPlayAgain(GameMode mode, {List<Question>? preset}) =>
        ResultsViewModel(outcome: _match(mode: mode, presetQuestions: preset)).canPlayAgain;

    expect(canPlayAgain(GameMode.solo), isTrue);
    expect(canPlayAgain(GameMode.passAndPlay), isTrue);
    expect(canPlayAgain(GameMode.pack), isFalse);
    expect(canPlayAgain(GameMode.pack, preset: [question]), isTrue,
        reason: 'right after the game the pack questions are still known');
    expect(canPlayAgain(GameMode.challenge, preset: [question]), isFalse);
    expect(canPlayAgain(GameMode.daily, preset: [question]), isFalse);
  });
}
