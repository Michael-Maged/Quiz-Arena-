import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_notification_service.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/fakes/fake_voice_service.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/voice/voice_command_button.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/home/repositories/daily_challenge_repository.dart';
import 'package:quiz_arena/features/home/view_models/home_view_model.dart';
import 'package:quiz_arena/features/home/views/home_cards.dart';
import 'package:quiz_arena/features/home/views/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Played on 1, 2 and 3 December; "today" is 4 December at 9:00.
class _History implements MatchHistoryRepository {
  /// Tests add a day here to act as if a match was finished.
  final days = {DateTime(2026, 12, 1), DateTime(2026, 12, 2), DateTime(2026, 12, 3)};

  @override
  Future<Set<DateTime>> playedDays({required String playerUid}) async => {...days};

  @override
  Future<List<MatchSummary>> recentMatches({required String playerUid, int limit = 50}) async =>
      const [];

  @override
  Future<List<CategoryAccuracy>> accuracyByCategory({required String playerUid}) async =>
      const [];
}

const _phone = Size(400, 900);
const _tablet = Size(1000, 800);
const _guest = PlayerProfile(uid: 'g', nickname: 'Guest_g', isGuest: true);

Future<void> _pump(
  WidgetTester tester, {
  PlayerProfile player = FakeAuthRepository.defaultPlayer,
  Size size = _phone,
  ThemeData? theme,
  VoiceService? voice,
  _History? history,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final vm = HomeViewModel(
    auth: FakeAuthRepository(signedInAs: player),
    history: history ?? _History(),
    daily: DailyChallengeRepository(trivia: FakeTriviaRepository(), preferences: prefs),
    notifications: FakeNotificationService(),
    clock: () => DateTime(2026, 12, 4, 9),
  );

  Widget page(String text) => Scaffold(body: Text(text));
  final router = GoRouter(
    initialLocation: Routes.home,
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(
        path: Routes.setup,
        builder: (_, state) => page('SETUP ${state.uri.queryParameters['mode']}'),
      ),
      GoRoute(
        path: Routes.game,
        builder: (_, state) {
          final config = state.extra! as GameConfig;
          return page('GAME ${config.mode.name} ${config.presetQuestions?.length}');
        },
      ),
      GoRoute(
        path: Routes.arena,
        builder: (_, state) => page('ARENA ${state.uri.queryParameters['tab']}'),
      ),
      GoRoute(path: Routes.challengeNew, builder: (_, _) => page('NEW CHALLENGE')),
      GoRoute(path: Routes.packs, builder: (_, _) => page('PACKS')),
      GoRoute(path: Routes.register, builder: (_, _) => page('REGISTER')),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeViewModel>.value(value: vm),
        // For the mic button in the app bar.
        Provider<VoiceService>.value(value: voice ?? FakeVoiceService()),
        Provider<VoiceSettings>.value(value: VoiceSettings()),
      ],
      child: MaterialApp.router(theme: theme ?? AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

/// Home is a lazy ListView: items far below aren't built until scrolled to.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _scrollTo(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('content', () {
    testWidgets('shows the greeting, the streak and the four modes', (tester) async {
      await _pump(tester);

      expect(find.text('Hi, Tester!'), findsOneWidget);
      expect(find.text('3-day streak'), findsOneWidget);
      expect(find.text('Play a match today to keep it going'), findsOneWidget);
      for (final mode in HomeMode.values) {
        await _scrollTo(tester, find.text(mode.label));
        expect(find.text(mode.label), findsOneWidget);
      }
    });

    testWidgets('members see no guest banner and no locks', (tester) async {
      await _pump(tester);

      expect(find.byType(GuestBanner), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
    });

    testWidgets('renders in the dark theme', (tester) async {
      await _pump(tester, theme: AppTheme.dark);

      final context = tester.element(find.text('Hi, Tester!'));
      expect(Theme.of(context).brightness, Brightness.dark);
    });
  });

  group('layout', () {
    testWidgets('phone: modes in a list, cards stacked', (tester) async {
      await _pump(tester);

      expect(find.byType(GridView), findsNothing);
      final streak = tester.getCenter(find.byType(StreakCard));
      final daily = tester.getCenter(find.byType(DailyChallengeCard));
      expect(streak.dy, lessThan(daily.dy));
    });

    testWidgets('tablet: modes in a grid, cards side by side', (tester) async {
      await _pump(tester, size: _tablet);

      expect(find.byType(GridView), findsOneWidget);
      final streak = tester.getCenter(find.byType(StreakCard));
      final daily = tester.getCenter(find.byType(DailyChallengeCard));
      expect(streak.dx, lessThan(daily.dx));
      expect(streak.dy, closeTo(daily.dy, 1));
    });
  });

  group('navigation', () {
    testWidgets('Solo opens the setup in solo mode', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text('Solo'));
      expect(find.text('SETUP solo'), findsOneWidget);
    });

    testWidgets('Pass & play opens the setup in pass mode', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text('Pass & play'));
      expect(find.text('SETUP pass'), findsOneWidget);
    });

    testWidgets('the daily challenge starts a daily game with 10 questions', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text("Play today's challenge"));
      expect(find.text('GAME daily 10'), findsOneWidget);
    });

    testWidgets('after the daily challenge the card says it is done', (tester) async {
      await _pump(tester);
      await _tap(tester, find.text("Play today's challenge"));

      final router = GoRouter.of(tester.element(find.text('GAME daily 10')));
      router.pop();
      await tester.pumpAndSettle();

      expect(find.text('Done for today. Come back tomorrow!'), findsOneWidget);
      expect(find.text("Play today's challenge"), findsNothing);
    });

    testWidgets('coming back with go(home) after a game reloads the streak', (tester) async {
      final history = _History();
      await _pump(tester, history: history);
      expect(find.text('3-day streak'), findsOneWidget);

      await _tap(tester, find.text('Solo'));
      history.days.add(DateTime(2026, 12, 4)); // a match finished today
      GoRouter.of(tester.element(find.text('SETUP solo'))).go(Routes.home);
      await tester.pumpAndSettle();

      expect(find.text('4-day streak'), findsOneWidget);
      expect(find.text('You played today. See you tomorrow!'), findsOneWidget);
    });

    testWidgets('coming back with pop reloads the streak', (tester) async {
      final history = _History();
      await _pump(tester, history: history);

      await _tap(tester, find.byTooltip('Leaderboards'));
      history.days.add(DateTime(2026, 12, 4));
      GoRouter.of(tester.element(find.text('ARENA leaderboard'))).pop();
      await tester.pumpAndSettle();

      expect(find.text('4-day streak'), findsOneWidget);
    });

    testWidgets('the app bar opens the leaderboard and the profile', (tester) async {
      await _pump(tester);

      await _tap(tester, find.byTooltip('Leaderboards'));
      expect(find.text('ARENA leaderboard'), findsOneWidget);

      GoRouter.of(tester.element(find.text('ARENA leaderboard'))).pop();
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Profile & settings'));
      expect(find.text('ARENA profile'), findsOneWidget);
    });
  });

  group('voice', () {
    testWidgets('the mic button is in the app bar', (tester) async {
      await _pump(tester);

      expect(
        find.descendant(of: find.byType(AppBar), matching: find.byType(VoiceCommandButton)),
        findsOneWidget,
      );
    });

    testWidgets('saying "open the leaderboard please" opens it', (tester) async {
      await _pump(tester, voice: FakeVoiceService()..nextHeard = 'open the leaderboard please');

      await _tap(tester, find.byTooltip('Voice command'));

      expect(find.text('ARENA leaderboard'), findsOneWidget);
    });
  });

  group('guests', () {
    testWidgets('see the banner and a lock on challenges', (tester) async {
      await _pump(tester, player: _guest);

      expect(find.byType(GuestBanner), findsOneWidget);
      await _scrollTo(tester, find.text('Challenge a friend'));
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    });

    testWidgets('a locked challenge explains why and does not open', (tester) async {
      await _pump(tester, player: _guest);

      await _tap(tester, find.text('Challenge a friend'));

      expect(find.text('Create an account to challenge friends'), findsOneWidget);
      expect(find.text('NEW CHALLENGE'), findsNothing);
    });

    testWidgets('the leaderboard is locked too', (tester) async {
      await _pump(tester, player: _guest);

      await _tap(tester, find.byTooltip('Leaderboards'));

      expect(find.text('Create an account to join the leaderboards'), findsOneWidget);
      expect(find.text('ARENA leaderboard'), findsNothing);
    });

    testWidgets('can still play solo', (tester) async {
      await _pump(tester, player: _guest);
      await _tap(tester, find.text('Solo'));
      expect(find.text('SETUP solo'), findsOneWidget);
    });
  });
}
