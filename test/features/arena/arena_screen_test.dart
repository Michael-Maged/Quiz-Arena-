import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_voice_service.dart';
import 'package:quiz_arena/core/fakes/fake_match_history_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/arena/views/arena_screen.dart';
import 'package:quiz_arena/features/challenges/repositories/friend_challenge_repository.dart';
import 'package:quiz_arena/features/challenges/view_models/challenges_view_model.dart';
import 'package:quiz_arena/features/challenges/views/challenges_tab.dart';
import 'package:quiz_arena/features/history/view_models/history_view_model.dart';
import 'package:quiz_arena/features/history/views/history_tab.dart';
import 'package:quiz_arena/features/leaderboard/repositories/leaderboard_repository.dart';
import 'package:quiz_arena/features/leaderboard/view_models/leaderboard_view_model.dart';
import 'package:quiz_arena/features/leaderboard/views/leaderboard_tab.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/theme/theme_view_model.dart';
import 'package:quiz_arena/core/voice/voice_command_button.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/profile/repositories/profile_repository.dart';
import 'package:quiz_arena/features/profile/view_models/profile_view_model.dart';
import 'package:quiz_arena/features/profile/views/profile_tab.dart';

/// Keeps avatars in memory, so the profile tab needs no database here.
class _MemoryProfileRepository implements ProfileRepository {
  final _avatars = <String, String>{};

  @override
  Future<String?> avatar(String uid) async => _avatars[uid];

  @override
  Future<void> setAvatar(PlayerProfile player, String avatar) async =>
      _avatars[player.uid] = avatar;
}

class _ArenaChallengeRepository implements FriendChallengeRepository {
  final List<Question> _questions = [
    for (var index = 0; index < 5; index++)
      Question(
        id: 'q-$index',
        text: 'Question $index?',
        correctAnswer: 'Right',
        incorrectAnswers: ['Wrong A', 'Wrong B', 'Wrong C'],
      ),
  ];

  @override
  Future<List<PlayerProfile>> searchPlayers({
    required String nicknamePrefix,
    required String excludingUid,
  }) async => const [];

  @override
  Future<Challenge> createChallenge({
    required PlayerProfile fromPlayer,
    required PlayerProfile toPlayer,
    required List<Question> questions,
  }) async => throw UnimplementedError();

  @override
  Future<Challenge?> getChallenge(String id) async => null;

  @override
  Future<List<Challenge>> getReceivedChallenges(String playerUid) async => [
    Challenge(
      id: 'received',
      fromUid: 'maya',
      fromNickname: 'Maya',
      toUid: 'fake-uid',
      toNickname: 'Tester',
      questions: _questions,
      status: ChallengeStatus.pending,
      fromScore: 8,
      createdAt: DateTime.utc(2026, 12, 16),
    ),
  ];

  @override
  Future<List<Challenge>> getSentChallenges(String playerUid) async => [
    Challenge(
      id: 'sent',
      fromUid: 'fake-uid',
      fromNickname: 'Tester',
      toUid: 'lina',
      toNickname: 'Lina',
      questions: _questions,
      status: ChallengeStatus.waitingForSender,
      createdAt: DateTime.utc(2026, 12, 15),
    ),
  ];
}

const _phone = Size(400, 800);
const _tablet = Size(1100, 800);

Future<GoRouter> _pumpArena(
  WidgetTester tester, {
  String location = Routes.arena,
  Size size = _phone,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final auth = FakeAuthRepository();
  final challenges = _ArenaChallengeRepository();
  final voiceSettings = VoiceSettings();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: Routes.arena,
        builder: (_, state) => ArenaScreen(
          initialTab: ArenaTab.parse(state.uri.queryParameters['tab']),
        ),
      ),
      GoRoute(path: Routes.home, builder: (_, _) => const Text('Home page')),
    ],
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        // Part 1's mic button in the app bar.
        Provider<VoiceService>.value(value: FakeVoiceService()),
        Provider<VoiceSettings>.value(value: voiceSettings),
        ChangeNotifierProvider(
          create: (_) => LeaderboardViewModel(
            repository: const EmptyLeaderboardRepository(),
            auth: auth,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ChallengesViewModel(
            challenges: challenges,
            trivia: FakeTriviaRepository(),
            auth: auth,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => HistoryViewModel(
            repository: FakeMatchHistoryRepository(now: DateTime(2026, 12, 4)),
            auth: auth,
          ),
        ),
        // Part 1's profile tab.
        ChangeNotifierProvider(create: (_) => ThemeViewModel()),
        ChangeNotifierProvider(
          create: (_) => ProfileViewModel(
            auth: auth,
            profile: _MemoryProfileRepository(),
            voice: voiceSettings,
          ),
        ),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.light,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('opens on the Leaderboard tab by default', (tester) async {
    await _pumpArena(tester);

    expect(find.byType(LeaderboardTab), findsOneWidget);
    expect(find.byType(HistoryTab), findsNothing);
  });

  for (final (tab, finder) in [
    ('history', find.byType(HistoryTab)),
    ('challenges', find.byType(ChallengesTab)),
    ('profile', find.byType(ProfileTab)),
  ]) {
    testWidgets('?tab=$tab opens that tab', (tester) async {
      await _pumpArena(tester, location: '${Routes.arena}?tab=$tab');

      expect(finder, findsOneWidget);
    });
  }

  testWidgets('an unknown ?tab= falls back to the leaderboard', (tester) async {
    await _pumpArena(tester, location: '${Routes.arena}?tab=nope');

    expect(find.byType(LeaderboardTab), findsOneWidget);
  });

  testWidgets('phone: TabBar at the top, tapping a tab switches', (
    tester,
  ) async {
    await _pumpArena(tester);

    expect(find.byType(TabBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    await tester.tap(find.text('History & Stats'));
    await tester.pumpAndSettle();

    expect(find.byType(HistoryTab), findsOneWidget);
  });

  testWidgets('Challenges tab shows received and sent challenges', (
    tester,
  ) async {
    await _pumpArena(tester, location: '${Routes.arena}?tab=challenges');

    expect(find.text('Maya challenged you'), findsOneWidget);
    expect(find.text('Score to beat: 8'), findsOneWidget);
    expect(find.text('Play'), findsWidgets);

    await tester.tap(find.text('Sent'));
    await tester.pumpAndSettle();

    expect(find.text('Challenge with Lina'), findsOneWidget);
    expect(find.text('Waiting for your first attempt'), findsOneWidget);
  });

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('tablet: NavigationRail on the side ($name theme)', (
      tester,
    ) async {
      await _pumpArena(tester, size: _tablet, theme: theme);

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileTab), findsOneWidget);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        3,
      );
    });
  }

  testWidgets('rotation keeps the selected tab', (tester) async {
    await _pumpArena(tester, location: '${Routes.arena}?tab=history');

    // Portrait phone → landscape (wide) → back.
    tester.view.physicalSize = const Size(800, 400);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(HistoryTab), findsOneWidget);

    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsOneWidget);
    expect(find.byType(HistoryTab), findsOneWidget);
  });

  testWidgets('opening the screen again with another ?tab= switches to it', (
    tester,
  ) async {
    final router = await _pumpArena(tester);

    router.go('${Routes.arena}?tab=history');
    await tester.pumpAndSettle();

    expect(find.byType(HistoryTab), findsOneWidget);
  });

  for (final (name, size) in [('phone', _phone), ('tablet', _tablet)]) {
    testWidgets('the mic button is in the app bar ($name)', (tester) async {
      await _pumpArena(tester, size: size);

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(VoiceCommandButton),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('the home button leaves the arena', (tester) async {
    await _pumpArena(tester);

    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();

    expect(find.text('Home page'), findsOneWidget);
  });
}
