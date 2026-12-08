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
import 'package:quiz_arena/core/voice/voice_command_button.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/setup/view_models/setup_view_model.dart';
import 'package:quiz_arena/features/setup/views/setup_screen.dart';
import 'package:quiz_arena/features/setup/views/setup_sections.dart';

const _phone = Size(400, 900);
const _tablet = Size(1000, 800);

/// Opens Setup on its own router, with a `/game` page that prints the config it got.
Future<SetupViewModel> _pump(
  WidgetTester tester, {
  Size size = _phone,
  String query = '',
  ThemeData? theme,
  TriviaRepository? trivia,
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
        Provider<VoiceService>.value(value: FakeVoiceService()),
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
      expect(find.byType(VoiceCommandButton), findsOneWidget);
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
}

/// A trivia repository whose categories can't be loaded.
class _OfflineTrivia extends FakeTriviaRepository {
  @override
  Future<List<Category>> getCategories() async => throw Exception('offline');
}
