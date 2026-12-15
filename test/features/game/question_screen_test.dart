import 'dart:async';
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
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/game/view_models/game_view_model.dart';
import 'package:quiz_arena/features/game/views/question_screen.dart';
import 'package:quiz_arena/features/game/views/widgets/answer_option.dart';

import 'game_test_deps.dart';

const _phone = Size(390, 844);
const _phoneLandscape = Size(844, 390);
const _tablet = Size(800, 1280);
const _tabletLandscape = Size(1280, 800);

/// A clock the test moves together with `tester.pump`.
class _Clock {
  DateTime now = DateTime(2026, 12, 8, 10);
}

class _Voice extends FakeVoiceService {
  _Voice({this.broken = false, this.slowMic = false});

  /// Every [speak] and [stop] throws, like a phone without a text-to-speech engine.
  final bool broken;

  /// [listen] hears nothing until the test completes the last of [heard].
  final bool slowMic;
  final heard = <Completer<String?>>[];

  final spoken = <String>[];

  /// 'stop' and 'speak', in the order they were called.
  final calls = <String>[];

  @override
  Future<void> speak(String text) async {
    calls.add('speak');
    spoken.add(text);
    if (broken) throw Exception('no text-to-speech engine');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    if (broken) throw Exception('no text-to-speech engine');
  }

  @override
  Future<String?> listen() {
    if (!slowMic) return super.listen();
    heard.add(Completer<String?>());
    return heard.last.future;
  }
}

List<Question> _questions(int count) => [
      for (var i = 0; i < count; i++)
        Question(
          id: 'q$i',
          text: 'Question number ${i + 1}?',
          correctAnswer: 'Right ${i + 1}',
          incorrectAnswers: ['Wrong A${i + 1}', 'Wrong B${i + 1}', 'Wrong C${i + 1}'],
        ),
    ];

class _Harness {
  _Harness(this.clock, this.voice);

  final _Clock clock;
  final _Voice voice;
  final deps = GameTestDeps.inMemory();
  late GameViewModel vm;
  GameOutcome? results;

  /// Moves the clock and the test's fake timers forward together.
  Future<void> wait(WidgetTester tester, Duration duration) async {
    clock.now = clock.now.add(duration);
    await tester.pump(duration);
  }

  int get correctIndex => vm.currentQuestion!.correctIndex;
  int get wrongIndex => (correctIndex + 1) % 4;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  Size size = _phone,
  ThemeData? theme,
  GameMode mode = GameMode.solo,
  List<String> names = const ['Tester'],
  int count = 5,
  bool voiceOn = true,
  bool preset = true,
  _Voice? voice,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final harness = _Harness(_Clock(), voice ?? _Voice());
  final deps = harness.deps;
  final config = GameConfig(
    mode: mode,
    questionCount: count,
    playerNames: names,
    presetQuestions: preset ? _questions(count) : null,
  );

  final router = GoRouter(
    initialLocation: Routes.game,
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (_, _) => const Scaffold(body: Text('Home page')),
      ),
      GoRoute(
        path: Routes.game,
        // Like GamePage, but with the test's clock.
        builder: (_, _) => ChangeNotifierProvider<GameViewModel>(
          create: (_) => harness.vm = GameViewModel(
            config: config,
            trivia: FakeTriviaRepository(),
            matches: deps.matches,
            scores: deps.scores,
            challenges: deps.challenges,
            random: Random(3),
            clock: () => harness.clock.now,
          )..load(),
          child: const QuestionScreen(),
        ),
      ),
      GoRoute(
        path: Routes.results,
        builder: (_, state) {
          harness.results = state.extra as GameOutcome?;
          return const Scaffold(body: Text('Results page'));
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<VoiceService>.value(value: harness.voice),
        Provider<VoiceSettings>.value(value: VoiceSettings()..setEnabled(voiceOn)),
      ],
      child: MaterialApp.router(theme: theme ?? AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pump(); // questions loaded
  await tester.pump();
  return harness;
}

Finder _option(int i) => find.byKey(ValueKey('answer-option-$i'));

void main() {
  group('layouts', () {
    testWidgets('phone: question, timer, score, streak, lifelines and 1 column of options',
        (tester) async {
      await _pump(tester);

      expect(find.text('Question 1 / 5'), findsOneWidget);
      expect(find.text('Question number 1?'), findsOneWidget);
      expect(find.text('20 s'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Score 0'), findsOneWidget);
      expect(find.text('Streak 0'), findsOneWidget);
      expect(find.text('50/50'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.byTooltip('Read aloud'), findsOneWidget);
      expect(find.byTooltip('Answer by voice'), findsOneWidget);

      expect(find.byKey(const ValueKey('options-column')), findsOneWidget);
      expect(find.byKey(const ValueKey('options-grid')), findsNothing);
      expect(find.byType(AnswerOption), findsNWidgets(4));
      // One column: B is under A, same left edge.
      expect(tester.getTopLeft(_option(1)).dy, greaterThan(tester.getBottomLeft(_option(0)).dy));
      expect(tester.getTopLeft(_option(1)).dx, tester.getTopLeft(_option(0)).dx);
    });

    for (final (name, size) in [
      ('tablet portrait', _tablet),
      ('tablet landscape', _tabletLandscape),
      ('phone landscape', _phoneLandscape),
    ]) {
      testWidgets('$name: options in a 2×2 grid', (tester) async {
        await _pump(tester, size: size);

        expect(find.byKey(const ValueKey('options-grid')), findsOneWidget);
        expect(find.byKey(const ValueKey('options-column')), findsNothing);
        final a = tester.getTopLeft(_option(0));
        final b = tester.getTopLeft(_option(1));
        final c = tester.getTopLeft(_option(2));
        final d = tester.getTopLeft(_option(3));
        expect(b.dy, a.dy, reason: 'A and B on the first row');
        expect(b.dx, greaterThan(a.dx));
        expect(c.dx, a.dx, reason: 'C under A');
        expect(c.dy, greaterThan(a.dy));
        expect(d.dx, b.dx);
        expect(d.dy, c.dy);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('landscape: the question is left of the grid', (tester) async {
      await _pump(tester, size: _tabletLandscape);
      expect(
        tester.getTopRight(find.byKey(const ValueKey('question-text'))).dx,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('options-grid'))).dx),
      );
    });

    testWidgets('dark theme renders on phone and tablet', (tester) async {
      await _pump(tester, theme: AppTheme.dark);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = _tabletLandscape;
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('options-grid')), findsOneWidget);
    });
  });

  group('playing', () {
    testWidgets('a correct answer turns green, scores, then the next question comes',
        (tester) async {
      final h = await _pump(tester);
      await h.wait(tester, const Duration(seconds: 8)); // 12 s left

      await tester.tap(_option(h.correctIndex));
      await tester.pump();

      final card = tester.widget<Card>(
        find.descendant(of: _option(h.correctIndex), matching: find.byType(Card)),
      );
      expect(card.color, AnswerColors.light.correct);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('+210 points'), findsOneWidget);
      expect(find.text('Score 210'), findsOneWidget);
      expect(find.text('Streak 1'), findsOneWidget);

      await h.wait(tester, const Duration(milliseconds: 1500));
      expect(find.text('Question 2 / 5'), findsOneWidget);
      expect(find.text('20 s'), findsOneWidget);
    });

    testWidgets('a wrong answer turns red and shows the correct one', (tester) async {
      final h = await _pump(tester);
      await tester.tap(_option(h.wrongIndex));
      await tester.pump();

      Card cardOf(int i) =>
          tester.widget<Card>(find.descendant(of: _option(i), matching: find.byType(Card)));
      expect(cardOf(h.wrongIndex).color, AnswerColors.light.wrong);
      expect(cardOf(h.correctIndex).color, AnswerColors.light.correct);
      expect(find.text('Wrong answer. 0 points'), findsOneWidget);

      // A second tap does nothing.
      await tester.tap(_option(h.correctIndex), warnIfMissed: false);
      await tester.pump();
      expect(find.text('Score 0'), findsOneWidget);
    });

    testWidgets('the countdown runs, and time running out counts as wrong', (tester) async {
      final h = await _pump(tester);
      await h.wait(tester, const Duration(seconds: 15));
      expect(find.text('5 s'), findsOneWidget);

      await h.wait(tester, const Duration(seconds: 5));
      expect(find.text("Time's up! 0 points"), findsOneWidget);
      expect(h.vm.currentPlayer.answers.single.chosenAnswer, isNull);
    });

    testWidgets('50/50 hides two wrong options and is then greyed out', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('50/50'));
      await tester.pump();

      final hidden = tester
          .widgetList<AnswerOption>(find.byType(AnswerOption))
          .where((o) => o.state == AnswerOptionState.hidden)
          .toList();
      expect(hidden, hasLength(2));
      expect(hidden.map((o) => o.text), isNot(contains('Right 1')));
      final button = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('lifeline-fifty-fifty')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('Skip moves on at once and is then greyed out', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Skip'));
      await tester.pump();

      expect(find.text('Question 2 / 5'), findsOneWidget);
      final button = tester.widget<OutlinedButton>(find.byKey(const ValueKey('lifeline-skip')));
      expect(button.onPressed, isNull);
    });

    testWidgets('read aloud speaks the question and its options', (tester) async {
      final h = await _pump(tester);
      h.voice.spoken.clear(); // the question was read by itself when it appeared
      await tester.tap(find.byTooltip('Read aloud'));
      await tester.pump();
      expect(h.voice.spoken.single, startsWith('Question: Question number 1?. A: '));
    });

    testWidgets('the mic answers with the letter that was heard', (tester) async {
      final h = await _pump(tester);
      h.voice.nextHeard = const ['a', 'b', 'c', 'd'][h.correctIndex];
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      await tester.pump();

      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(h.vm.currentPlayer.correctCount, 1);
    });

    testWidgets('the mic says sorry when the answer is not understood', (tester) async {
      final h = await _pump(tester);
      h.voice.nextHeard = 'banana';
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Sorry, say A, B, C or D'), findsOneWidget);
      expect(h.voice.spoken, contains('Sorry, say A, B, C or D'));
      expect(h.vm.currentPlayer.answers, isEmpty);
    });
  });

  group('rotation', () {
    testWidgets('keeps the question, score, streak and time left', (tester) async {
      final h = await _pump(tester);
      await tester.tap(_option(h.correctIndex));
      await tester.pump();
      await h.wait(tester, const Duration(milliseconds: 1500));
      await h.wait(tester, const Duration(seconds: 7)); // 13 s left on question 2
      await tester.tap(find.text('50/50'));
      await tester.pump();

      final vm = h.vm;
      expect(find.text('Question 2 / 5'), findsOneWidget);
      expect(find.text('Score 250'), findsOneWidget);
      expect(find.text('13 s'), findsOneWidget);

      // Rotate to landscape: the grid appears, everything else stays.
      tester.view.physicalSize = _phoneLandscape;
      await tester.pump();
      expect(find.byKey(const ValueKey('options-grid')), findsOneWidget);
      expect(identical(h.vm, vm), isTrue, reason: 'the view-model is not re-created');
      expect(find.text('Question 2 / 5'), findsOneWidget);
      expect(find.text('Score 250'), findsOneWidget);
      expect(find.text('Streak 1'), findsOneWidget);
      expect(find.text('13 s'), findsOneWidget);
      expect(
        tester
            .widgetList<AnswerOption>(find.byType(AnswerOption))
            .where((o) => o.state == AnswerOptionState.hidden),
        hasLength(2),
      );

      // And back: the timer kept running from the same deadline.
      await h.wait(tester, const Duration(seconds: 3));
      tester.view.physicalSize = _phone;
      await tester.pump();
      expect(find.byKey(const ValueKey('options-column')), findsOneWidget);
      expect(find.text('10 s'), findsOneWidget);
      expect(find.text('Question 2 / 5'), findsOneWidget);
    });
  });

  group('pass-and-play', () {
    testWidgets('hides the question between players, then the next player plays',
        (tester) async {
      final h = await _pump(tester, mode: GameMode.passAndPlay, names: ['Sara', 'Omar'], count: 1);
      expect(find.text("Sara's turn"), findsOneWidget);

      await tester.tap(_option(h.correctIndex));
      await tester.pump();
      await h.wait(tester, const Duration(milliseconds: 1500));

      expect(find.text('Pass the phone to Omar'), findsOneWidget);
      expect(find.text('Player 2 of 2'), findsOneWidget);
      expect(find.byType(AnswerOption), findsNothing);
      expect(find.text('Question number 1?'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('pass-phone-ready')));
      await tester.pump();
      expect(find.text("Omar's turn"), findsOneWidget);
      expect(find.text('Score 0'), findsOneWidget);
      expect(find.text('Question 1 / 1'), findsOneWidget);
    });
  });

  group('leaving and finishing', () {
    testWidgets('the last answer opens Results with the outcome', (tester) async {
      final h = await _pump(tester, count: 1);
      await tester.tap(_option(h.correctIndex));
      await tester.pump();
      await h.wait(tester, const Duration(milliseconds: 1500));
      await tester.pump(const Duration(seconds: 1)); // page transition

      expect(find.text('Results page'), findsOneWidget);
      expect(h.results, isNotNull);
      expect(h.results!.results.single.correctCount, 1);

      // The finished match was saved. This player has no uid (not signed in),
      // so no score goes to the leaderboards.
      await h.vm.finishPipeline;
      final matches = h.deps.matches as InMemoryMatchRepository;
      expect(matches.saved[h.results!.matchId], same(h.results));
      expect(h.deps.scores.submitted, isEmpty);
    });

    testWidgets('closing during a match asks "Leave the game?" first', (tester) async {
      await _pump(tester);
      await tester.tap(find.byTooltip('Leave the game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Leave the game?'), findsOneWidget);

      await tester.tap(find.text('Keep playing'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Leave the game?'), findsNothing);
      expect(find.text('Question 1 / 5'), findsOneWidget);

      await tester.tap(find.byTooltip('Leave the game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Leave'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Home page'), findsOneWidget);
    });
  });

  group('reading questions aloud', () {
    /// Answers the current question and waits until the next screen shows.
    Future<void> answer(WidgetTester tester, _Harness h) async {
      await tester.tap(_option(h.correctIndex));
      await tester.pump();
      await h.wait(tester, const Duration(milliseconds: 1500));
    }

    testWidgets('each question is read once, when it appears', (tester) async {
      final h = await _pump(tester, count: 3);
      final options = h.vm.currentQuestion!.options;
      final first = 'Question: Question number 1?. A: ${options[0]}. B: ${options[1]}. '
          'C: ${options[2]}. D: ${options[3]}';
      expect(h.voice.spoken, [first]);

      // The timer rebuilds the screen all the time: not read again.
      await h.wait(tester, const Duration(seconds: 1));
      await h.wait(tester, const Duration(seconds: 1));
      expect(h.voice.spoken, [first]);

      // Not while the answer is shown, only when the next question appears.
      await tester.tap(_option(h.wrongIndex));
      await tester.pump();
      expect(h.voice.spoken, [first]);
      await h.wait(tester, const Duration(milliseconds: 1500));
      expect(h.voice.spoken, [first, h.vm.spokenQuestion]);
      expect(h.voice.spoken.last, startsWith('Question: Question number 2?. A: '));

      // Also after the time ran out.
      await h.wait(tester, const Duration(seconds: 20));
      expect(h.voice.spoken, hasLength(2));
      await h.wait(tester, const Duration(milliseconds: 1500));
      expect(h.voice.spoken, hasLength(3));
      expect(h.voice.spoken.last, startsWith('Question: Question number 3?. A: '));

      // Nothing more at the end of the match.
      await answer(tester, h);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Results page'), findsOneWidget);
      expect(h.voice.spoken, hasLength(3));
    });

    testWidgets('the first question is read once the questions are loaded', (tester) async {
      // Not preset: they come from the trivia repository after the screen opened.
      final h = await _pump(tester, preset: false);
      expect(h.vm.state, GameState.playing);
      expect(h.voice.spoken, [h.vm.spokenQuestion]);
    });

    testWidgets('after Skip the next question is read', (tester) async {
      final h = await _pump(tester);
      await tester.tap(find.text('Skip'));
      await tester.pump();

      expect(h.voice.spoken, hasLength(2));
      expect(h.voice.spoken.last, startsWith('Question: Question number 2?. A: '));
    });

    testWidgets('50/50 does not read the question again', (tester) async {
      final h = await _pump(tester);
      await tester.tap(find.text('50/50'));
      await tester.pump();
      expect(h.voice.spoken, hasLength(1));
    });

    testWidgets('rotating does not read the question again', (tester) async {
      final h = await _pump(tester);
      tester.view.physicalSize = _phoneLandscape;
      await tester.pump();
      expect(find.byKey(const ValueKey('options-grid')), findsOneWidget);
      tester.view.physicalSize = _phone;
      await tester.pump();
      await h.wait(tester, const Duration(seconds: 1));
      expect(h.voice.spoken, hasLength(1));
    });

    testWidgets('voice off: nothing is read, and Read aloud says voice is off', (tester) async {
      final h = await _pump(tester, voiceOn: false);
      await answer(tester, h);
      expect(find.text('Question 2 / 5'), findsOneWidget);
      expect(h.voice.spoken, isEmpty);

      await tester.tap(find.byTooltip('Read aloud'));
      await tester.pump();
      expect(find.textContaining('Voice is off'), findsOneWidget);
      expect(h.voice.spoken, isEmpty);
    });

    testWidgets('pass-and-play: silent on "Pass the phone", read again for the next player',
        (tester) async {
      final h = await _pump(
        tester,
        mode: GameMode.passAndPlay,
        names: const ['Sara', 'Omar'],
        count: 1,
      );
      final question = h.voice.spoken.single;

      await answer(tester, h);
      expect(h.vm.state, GameState.passingPhone);
      await h.wait(tester, const Duration(seconds: 5));
      expect(h.voice.spoken, [question], reason: 'Omar must not hear the question early');

      await tester.tap(find.textContaining('ready'));
      await tester.pump();
      expect(h.vm.state, GameState.playing);
      expect(h.voice.spoken, [question, question]);

      await h.wait(tester, const Duration(seconds: 1));
      expect(h.voice.spoken, hasLength(2));
    });

    testWidgets('a voice that fails does not disturb the game', (tester) async {
      final h = await _pump(tester, voice: _Voice(broken: true));
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsNothing);

      await answer(tester, h);
      expect(find.text('Question 2 / 5'), findsOneWidget);
      expect(h.voice.spoken, hasLength(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('stopping the voice', () {
    testWidgets('an answer and the time running out stop it, once each', (tester) async {
      final h = await _pump(tester);
      expect(h.voice.calls, ['speak']);

      await tester.tap(_option(h.correctIndex));
      await tester.pump();
      expect(h.voice.calls, ['speak', 'stop']);

      await h.wait(tester, const Duration(milliseconds: 1500));
      expect(h.voice.calls, ['speak', 'stop', 'speak']);

      await h.wait(tester, const Duration(seconds: 20));
      expect(find.text("Time's up! 0 points"), findsOneWidget);
      expect(h.voice.calls, ['speak', 'stop', 'speak', 'stop']);
    });

    testWidgets('Skip stops it before the next question is read', (tester) async {
      final h = await _pump(tester);
      await tester.tap(find.text('Skip'));
      await tester.pump();

      expect(h.voice.calls, ['speak', 'stop', 'speak']);
      expect(h.voice.spoken.last, startsWith('Question: Question number 2?'));
    });

    testWidgets('the end of the match stops it', (tester) async {
      final h = await _pump(tester, count: 1);
      await tester.tap(_option(h.correctIndex));
      await tester.pump();
      await tester.tap(find.byTooltip('Read aloud')); // again, while the answer is shown
      await tester.pump();
      expect(h.voice.calls.last, 'speak');

      await h.wait(tester, const Duration(milliseconds: 1500));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Results page'), findsOneWidget);
      expect(h.voice.calls.last, 'stop');
    });

    testWidgets('quitting stops it, and nothing is read on the way out', (tester) async {
      final h = await _pump(tester);
      await tester.tap(find.byTooltip('Leave the game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      h.voice.calls.clear();

      await tester.tap(find.text('Leave'));
      await tester.pump();
      await tester.pump();
      expect(h.voice.calls, ['stop']);

      // The page is still closing when the question ends.
      await h.wait(tester, const Duration(seconds: 20));
      await h.wait(tester, const Duration(milliseconds: 1500));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Home page'), findsOneWidget);
      expect(h.voice.calls, ['stop']);
    });

    testWidgets('closing the screen in any other way stops it too', (tester) async {
      final h = await _pump(tester);
      h.voice.calls.clear();
      GoRouter.of(tester.element(find.byType(QuestionScreen))).go(Routes.home);
      await tester.pumpAndSettle();
      expect(find.text('Home page'), findsOneWidget);
      expect(h.voice.calls, ['stop']);
    });

    testWidgets('a stop that fails does not disturb the game', (tester) async {
      final h = await _pump(tester, count: 3, voice: _Voice(broken: true));
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(find.text('Question 2 / 3'), findsOneWidget);
      expect(h.voice.spoken, hasLength(2), reason: 'the next question is still read');

      // The mic stops the reading first; that fails too, and it listens anyway.
      h.voice.nextHeard = const ['a', 'b', 'c', 'd'][h.correctIndex];
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      await tester.pump();
      expect(h.vm.currentPlayer.correctCount, 1);

      await h.wait(tester, const Duration(milliseconds: 1500));
      await h.wait(tester, const Duration(seconds: 20));
      await h.wait(tester, const Duration(milliseconds: 1500));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Results page'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('stopping the mic', () {
    /// Taps the mic; nothing is heard until the test says so.
    Future<_Harness> listening(WidgetTester tester, {Size size = _phone}) async {
      final h = await _pump(tester, size: size, voice: _Voice(slowMic: true));
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byTooltip('Listening…'), findsOneWidget);
      return h;
    }

    Future<void> expectNotListening(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byTooltip('Listening…'), findsNothing);
    }

    /// Something was heard too late: nothing is answered, said or shown.
    Future<void> expectIgnored(WidgetTester tester, _Harness h, String? heard) async {
      final answers = h.vm.currentPlayer.answers.length;
      h.voice.heard.first.complete(heard);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(h.vm.currentPlayer.answers, hasLength(answers));
      expect(find.byType(SnackBar), findsNothing);
      expect(h.voice.spoken, isNot(contains('Sorry, say A, B, C or D')));
    }

    for (final (name, size) in [
      ('phone portrait', _phone),
      ('phone landscape', _phoneLandscape),
      ('tablet portrait', _tablet),
      ('tablet landscape', _tabletLandscape),
    ]) {
      testWidgets('$name: nothing covers the lifelines while listening', (tester) async {
        await listening(tester, size: size);
        expect(find.byType(SnackBar), findsNothing);
        for (final key in ['lifeline-skip', 'lifeline-fifty-fifty']) {
          expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget, reason: key);
        }

        // And they work.
        await tester.tap(find.text('50/50'));
        await tester.pump();
        expect(find.byTooltip('Listening…'), findsOneWidget, reason: 'same question');
        await tester.tap(find.text('Skip'));
        await tester.pump();
        expect(find.text('Question 2 / 5'), findsOneWidget);
      });
    }

    testWidgets('the mic button stands out and tells screen readers', (tester) async {
      final semantics = tester.ensureSemantics();
      await listening(tester);

      final button = tester.widget<IconButton>(
        find.ancestor(of: find.byIcon(Icons.mic), matching: find.byType(IconButton)),
      );
      final scheme = AppTheme.light.colorScheme;
      const disabled = {WidgetState.disabled};
      expect(button.style!.backgroundColor!.resolve(disabled), scheme.primary);
      expect(button.style!.foregroundColor!.resolve(disabled), scheme.onPrimary);

      expect(
        tester.getSemantics(find.byIcon(Icons.mic)),
        isSemantics(
          label: 'Listening… say A, B, C or D',
          tooltip: 'Listening…',
          isLiveRegion: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('"Sorry" goes away by itself, and at once when trying again', (tester) async {
      final h = await _pump(tester, voice: _Voice(slowMic: true));
      Future<void> mishear() async {
        await tester.tap(find.byTooltip('Answer by voice'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(SnackBar), findsNothing);
        h.voice.heard.last.complete('banana');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Sorry, say A, B, C or D'), findsOneWidget);
      }

      await mishear();
      await mishear(); // the first "Sorry" is gone while listening again
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Skip').hitTestable(), findsOneWidget);
    });

    testWidgets('a tapped answer ends it; a late result is ignored', (tester) async {
      final h = await listening(tester);
      await tester.tap(_option(h.wrongIndex));
      await expectNotListening(tester);
      await expectIgnored(tester, h, 'a');
    });

    testWidgets('the time running out ends it; a late result is ignored', (tester) async {
      final h = await listening(tester);
      await h.wait(tester, const Duration(seconds: 20));
      await expectNotListening(tester);
      await expectIgnored(tester, h, 'banana');
    });

    testWidgets('Skip ends it; a late result does not answer the next question',
        (tester) async {
      final h = await listening(tester);
      await tester.tap(find.text('Skip'));
      await expectNotListening(tester);
      expect(find.text('Question 2 / 5'), findsOneWidget);
      await expectIgnored(tester, h, 'a');
      expect(h.vm.canAnswer, isTrue);
    });

    testWidgets('a late result does not end listening for the next question', (tester) async {
      final h = await listening(tester);
      await tester.tap(find.text('Skip'));
      await expectNotListening(tester);
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(h.voice.heard, hasLength(2));

      h.voice.heard.first.complete('a'); // meant for question 1
      await tester.pump();
      expect(h.vm.canAnswer, isTrue);
      expect(find.byTooltip('Listening…'), findsOneWidget);

      h.voice.heard.last.complete(const ['a', 'b', 'c', 'd'][h.correctIndex]);
      await tester.pump();
      expect(h.vm.currentPlayer.correctCount, 1);
    });

    testWidgets('quitting ends it; a late result is ignored', (tester) async {
      final h = await listening(tester);
      await tester.tap(find.byTooltip('Leave the game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Leave'));
      await tester.pump();
      await tester.pump();

      // Heard while the page is still closing.
      h.voice.heard.single.complete('banana');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Home page'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(h.vm.currentPlayer.answers, isEmpty);
      expect(h.voice.spoken, isNot(contains('Sorry, say A, B, C or D')));
    });
  });
}
