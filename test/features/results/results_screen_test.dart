import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/theme/answer_colors.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/medal_colors.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/results/views/results_screen.dart';

const _phone = Size(390, 844);
const _tablet = Size(1280, 800);

AnswerRecord _answer(int i, {required String? chosen, required bool correct, int ms = 4200, int points = 0}) =>
    AnswerRecord(
      questionId: 'q$i',
      questionText: 'Question number $i?',
      correctAnswer: 'Right $i',
      chosenAnswer: chosen,
      isCorrect: correct,
      timeTakenMs: ms,
      points: points,
    );

/// Correct, wrong, skipped, timed out.
List<AnswerRecord> _answers() => [
      _answer(1, chosen: 'Right 1', correct: true, points: 250),
      _answer(2, chosen: 'Wrong 2', correct: false),
      _answer(3, chosen: null, correct: false, ms: 1500),
      _answer(4, chosen: null, correct: false, ms: 20000),
    ];

MatchResult _result(String name, int score, GameConfig config) => MatchResult(
      matchId: 'm1',
      config: config,
      playerUid: null,
      playerName: name,
      score: score,
      answers: _answers(),
      finishedAt: DateTime(2026, 12, 8, 10),
    );

GameOutcome _solo({GameMode mode = GameMode.solo}) {
  final config = GameConfig(mode: mode, questionCount: 4);
  return GameOutcome(
    config: config,
    results: [_result('Tester', 250, config)],
    startedAt: DateTime(2026, 12, 8, 9, 59),
  );
}

GameOutcome _passAndPlay() {
  const config = GameConfig(
    mode: GameMode.passAndPlay,
    questionCount: 4,
    playerNames: ['Sara', 'Omar', 'Lina'],
  );
  return GameOutcome(
    config: config,
    results: [
      _result('Sara', 250, config),
      _result('Omar', 600, config),
      _result('Lina', 100, config),
    ],
    startedAt: DateTime(2026, 12, 8, 9, 55),
  );
}

class _Visits {
  Object? gameExtra;
}

Future<_Visits> _pump(
  WidgetTester tester, {
  GameOutcome? outcome,
  Size size = _phone,
  ThemeData? theme,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final visits = _Visits();
  final router = GoRouter(
    initialLocation: Routes.results,
    initialExtra: outcome,
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => const Scaffold(body: Text('Home page'))),
      GoRoute(
        path: Routes.game,
        builder: (_, state) {
          visits.gameExtra = state.extra;
          return const Scaffold(body: Text('Game page'));
        },
      ),
      GoRoute(
        path: Routes.results,
        builder: (_, state) => ResultsPage(outcome: state.extra as GameOutcome?),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(theme: theme ?? AppTheme.light, routerConfig: router));
  await tester.pumpAndSettle();
  return visits;
}

void main() {
  testWidgets('phone: score, correct out of total, time, and every answer in one column',
      (tester) async {
    await _pump(tester, outcome: _solo());

    expect(find.byKey(const ValueKey('results-single-column')), findsOneWidget);
    expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
    expect(find.text('250'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('29.9 s'), findsOneWidget); // 4.2 + 4.2 + 1.5 + 20
    expect(find.text('Review'), findsOneWidget);
    expect(find.byKey(const ValueKey('results-ranking')), findsNothing);

    await tester.scrollUntilVisible(find.byKey(const ValueKey('review-4')), 200);
    expect(find.text('Your answer: Right 1'), findsOneWidget);
    expect(find.text('Your answer: Wrong 2'), findsOneWidget);
    expect(find.text('Correct answer: Right 2'), findsOneWidget);
    expect(find.text('Your answer: Skipped'), findsOneWidget);
    expect(find.text('Your answer: Time ran out'), findsOneWidget);
    expect(find.text('Correct answer: Right 4'), findsOneWidget);
    expect(find.text('+250'), findsOneWidget);
    expect(find.text('20.0 s'), findsOneWidget);
  });

  testWidgets('correct and wrong answers use the theme answer colours', (tester) async {
    await _pump(tester, outcome: _solo(), theme: AppTheme.dark);

    CircleAvatar badge(int n) => tester.widget<CircleAvatar>(
          find.descendant(of: find.byKey(ValueKey('review-$n')), matching: find.byType(CircleAvatar)),
        );
    await tester.scrollUntilVisible(find.byKey(const ValueKey('review-2')), 200);
    expect(badge(1).backgroundColor, AnswerColors.dark.correct);
    expect(badge(2).backgroundColor, AnswerColors.dark.wrong);
  });

  testWidgets('tablet: summary on the left, review on the right', (tester) async {
    await _pump(tester, outcome: _solo(), size: _tablet);

    final summary = find.byKey(const ValueKey('results-summary-pane'));
    final review = find.byKey(const ValueKey('results-review-pane'));
    expect(summary, findsOneWidget);
    expect(review, findsOneWidget);
    expect(tester.getTopLeft(summary).dx, lessThan(tester.getTopLeft(review).dx));
    expect(find.byKey(const ValueKey('review-4')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pass-and-play: ranking with medals, the winner reviewed first', (tester) async {
    await _pump(tester, outcome: _passAndPlay(), size: _tablet);

    expect(find.byKey(const ValueKey('results-ranking')), findsOneWidget);
    final omar = tester.getTopLeft(find.byKey(const ValueKey('ranking-Omar')));
    final sara = tester.getTopLeft(find.byKey(const ValueKey('ranking-Sara')));
    final lina = tester.getTopLeft(find.byKey(const ValueKey('ranking-Lina')));
    expect(omar.dy, lessThan(sara.dy));
    expect(sara.dy, lessThan(lina.dy));
    final gold = tester.widget<CircleAvatar>(
      find.descendant(of: find.byKey(const ValueKey('ranking-Omar')), matching: find.byType(CircleAvatar)),
    );
    expect(gold.backgroundColor, MedalColors.light.gold);
    expect(find.text('Review: Omar'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ranking-Lina')));
    await tester.pumpAndSettle();
    expect(find.text('Review: Lina'), findsOneWidget);

    // Rotating keeps the chosen player.
    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('results-single-column')), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Review: Lina'), 200);
    expect(find.text('Review: Lina'), findsOneWidget);
  });

  testWidgets('Play again starts the same kind of match', (tester) async {
    final outcome = _solo();
    final visits = await _pump(tester, outcome: outcome);
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();
    expect(find.text('Game page'), findsOneWidget);
    expect(visits.gameExtra, same(outcome.config));
  });

  testWidgets('Home goes home', (tester) async {
    await _pump(tester, outcome: _solo());
    await tester.tap(find.widgetWithText(OutlinedButton, 'Home'));
    await tester.pumpAndSettle();
    expect(find.text('Home page'), findsOneWidget);
  });

  testWidgets('a challenge result only offers Home', (tester) async {
    await _pump(tester, outcome: _solo(mode: GameMode.challenge));
    expect(find.text('Play again'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Home'), findsOneWidget);
  });

  testWidgets('without a result it says so', (tester) async {
    await _pump(tester);
    expect(find.textContaining('no result to show'), findsOneWidget);
    expect(find.text('Play again'), findsNothing);
  });
}
