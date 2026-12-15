import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/voice/device_voice_service.dart';
import 'package:quiz_arena/core/voice/voice_command_button.dart';
import 'package:quiz_arena/core/voice/voice_engines.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/game/view_models/game_view_model.dart';
import 'package:quiz_arena/features/game/views/question_screen.dart';

import '../../features/game/game_test_deps.dart';

// The real DeviceVoiceService on the real screens; only the two plugins are fake.

class _Speech implements SpeechEngine {
  final spoken = <(String, double)>[];

  @override
  Future<void> speak(String text, {required double rate}) async => spoken.add((text, rate));

  @override
  Future<void> stop() async {}
}

/// Hears nothing until the test calls [hear]; [cancel] ends the listen with `null`.
class _Listener implements ListenEngine {
  Completer<String?>? _current;
  int cancels = 0;

  bool get listening => _current != null;

  @override
  Future<String?> listen() => (_current = Completer<String?>()).future;

  void hear(String words) {
    _current?.complete(words);
    _current = null;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    _current?.complete(null);
    _current = null;
  }
}

class _Voice {
  final speech = _Speech();
  final listener = _Listener();
  final settings = VoiceSettings();
  late final service =
      DeviceVoiceService(settings: settings, speech: speech, listener: listener);
}

Future<void> _pumpApp(WidgetTester tester, _Voice voice, List<RouteBase> routes,
    {required String start}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);

  final router = GoRouter(initialLocation: start, routes: routes);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<VoiceService>.value(value: voice.service),
        Provider<VoiceSettings>.value(value: voice.settings),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pump();
}

void main() {
  group('mic button on a main screen', () {
    Future<void> pump(WidgetTester tester, _Voice voice) => _pumpApp(
          tester,
          voice,
          start: Routes.home,
          [
            GoRoute(
              path: Routes.home,
              builder: (_, _) => Scaffold(
                appBar: AppBar(title: const Text('HOME'), actions: const [VoiceCommandButton()]),
              ),
            ),
            GoRoute(
              path: Routes.arena,
              builder: (_, state) =>
                  Scaffold(body: Text('ARENA ${state.uri.queryParameters['tab']}')),
            ),
          ],
        );

    testWidgets('a spoken command opens its screen and is confirmed aloud at the saved rate',
        (tester) async {
      final voice = _Voice();
      await voice.settings.setRate(0.8);
      await pump(tester, voice);

      await tester.tap(find.byTooltip('Voice command'));
      await tester.pump();
      expect(voice.listener.listening, isTrue);
      expect(find.byTooltip('Listening…'), findsOneWidget);

      voice.listener.hear('open the leaderboard please');
      await tester.pumpAndSettle();

      expect(find.text('ARENA leaderboard'), findsOneWidget);
      expect(voice.speech.spoken.last, ('Opening Leaderboard', 0.8));
    });

    testWidgets('stopping the voice ends the listen: the button says nothing was heard',
        (tester) async {
      final voice = _Voice();
      await pump(tester, voice);

      await tester.tap(find.byTooltip('Voice command'));
      await tester.pump();
      await voice.service.stop();
      await tester.pumpAndSettle();

      expect(find.textContaining("Didn't catch that"), findsOneWidget);
      expect(find.byTooltip('Voice command'), findsOneWidget);
    });
  });

  group('answering a question by voice', () {
    late GameViewModel vm;

    Future<void> pump(WidgetTester tester, _Voice voice) {
      final deps = GameTestDeps.inMemory();
      final questions = [
        for (var i = 0; i < 5; i++)
          Question(
            id: 'q$i',
            text: 'Capital number ${i + 1}?',
            correctAnswer: 'Paris',
            incorrectAnswers: const ['London', 'Berlin', 'Madrid'],
          ),
      ];
      return _pumpApp(
        tester,
        voice,
        start: Routes.game,
        [
          GoRoute(
            path: Routes.game,
            builder: (_, _) => ChangeNotifierProvider<GameViewModel>(
              create: (_) => vm = GameViewModel(
                config: GameConfig(
                  mode: GameMode.solo,
                  questionCount: 5,
                  presetQuestions: questions,
                ),
                trivia: FakeTriviaRepository(),
                matches: deps.matches,
                scores: deps.scores,
                challenges: deps.challenges,
                random: Random(3),
                clock: () => DateTime(2026, 12, 15, 10),
              )..load(),
              child: const QuestionScreen(),
            ),
          ),
          GoRoute(path: Routes.results, builder: (_, _) => const Text('Results page')),
        ],
      );
    }

    Future<void> startListening(WidgetTester tester) async {
      await tester.pump();
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('the question is read aloud when it appears', (tester) async {
      final voice = _Voice();
      await pump(tester, voice);
      await tester.pump();

      expect(voice.speech.spoken.map((s) => s.$1), contains(startsWith('Question: Capital')));
    });

    testWidgets('saying the answer text answers correctly', (tester) async {
      final voice = _Voice();
      await pump(tester, voice);
      await startListening(tester);
      expect(voice.listener.listening, isTrue);

      voice.listener.hear("I think it's Paris");
      await tester.pump();
      await tester.pump();

      expect(vm.currentPlayer.correctCount, 1);
    });

    testWidgets('saying the letter of the right option answers correctly', (tester) async {
      final voice = _Voice();
      await pump(tester, voice);
      await startListening(tester);

      final letter = const ['option A', 'bee', 'see', 'dee'][vm.currentQuestion!.correctIndex];
      voice.listener.hear(letter);
      await tester.pump();
      await tester.pump();

      expect(vm.currentPlayer.correctCount, 1);
    });

    testWidgets('answering by tap while listening ends the listen', (tester) async {
      final voice = _Voice();
      await pump(tester, voice);
      await startListening(tester);
      final cancelsBefore = voice.listener.cancels;

      await tester.tap(find.byKey(ValueKey('answer-option-${vm.currentQuestion!.correctIndex}')));
      await tester.pump();
      await tester.pump();

      expect(voice.listener.cancels, greaterThan(cancelsBefore));
      expect(voice.listener.listening, isFalse);
      expect(find.text('Sorry, say A, B, C or D'), findsNothing);
    });
  });
}
