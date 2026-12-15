import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/fakes/fake_voice_service.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/setup/view_models/setup_view_model.dart';
import 'package:quiz_arena/features/setup/views/setup_screen.dart';
import 'package:quiz_arena/features/setup/views/setup_sections.dart';
import 'package:quiz_arena/features/setup/views/setup_voice_button.dart';

import 'fake_offline_trivia.dart';

const _phone = Size(400, 900);
const _tablet = Size(1000, 800);

/// Opens Setup on its own router, with a `/game` page that prints the config it got.
Future<SetupViewModel> _pump(
  WidgetTester tester, {
  Size size = _phone,
  String query = '',
  ThemeData? theme,
  TriviaRepository? trivia,
  VoiceService? voice,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final vm = SetupViewModel(
    trivia: trivia ?? FakeTriviaRepository(),
    auth: FakeAuthRepository(),
  );
  addTearDown(vm.dispose);

  final router = GoRouter(
    initialLocation: '${Routes.setup}$query',
    routes: [
      GoRoute(
        path: Routes.setup,
        builder: (_, state) => SetupScreen(
          mode: SetupScreen.modeFromQuery(state.uri.queryParameters['mode']),
        ),
      ),
      GoRoute(
        path: Routes.game,
        builder: (_, state) {
          final config = state.extra! as GameConfig;
          return Scaffold(
            body: Text(
              'GAME ${config.mode.name} ${config.categoryId} '
              '${config.difficulty?.name} ${config.questionCount} '
              '${config.playerNames.join(',')}',
            ),
          );
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SetupViewModel>.value(value: vm),
        // For the mic button in the app bar.
        Provider<VoiceService>.value(value: voice ?? FakeVoiceService()),
        Provider<VoiceSettings>.value(value: VoiceSettings()),
      ],
      child: MaterialApp.router(theme: theme ?? AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return vm;
}

/// Also finds widgets built just below the visible part of the scrolling lists.
Finder _key(String key) => find.byKey(ValueKey(key), skipOffstage: false);

/// Scrolls [finder] into view (both layouts scroll) and taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('content', () {
    testWidgets('shows every option, the mic button and Start', (tester) async {
      await _pump(tester);

      expect(find.text('Game setup'), findsOneWidget);
      expect(find.byType(SetupVoiceButton), findsOneWidget);
      expect(_key('setup-mode'), findsOneWidget);
      expect(find.text('Any category'), findsOneWidget);
      for (final category in FakeTriviaRepository.categories) {
        expect(find.text(category.name), findsOneWidget);
      }
      for (final option in DifficultyOption.values) {
        expect(find.text(option.label), findsOneWidget);
      }
      expect(_key('setup-count-slider'), findsOneWidget);
      expect(find.text('${SetupViewModel.defaultQuestions}'), findsOneWidget);
      expect(_key('setup-start'), findsOneWidget);
    });

    testWidgets('solo has no player fields', (tester) async {
      await _pump(tester);

      expect(find.byType(PlayersSection), findsNothing);
    });

    testWidgets('?mode=pass opens pass-and-play with two player fields', (tester) async {
      await _pump(tester, query: '?mode=pass');

      expect(find.byType(PlayersSection, skipOffstage: false), findsOneWidget);
      expect(_key('setup-player-0'), findsOneWidget);
      expect(_key('setup-player-1'), findsOneWidget);
    });

    testWidgets('switching to Pass & play shows the players', (tester) async {
      final vm = await _pump(tester);

      await _tap(tester, find.text('Pass & play'));

      expect(vm.mode, GameMode.passAndPlay);
      expect(find.byType(PlayersSection, skipOffstage: false), findsOneWidget);
    });

    testWidgets('renders in the dark theme', (tester) async {
      await _pump(tester, theme: AppTheme.dark);

      final context = tester.element(find.text('Game setup'));
      expect(Theme.of(context).brightness, Brightness.dark);
    });

    testWidgets('shows "Try again" when the categories cannot load', (tester) async {
      await _pump(tester, trivia: _OfflineTrivia());

      expect(find.text('Try again'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('offline: only saved categories, with "(32 offline)" and a badge',
        (tester) async {
      await _pump(tester, trivia: FakeOfflineTrivia());

      expect(_key('setup-offline'), findsOneWidget);
      expect(find.text('Science & Nature (32 offline)'), findsOneWidget);
      expect(find.text('History (10 offline)'), findsOneWidget);
      expect(find.text('Any category (42 offline)'), findsOneWidget);
      expect(find.text('Sports'), findsNothing, reason: 'nothing saved for Sports');
    });

    testWidgets('offline on a tablet: the grid shows the counts too', (tester) async {
      await _pump(tester, size: _tablet, trivia: FakeOfflineTrivia());

      expect(_key('setup-offline'), findsOneWidget);
      expect(find.text('Science & Nature (32 offline)'), findsOneWidget);
    });

    testWidgets('online: no badge', (tester) async {
      await _pump(tester);

      expect(_key('setup-offline'), findsNothing);
    });
  });

  group('layout', () {
    testWidgets('phone: one column, categories as chips', (tester) async {
      await _pump(tester);

      expect(_key('setup-phone-layout'), findsOneWidget);
      expect(_key('setup-wide-layout'), findsNothing);
      expect(find.byType(CategoryGrid), findsNothing);
      // "Any category" + the 5 fake categories.
      expect(find.byType(ChoiceChip), findsNWidgets(6));

      // Category above difficulty above the slider: a single column.
      final category = tester.getCenter(find.text('Any category'));
      final difficulty = tester.getCenter(_key('setup-difficulty'));
      final slider = tester.getCenter(_key('setup-count-slider'));
      expect(category.dy, lessThan(difficulty.dy));
      expect(difficulty.dy, lessThan(slider.dy));
    });

    testWidgets('tablet: category grid on the left, options on the right', (tester) async {
      await _pump(tester, size: _tablet);

      expect(_key('setup-wide-layout'), findsOneWidget);
      expect(_key('setup-phone-layout'), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.byType(CategoryCard), findsNWidgets(6));

      final grid = tester.getRect(_key('setup-category-grid'));
      final options = tester.getRect(_key('setup-options'));
      expect(grid.right, lessThanOrEqualTo(options.left));
      expect(grid.width, greaterThan(options.width));
      // Start sits under the options, not under the categories.
      expect(tester.getCenter(_key('setup-start')).dx, greaterThan(grid.right));
    });

    testWidgets('phone in landscape uses the wide layout', (tester) async {
      await _pump(tester, size: const Size(900, 400));

      expect(_key('setup-wide-layout'), findsOneWidget);
    });
  });

  group('rotation', () {
    /// Rotating changes the screen size, which swaps the layout.
    Future<void> rotate(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
    }

    String fieldText(WidgetTester tester, String key) => tester
        .widget<EditableText>(
          find.descendant(
            of: _key(key),
            matching: find.byType(EditableText),
            skipOffstage: false,
          ),
        )
        .controller
        .text;

    bool categorySelected(WidgetTester tester, int id, {required bool wide}) => wide
        ? tester.widget<CategoryCard>(_key('setup-category-$id')).selected
        : tester.widget<ChoiceChip>(_key('setup-category-$id')).selected;

    /// What the player picked and typed below, as the current layout shows it.
    void expectKept(WidgetTester tester, {required bool wide}) {
      expect(_key(wide ? 'setup-wide-layout' : 'setup-phone-layout'), findsOneWidget);
      expect(categorySelected(tester, 22, wide: wide), isTrue);
      expect(categorySelected(tester, 9, wide: wide), isFalse);
      expect(
        tester.widget<SegmentedButton<DifficultyOption>>(_key('setup-difficulty')).selected,
        {DifficultyOption.hard},
      );
      expect(tester.widget<Text>(_key('setup-count-value')).data, '50');
      expect(fieldText(tester, 'setup-player-0'), 'Maya');
      expect(fieldText(tester, 'setup-player-1'), 'Player 2');
      expect(fieldText(tester, 'setup-player-2'), 'Player 1');
    }

    testWidgets('phone → tablet → phone keeps every choice and typed name', (tester) async {
      final vm = await _pump(tester, query: '?mode=pass');

      // Pick and type on the phone layout.
      await _tap(tester, _key('setup-category-22'));
      await _tap(tester, find.text('Hard'));
      await tester.ensureVisible(_key('setup-count-slider'));
      await tester.drag(_key('setup-count-slider'), const Offset(1000, 0)); // to the end
      await tester.pumpAndSettle();
      await tester.ensureVisible(_key('setup-player-0'));
      await tester.enterText(_key('setup-player-0'), 'Maya');
      await tester.pumpAndSettle();
      await _tap(tester, _key('setup-add-player'));
      expectKept(tester, wide: false);

      await rotate(tester, _tablet);
      expectKept(tester, wide: true);

      await rotate(tester, _phone);
      expectKept(tester, wide: false);

      // Still pass-and-play with the same 3 players.
      expect(vm.mode, GameMode.passAndPlay);
      expect(vm.players.map((p) => p.name), ['Maya', 'Player 2', 'Player 1']);
    });

    testWidgets('a name typed on the tablet survives rotating to the phone', (tester) async {
      await _pump(tester, size: _tablet, query: '?mode=pass');

      await tester.ensureVisible(_key('setup-player-1'));
      await tester.enterText(_key('setup-player-1'), 'Omar');
      await tester.pumpAndSettle();

      await rotate(tester, _phone);

      expect(fieldText(tester, 'setup-player-1'), 'Omar');
    });
  });

  group('validation and Start', () {
    bool startEnabled(WidgetTester tester) =>
        tester.widget<ButtonStyleButton>(_key('setup-start')).enabled;

    testWidgets('a repeated name shows an error and disables Start', (tester) async {
      await _pump(tester, query: '?mode=pass');
      expect(startEnabled(tester), isTrue);

      await tester.ensureVisible(_key('setup-player-1'));
      await tester.enterText(_key('setup-player-0'), 'Sara');
      await tester.enterText(_key('setup-player-1'), 'sara ');
      await tester.pumpAndSettle();

      expect(find.text('Each player needs a different name'), findsOneWidget);
      expect(startEnabled(tester), isFalse);

      await tester.enterText(_key('setup-player-1'), 'Omar');
      await tester.pumpAndSettle();

      expect(find.text('Each player needs a different name'), findsNothing);
      expect(startEnabled(tester), isTrue);
    });

    testWidgets('an empty name shows an error and disables Start', (tester) async {
      await _pump(tester, query: '?mode=pass');

      await tester.ensureVisible(_key('setup-player-0'));
      await tester.enterText(_key('setup-player-0'), '  ');
      await tester.pumpAndSettle();

      expect(find.text('Enter a name'), findsOneWidget);
      expect(startEnabled(tester), isFalse);
    });

    testWidgets('Add player up to 4, Remove down to 2', (tester) async {
      final vm = await _pump(tester, query: '?mode=pass');

      // Two players: they can't be removed.
      expect(
        tester.widget<IconButton>(_key('setup-remove-player-0')).onPressed,
        isNull,
      );

      await _tap(tester, _key('setup-add-player'));
      await _tap(tester, _key('setup-add-player'));
      expect(vm.players, hasLength(4));
      expect(tester.widget<ButtonStyleButton>(_key('setup-add-player')).enabled, isFalse);

      await _tap(tester, _key('setup-remove-player-1'));
      expect(vm.players, hasLength(3));
      expect(_key('setup-player-1'), findsNothing);
      expect(tester.widget<ButtonStyleButton>(_key('setup-add-player')).enabled, isTrue);
    });

    testWidgets('solo Start opens the game with the choices', (tester) async {
      await _pump(tester);

      await _tap(tester, _key('setup-category-17'));
      await _tap(tester, find.text('Easy'));
      await _tap(tester, _key('setup-start'));

      expect(find.text('GAME solo 17 easy 10 Tester'), findsOneWidget);
    });

    testWidgets('pass-and-play Start on a tablet sends the players in order', (tester) async {
      await _pump(tester, size: _tablet, query: '?mode=pass');

      await tester.ensureVisible(_key('setup-player-1'));
      await tester.enterText(_key('setup-player-0'), 'Maya ');
      await tester.enterText(_key('setup-player-1'), 'Omar');
      await tester.pumpAndSettle();
      await _tap(tester, _key('setup-start'));

      expect(find.text('GAME passAndPlay null null 10 Maya,Omar'), findsOneWidget);
    });
  });

  group('voice commands', () {
    /// Taps the mic; the fake voice service "hears" [heard].
    Future<void> say(WidgetTester tester, FakeVoiceService voice, String? heard) async {
      voice.nextHeard = heard;
      await tester.tap(_key('setup-voice'));
      await tester.pumpAndSettle();
    }

    testWidgets('"twenty questions" and "hard" change the screen', (tester) async {
      final voice = FakeVoiceService();
      final vm = await _pump(tester, voice: voice);

      await say(tester, voice, 'twenty questions');
      expect(find.text('20'), findsWidgets);
      expect(find.text('20 questions'), findsOneWidget, reason: 'the answer is shown');

      await say(tester, voice, 'hard');
      expect(vm.difficulty, DifficultyOption.hard);
    });

    testWidgets('"start" opens the game with the spoken choices', (tester) async {
      final voice = FakeVoiceService();
      await _pump(tester, voice: voice);

      await say(tester, voice, 'fifteen easy questions and start');

      expect(find.text('GAME solo null easy 15 Tester'), findsOneWidget);
    });

    testWidgets('"start" with a repeated name stays on Setup and says why', (tester) async {
      final voice = FakeVoiceService();
      final vm = await _pump(tester, voice: voice, query: '?mode=pass');
      vm.setPlayerName(vm.players.last.id, 'player 1');
      await tester.pumpAndSettle();

      await say(tester, voice, 'start');

      expect(find.textContaining("Can't start yet"), findsOneWidget);
      expect(find.textContaining('GAME'), findsNothing);
    });

    testWidgets('nothing heard, or not a command: a hint is shown', (tester) async {
      final voice = FakeVoiceService();
      await _pump(tester, voice: voice);

      await say(tester, voice, null);
      expect(find.textContaining("Didn't catch that"), findsOneWidget);

      await say(tester, voice, 'banana');
      expect(find.textContaining(SetupVoiceButton.hint), findsOneWidget);
    });
  });
}

/// A trivia repository whose categories can't be loaded.
class _OfflineTrivia extends FakeTriviaRepository {
  @override
  Future<List<Category>> getCategories() async => throw Exception('offline');
}
