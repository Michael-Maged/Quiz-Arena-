import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/fakes/fake_voice_service.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/game/models/finish_status.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/game/repositories/match_repository.dart';
import 'package:quiz_arena/features/game/view_models/game_view_model.dart';
import 'package:quiz_arena/features/game/views/question_screen.dart';
import 'package:quiz_arena/features/results/views/results_screen.dart';

import '../game/game_test_deps.dart';

const _saveMessage = 'This match could not be saved on this device.';
const _scoreMessage = 'Your score could not be sent to the leaderboard.';
const _challengeMessage = 'Your challenge result could not be sent.';

/// Longer than a SnackBar stays (4 s) plus its animations.
const _snackBarTime = Duration(seconds: 5);

/// A save that waits for [gate], then fails.
class _FailingMatches extends InMemoryMatchRepository {
  _FailingMatches() : super(GameTestDeps.inMemory().database);

  final gate = Completer<void>();

  @override
  Future<void> saveMatch(GameOutcome outcome) async {
    await gate.future;
    throw Exception('disk full');
  }
}

/// Hears nothing until the test ends, like a player who stays silent.
class _SilentVoice extends FakeVoiceService {
  @override
  Future<String?> listen() => Completer<String?>().future;
}

GameOutcome _outcome({FinishStatus? status}) {
  const config = GameConfig(mode: GameMode.solo, questionCount: 1);
  return GameOutcome(
    config: config,
    startedAt: DateTime(2026, 12, 8, 9, 59),
    finishStatus: status,
    results: [
      MatchResult(
        matchId: 'match-1',
        config: config,
        playerUid: null,
        playerName: 'Tester',
        score: 250,
        answers: const [
          AnswerRecord(
            questionId: 'q0',
            questionText: 'Sample question?',
            correctAnswer: 'Right',
            chosenAnswer: 'Right',
            isCorrect: true,
            timeTakenMs: 4000,
            points: 250,
          ),
        ],
        finishedAt: DateTime(2026, 12, 8, 10),
      ),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget page,
  MatchRepository? matches,
  VoiceService? voice,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: '/start',
    routes: [
      GoRoute(path: '/start', builder: (_, _) => page),
      GoRoute(
        path: Routes.home,
        builder: (_, _) => const Scaffold(body: Text('Home page')),
      ),
      GoRoute(
        path: Routes.results,
        builder: (_, state) => ResultsPage(outcome: state.extra as GameOutcome?),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MatchRepository>.value(
          value: matches ?? GameTestDeps.inMemory().matches,
        ),
        Provider<VoiceService>.value(value: voice ?? FakeVoiceService()),
        Provider<VoiceSettings>.value(value: VoiceSettings()),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  final messages = {
    FinishFailure.save: _saveMessage,
    FinishFailure.score: _scoreMessage,
    FinishFailure.challenge: _challengeMessage,
  };

  for (final MapEntry(key: failure, value: message) in messages.entries) {
    testWidgets('$failure before the page opened: says so once', (tester) async {
      final status = FinishStatus()
        ..fail(failure)
        ..complete();
      await _pump(tester, page: ResultsPage(outcome: _outcome(status: status)));

      expect(find.widgetWithText(SnackBar, message), findsOneWidget);
      expect(find.byKey(const ValueKey('final-score')), findsOneWidget);

      await tester.pump(_snackBarTime);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('$failure after the page opened: says so then', (tester) async {
      final status = FinishStatus();
      await _pump(tester, page: ResultsPage(outcome: _outcome(status: status)));
      expect(find.byType(SnackBar), findsNothing);

      status.fail(failure);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.widgetWithText(SnackBar, message), findsOneWidget);
    });
  }

  testWidgets('several failures: one message after the other', (tester) async {
    final status = FinishStatus()
      ..fail(FinishFailure.save)
      ..fail(FinishFailure.score);
    await _pump(tester, page: ResultsPage(outcome: _outcome(status: status)));

    expect(find.text(_saveMessage), findsOneWidget);
    expect(find.text(_scoreMessage), findsNothing);

    await tester.pump(_snackBarTime);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text(_saveMessage), findsNothing);
    expect(find.text(_scoreMessage), findsOneWidget);
  });

  testWidgets('everything worked: no message', (tester) async {
    final status = FinishStatus();
    await _pump(tester, page: ResultsPage(outcome: _outcome(status: status)));
    status.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('rotating does not show the message again', (tester) async {
    final status = FinishStatus()..fail(FinishFailure.save);
    await _pump(tester, page: ResultsPage(outcome: _outcome(status: status)));
    await tester.pump(_snackBarTime);
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('results-review-pane')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('the buttons still work while the message is shown', (tester) async {
    final status = FinishStatus()..fail(FinishFailure.save);
    await _pump(tester, page: ResultsPage(outcome: _outcome(status: status)));
    expect(find.text(_saveMessage), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Home'));
    await tester.pumpAndSettle();
    expect(find.text('Home page'), findsOneWidget);
  });

  testWidgets('a failure after the page closed does not crash', (tester) async {
    final status = FinishStatus();
    await _pump(tester, page: ResultsPage(outcome: _outcome(status: status)));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Home'));
    await tester.pumpAndSettle();
    expect(find.text('Home page'), findsOneWidget);

    status
      ..fail(FinishFailure.challenge)
      ..complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a match loaded by its id shows no message', (tester) async {
    final matches = GameTestDeps.inMemory().matches;
    await matches.saveMatch(_outcome());
    await _pump(tester, matches: matches, page: const ResultsPage(matchId: 'match-1'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('from the last question to Results: a slow, failed save is shown there',
      (tester) async {
    var now = DateTime(2026, 12, 8, 10);
    final deps = GameTestDeps.inMemory();
    final matches = _FailingMatches();
    late GameViewModel vm;
    await _pump(
      tester,
      voice: _SilentVoice(),
      page: ChangeNotifierProvider<GameViewModel>(
        create: (_) => vm = GameViewModel(
          config: const GameConfig(mode: GameMode.solo, questionCount: 1),
          trivia: FakeTriviaRepository(),
          matches: matches,
          scores: deps.scores,
          challenges: deps.challenges,
          clock: () => now,
        )..load(),
        child: const QuestionScreen(),
      ),
    );

    // The mic is still listening when the time runs out: its message stays for 30 s.
    await tester.tap(find.byTooltip('Answer by voice'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Listening…'), findsOneWidget);
    now = now.add(vm.questionTime);
    await tester.pump(vm.tickInterval);
    now = now.add(vm.revealTime);
    await tester.pump(vm.tickInterval);
    await tester.pump(const Duration(seconds: 1)); // page transition

    // Results is open although the match is still being saved.
    expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
    expect(find.text(_saveMessage), findsNothing);

    matches.gate.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_saveMessage), findsOneWidget);
    expect(find.textContaining('Listening…'), findsNothing);
  });
}
