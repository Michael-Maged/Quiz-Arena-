import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/fakes/fake_voice_service.dart';
import 'package:quiz_arena/core/theme/answer_colors.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/game/logic/game_state.dart';
import 'package:quiz_arena/features/game/logic/lifelines.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/game/view_models/game_view_model.dart';
import 'package:quiz_arena/features/game/views/question_screen.dart';
import 'package:quiz_arena/features/results/views/results_screen.dart';

import 'game_test_deps.dart';

const _phone = Size(390, 844);
const _phoneLandscape = Size(844, 390);

/// A match on the real Question and Results screens, with a clock the test moves.
class _Game {
  DateTime now = DateTime(2026, 12, 8, 10);
  final deps = GameTestDeps.inMemory();
  late GameViewModel vm;

  Map<String, GameOutcome> get saved => (deps.matches as InMemoryMatchRepository).saved;

  List<AnswerRecord> get answers => vm.currentPlayer.answers;
  int get right => vm.currentQuestion!.correctIndex;
  int get wrong => (right + 1) % 4;

  /// Moves the clock and the timers forward together.
  Future<void> wait(WidgetTester tester, Duration duration) async {
    now = now.add(duration);
    await tester.pump(duration);
  }

  Future<void> reveal(WidgetTester tester) => wait(tester, vm.revealTime);
}

Future<_Game> _start(
  WidgetTester tester, {
  int count = 3,
  GameMode mode = GameMode.solo,
  List<String> names = const ['Tester'],
  String? challengeId,
  Size size = _phone,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final game = _Game();
  final router = GoRouter(
    initialLocation: Routes.game,
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (_, _) => const Scaffold(body: Text('Home page')),
      ),
      GoRoute(
        path: Routes.game,
        builder: (_, _) => ChangeNotifierProvider<GameViewModel>(
          create: (_) => game.vm = GameViewModel(
            config: GameConfig(
              mode: mode,
              questionCount: count,
              playerNames: names,
              challengeId: challengeId,
              presetQuestions: [
                for (var i = 1; i <= count; i++)
                  Question(
                    id: 'q$i',
                    text: 'Sample question $i?',
                    correctAnswer: 'Right $i',
                    incorrectAnswers: ['Wrong A$i', 'Wrong B$i', 'Wrong C$i'],
                  ),
              ],
            ),
            trivia: FakeTriviaRepository(),
            matches: game.deps.matches,
            scores: game.deps.scores,
            challenges: game.deps.challenges,
            playerUid: 'uid-1',
            random: Random(3),
            clock: () => game.now,
          )..load(),
          child: const QuestionScreen(),
        ),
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
        Provider<VoiceService>.value(value: FakeVoiceService()),
        Provider<VoiceSettings>.value(value: VoiceSettings()..setEnabled(false)),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump();
  return game;
}

Finder _option(int i) => find.byKey(ValueKey('answer-option-$i'));
final _skip = find.text('Skip');
final _fiftyFifty = find.text('50/50');
final _ready = find.byKey(const ValueKey('pass-phone-ready'));

void main() {
  group('1. taps in the same frame', () {
    testWidgets('the same answer twice counts once', (tester) async {
      final game = await _start(tester);
      await tester.tap(_option(game.right));
      await tester.tap(_option(game.right));
      await tester.pump();
      expect(game.answers, hasLength(1));
      expect(find.text('Score 250'), findsOneWidget); // 150 + 20 × 5
      expect(find.text('Streak 1'), findsOneWidget);
    });

    testWidgets('two different answers: only the first counts', (tester) async {
      final game = await _start(tester);
      await tester.tap(_option(game.wrong));
      await tester.tap(_option(game.right));
      await tester.pump();
      expect(game.answers.single.isCorrect, isFalse);
      expect(find.text('Score 0'), findsOneWidget);
      expect(find.text('Streak 0'), findsOneWidget);
    });

    testWidgets('an answer, then 50/50 or Skip: only the answer counts', (tester) async {
      final game = await _start(tester);
      await tester.tap(_option(game.right));
      await tester.tap(_fiftyFifty);
      await tester.tap(_skip);
      await tester.pump();
      expect(game.answers.single.isCorrect, isTrue);
      expect(game.vm.questionNumber, 1);
      expect(game.vm.hiddenOptions, isEmpty);
      expect(game.vm.currentPlayer.lifelines.isAvailable(Lifeline.fiftyFifty), isTrue);
      expect(game.vm.currentPlayer.lifelines.isAvailable(Lifeline.skip), isTrue);
    });

    testWidgets('Skip, then an answer: the next question is not answered unseen',
        (tester) async {
      final game = await _start(tester);
      await tester.tap(_skip);
      await tester.tap(_option(0)); // still showing question 1
      await tester.pump();
      expect(game.answers, hasLength(1));
      expect(game.answers.single.chosenAnswer, isNull);
      expect(find.text('Question 2 / 3'), findsOneWidget);
      expect(game.vm.canAnswer, isTrue);

      // Question 2 is answered as usual.
      await tester.tap(_option(game.right));
      await tester.pump();
      expect(game.answers, hasLength(2));
    });

    testWidgets('Skip, then 50/50: 50/50 is not used up on the next question',
        (tester) async {
      final game = await _start(tester);
      await tester.tap(_skip);
      await tester.tap(_fiftyFifty);
      await tester.pump();
      expect(find.text('Question 2 / 3'), findsOneWidget);
      expect(game.vm.hiddenOptions, isEmpty);
      expect(game.vm.canUse(Lifeline.fiftyFifty), isTrue);
    });

    testWidgets('Skip twice skips one question', (tester) async {
      final game = await _start(tester);
      await tester.tap(_skip);
      await tester.tap(_skip);
      await tester.pump();
      expect(find.text('Question 2 / 3'), findsOneWidget);
      expect(game.answers, hasLength(1));
    });
  });

  group('2. an answer at the deadline', () {
    testWidgets('the time-up tick first: the tap is refused', (tester) async {
      final game = await _start(tester);
      game.now = game.now.add(game.vm.questionTime);
      game.vm.checkTime();
      await tester.tap(_option(game.right)); // the screen still shows the open question
      await tester.pump();
      expect(game.answers.single.chosenAnswer, isNull);
      expect(find.text('Score 0'), findsOneWidget);
      expect(find.text("Time's up! 0 points"), findsOneWidget);
    });

    testWidgets('the tap first: no timeout is added', (tester) async {
      final game = await _start(tester);
      game.now = game.now.add(game.vm.questionTime);
      await tester.tap(_option(game.right));
      game.vm.checkTime();
      await tester.pump(game.vm.tickInterval);
      expect(game.answers.single.isCorrect, isTrue);
      expect(game.answers.single.timeTakenMs, 20000);
      expect(find.text('Score 150'), findsOneWidget, reason: 'no time bonus');

      await game.reveal(tester);
      expect(find.text('Question 2 / 3'), findsOneWidget);
      expect(game.answers, hasLength(1));
    });
  });

  group('3. rotating while the answer is shown', () {
    testWidgets('keeps the colours and the points; the next question comes once',
        (tester) async {
      final game = await _start(tester);
      await tester.tap(_option(game.wrong));
      await tester.pump();
      await game.wait(tester, const Duration(milliseconds: 700));

      void expectReveal() {
        Color? colour(int i) => tester
            .widget<Card>(find.descendant(of: _option(i), matching: find.byType(Card)))
            .color;
        expect(colour(game.right), AnswerColors.light.correct);
        expect(colour(game.wrong), AnswerColors.light.wrong);
        expect(find.text('Wrong answer. 0 points'), findsOneWidget);
        expect(find.text('Question 1 / 3'), findsOneWidget);
      }

      tester.view.physicalSize = _phoneLandscape;
      await tester.pump();
      expect(find.byKey(const ValueKey('options-grid')), findsOneWidget);
      expectReveal();
      tester.view.physicalSize = _phone;
      await tester.pump();
      expectReveal();

      // 1.5 s in total, not 1.5 s after the rotation.
      await game.wait(tester, const Duration(milliseconds: 700));
      expectReveal();
      await game.wait(tester, const Duration(milliseconds: 100));
      expect(find.text('Question 2 / 3'), findsOneWidget);
      expect(find.text('20 s'), findsOneWidget);

      await game.reveal(tester);
      expect(find.text('Question 2 / 3'), findsOneWidget, reason: 'no second advance');
      expect(game.answers, hasLength(1));
    });
  });

  group('4. lifelines', () {
    testWidgets('Skip, then answering the next question', (tester) async {
      final game = await _start(tester);
      await tester.tap(_skip);
      await tester.pump();
      await tester.tap(_option(game.right));
      await tester.pump();
      expect(game.answers.map((a) => a.chosenAnswer), [null, 'Right 2']);
      expect(find.text('Streak 1'), findsOneWidget);
    });

    testWidgets('Skip on the last question ends the match once', (tester) async {
      final game = await _start(tester, count: 1);
      await tester.tap(_skip);
      await tester.tap(_skip);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await game.wait(tester, const Duration(seconds: 30));

      expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
      expect(game.saved, hasLength(1));
      expect(game.saved.values.single.results.single.answers, hasLength(1));
      expect(game.deps.scores.submitted, hasLength(1));
    });

    testWidgets('50/50, then Skip: both used, the next question has 4 options',
        (tester) async {
      final game = await _start(tester);
      await tester.tap(_fiftyFifty);
      await tester.pump();
      expect(game.vm.hiddenOptions, hasLength(2));
      await tester.tap(_skip);
      await tester.pump();
      expect(find.text('Question 2 / 3'), findsOneWidget);
      expect(game.vm.hiddenOptions, isEmpty);
      expect(game.vm.canUse(Lifeline.fiftyFifty), isFalse);
      expect(game.vm.canUse(Lifeline.skip), isFalse);
      expect(game.answers.single.chosenAnswer, isNull);
    });
  });

  group('5. pass-and-play', () {
    Future<_Game> passing(WidgetTester tester, {Size size = _phone}) async {
      final game = await _start(
        tester,
        count: 2,
        mode: GameMode.passAndPlay,
        names: const ['Sara', 'Omar'],
        size: size,
      );
      for (var i = 0; i < 2; i++) {
        await tester.tap(_option(game.right));
        await tester.pump();
        await game.reveal(tester);
      }
      expect(game.vm.state, GameState.passingPhone);
      return game;
    }

    testWidgets('Ready twice in the same frame starts the turn once', (tester) async {
      final game = await passing(tester);
      await tester.tap(_ready);
      await tester.tap(_ready);
      await tester.pump();
      expect(game.vm.state, GameState.playing);
      expect(find.text('Question 1 / 2'), findsOneWidget);
      expect(game.answers, isEmpty);
    });

    for (final (name, size) in [('portrait', _phone), ('landscape', _phoneLandscape)]) {
      testWidgets('a double tap on Ready does not touch the question under it ($name)',
          (tester) async {
        final game = await passing(tester, size: size);
        await tester.ensureVisible(_ready);
        await tester.pump();
        final finger = tester.getCenter(_ready);
        await tester.tapAt(finger);
        await tester.pump();
        await game.wait(tester, const Duration(milliseconds: 150));
        await tester.tapAt(finger);
        await tester.pump();
        expect(game.answers, isEmpty);
        expect(game.vm.hiddenOptions, isEmpty);

        // Playing on works.
        await game.wait(tester, const Duration(seconds: 1));
        await tester.tap(_option(game.right));
        await tester.pump();
        expect(game.answers, hasLength(1));
      });
    }

    testWidgets('rotating on "Pass the phone" changes nothing', (tester) async {
      final game = await passing(tester);
      tester.view.physicalSize = _phoneLandscape;
      await tester.pump();
      await game.wait(tester, const Duration(seconds: 30));
      tester.view.physicalSize = _phone;
      await tester.pump();
      expect(find.text('Pass the phone to Omar'), findsOneWidget);
      expect(find.textContaining('Sample question'), findsNothing);

      await tester.tap(_ready);
      await tester.pump();
      expect(find.text('20 s'), findsOneWidget, reason: 'his timer starts now');
      expect(game.vm.players.first.answers, hasLength(2));
    });
  });

  group('6. leaving', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Leave the game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Leave the game?'), findsOneWidget);
    }

    testWidgets('during the reveal: no timer, listener or exception is left', (tester) async {
      final game = await _start(tester);
      await tester.tap(_option(game.right));
      await tester.pump();
      await openDialog(tester);
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('Home page'), findsOneWidget);

      // The view-model is disposed: time passes and nothing moves.
      await game.wait(tester, const Duration(seconds: 60));
      expect(game.vm.questionNumber, 1);
      expect(game.answers, hasLength(1));
      expect(game.saved, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('during the last reveal: the match is lost, as the dialog said',
        (tester) async {
      final game = await _start(
        tester,
        count: 1,
        mode: GameMode.challenge,
        challengeId: 'challenge-1',
      );
      await tester.tap(_option(game.right));
      await tester.pump();
      await openDialog(tester);
      await tester.tap(find.text('Leave'));
      await tester.pump();
      // The reveal ends while the page is still closing.
      await game.reveal(tester);
      await tester.pumpAndSettle();

      expect(find.text('Home page'), findsOneWidget);
      expect(game.saved, isEmpty);
      expect(game.deps.challenges.results, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the match ends behind the dialog: Results opens, without the dialog',
        (tester) async {
      final game = await _start(tester, count: 1);
      await tester.tap(_option(game.right));
      await tester.pump();
      await openDialog(tester);
      await game.reveal(tester);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byKey(const ValueKey('final-score')), findsOneWidget);
      expect(find.text('Leave the game?'), findsNothing);
      expect(game.saved, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('closing the game while Results opens: no exception', (tester) async {
      final game = await _start(tester, count: 1);
      await tester.tap(_option(game.right));
      await tester.pump();
      await game.reveal(tester); // finished: Results is on its way in
      GoRouter.of(tester.element(find.byType(QuestionScreen))).go(Routes.home);
      await tester.pumpAndSettle();
      await game.wait(tester, const Duration(seconds: 30));

      expect(find.text('Home page'), findsOneWidget);
      expect(game.saved, hasLength(1), reason: 'the match was over, so it is kept');
      expect(tester.takeException(), isNull);
    });
  });
}
