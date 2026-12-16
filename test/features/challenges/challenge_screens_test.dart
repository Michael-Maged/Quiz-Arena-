import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/auth_repository.dart';
import 'package:quiz_arena/core/contracts/models/challenge.dart';
import 'package:quiz_arena/core/contracts/models/enums.dart';
import 'package:quiz_arena/core/contracts/models/game_config.dart';
import 'package:quiz_arena/core/contracts/models/player_profile.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/core/contracts/trivia_repository.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/challenges/repositories/friend_challenge_repository.dart';
import 'package:quiz_arena/features/challenges/view_models/challenges_view_model.dart';
import 'package:quiz_arena/features/challenges/views/challenge_detail_screen.dart';
import 'package:quiz_arena/features/challenges/views/challenges_tab.dart';
import 'package:quiz_arena/features/challenges/views/new_challenge_screen.dart';

void main() {
  testWidgets('sends a selected friend the exact chosen challenge questions', (
    tester,
  ) async {
    final support = _ChallengeWidgetSupport();
    GameConfig? playedConfig;
    final router = GoRouter(
      initialLocation: Routes.challengeNew,
      routes: [
        GoRoute(
          path: Routes.challengeNew,
          builder: (_, _) => const NewChallengeScreen(),
        ),
        GoRoute(
          path: '${Routes.challenge}/:id',
          builder: (_, state) =>
              ChallengeDetailScreen(challengeId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: Routes.game,
          builder: (_, state) {
            playedConfig = state.extra as GameConfig;
            return const Scaffold(body: Text('Challenge game'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await support.pump(tester, router, theme: AppTheme.light);

    expect(find.byType(NewChallengeScreen), findsOneWidget);
    expect(find.text('Search by nickname'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('challenge-friend-search')),
      'ma',
    );
    await tester.pumpAndSettle();
    expect(find.text('Maya'), findsOneWidget);
    expect(find.text('Omar'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('challenge-friend-maya')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('challenge-category')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('challenge-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science & Nature'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hard'));
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('send-challenge')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('send-challenge')));
    await tester.pumpAndSettle();

    final sent = support.repository.sent.single;
    expect(find.byType(ChallengeDetailScreen), findsOneWidget);
    expect(find.text('Challenge with Maya'), findsOneWidget);
    expect(find.text('15 questions'), findsOneWidget);
    expect(sent.questions, hasLength(15));
    expect(
      sent.questions.every((question) => question.categoryId == 17),
      isTrue,
    );
    expect(
      sent.questions.every(
        (question) => question.difficulty == Difficulty.hard,
      ),
      isTrue,
    );
    expect(sent.status, ChallengeStatus.waitingForSender);

    await tester.tap(find.byKey(const ValueKey('play-challenge')));
    await tester.pumpAndSettle();
    expect(find.text('Challenge game'), findsOneWidget);
    expect(playedConfig?.mode, GameMode.challenge);
    expect(playedConfig?.challengeId, sent.id);
    expect(playedConfig?.questionCount, 15);
    expect(playedConfig?.presetQuestions, same(sent.questions));
  });

  testWidgets(
    'challenges tab shows received and sent data from the repository',
    (tester) async {
      final support = _ChallengeWidgetSupport();
      support.repository.received.add(
        _challenge(
          id: 'received-1',
          fromUid: 'maya',
          fromNickname: 'Maya',
          toUid: 'fake-uid',
          toNickname: 'Tester',
          status: ChallengeStatus.pending,
          fromScore: 8,
        ),
      );
      support.repository.received.add(
        _challenge(
          id: 'received-completed',
          fromUid: 'lina',
          fromNickname: 'Lina',
          toUid: 'fake-uid',
          toNickname: 'Tester',
          status: ChallengeStatus.completed,
          fromScore: 10,
          fromTimeMs: 6000,
          toScore: 11,
          toTimeMs: 7000,
        ),
      );
      support.repository.sent.add(
        _challenge(
          id: 'sent-1',
          fromUid: 'fake-uid',
          fromNickname: 'Tester',
          toUid: 'omar',
          toNickname: 'Omar',
          status: ChallengeStatus.waitingForSender,
        ),
      );
      final router = GoRouter(
        initialLocation: '/challenges',
        routes: [
          GoRoute(
            path: '/challenges',
            builder: (_, _) => const Scaffold(body: ChallengesTab()),
          ),
          GoRoute(
            path: '${Routes.challenge}/:id',
            builder: (_, state) =>
                ChallengeDetailScreen(challengeId: state.pathParameters['id']!),
          ),
        ],
      );
      addTearDown(router.dispose);

      await support.pump(tester, router, theme: AppTheme.dark);

      expect(find.text('Maya challenged you'), findsOneWidget);
      expect(find.text('Score to beat: 8'), findsOneWidget);
      expect(find.text('You: 11  |  Lina: 10'), findsOneWidget);
      expect(find.text('You won'), findsOneWidget);
      expect(find.text('View'), findsOneWidget);
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(find.byType(ChallengeDetailScreen), findsOneWidget);
      expect(find.text('You: 11  |  Lina: 10'), findsOneWidget);
      expect(find.text('You won'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sent'));
      await tester.pumpAndSettle();
      expect(find.text('Challenge with Omar'), findsOneWidget);
      expect(find.text('Waiting for your first attempt'), findsOneWidget);
    },
  );
}

Challenge _challenge({
  required String id,
  required String fromUid,
  required String fromNickname,
  required String toUid,
  required String toNickname,
  required ChallengeStatus status,
  int? fromScore,
  int? fromTimeMs,
  int? toScore,
  int? toTimeMs,
}) => Challenge(
  id: id,
  fromUid: fromUid,
  fromNickname: fromNickname,
  toUid: toUid,
  toNickname: toNickname,
  questions: [
    for (var index = 0; index < 5; index++)
      Question(
        id: 'question',
        text: 'Question?',
        correctAnswer: 'Right',
        incorrectAnswers: ['Wrong A', 'Wrong B', 'Wrong C'],
      ),
  ],
  status: status,
  fromScore: fromScore,
  fromTimeMs: fromTimeMs,
  toScore: toScore,
  toTimeMs: toTimeMs,
  createdAt: DateTime.utc(2026, 12, 16),
);

class _ChallengeWidgetSupport {
  final repository = _MemoryFriendChallengeRepository();
  final auth = FakeAuthRepository();
  final trivia = FakeTriviaRepository();

  List<SingleChildWidget> get providers => [
    Provider<AuthRepository>.value(value: auth),
    Provider<TriviaRepository>.value(value: trivia),
    Provider<FriendChallengeRepository>.value(value: repository),
    ChangeNotifierProvider(
      create: (_) => ChallengesViewModel(
        challenges: repository,
        trivia: trivia,
        auth: auth,
      ),
    ),
  ];

  Future<void> pump(
    WidgetTester tester,
    GoRouter router, {
    required ThemeData theme,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp.router(theme: theme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }
}

class _MemoryFriendChallengeRepository implements FriendChallengeRepository {
  final players = const [
    PlayerProfile(uid: 'maya', nickname: 'Maya'),
    PlayerProfile(uid: 'omar', nickname: 'Omar'),
  ];
  final sent = <Challenge>[];
  final received = <Challenge>[];
  int _nextId = 0;

  @override
  Future<List<PlayerProfile>> searchPlayers({
    required String nicknamePrefix,
    required String excludingUid,
  }) async => [
    for (final player in players)
      if (player.uid != excludingUid &&
          player.nickname.toLowerCase().startsWith(
            nicknamePrefix.toLowerCase(),
          ))
        player,
  ];

  @override
  Future<Challenge> createChallenge({
    required PlayerProfile fromPlayer,
    required PlayerProfile toPlayer,
    required List<Question> questions,
  }) async {
    final challenge = Challenge(
      id: 'challenge-${_nextId++}',
      fromUid: fromPlayer.uid,
      fromNickname: fromPlayer.nickname,
      toUid: toPlayer.uid,
      toNickname: toPlayer.nickname,
      questions: List.unmodifiable(questions),
      status: ChallengeStatus.waitingForSender,
      createdAt: DateTime.utc(2026, 12, 16),
    );
    sent.add(challenge);
    return challenge;
  }

  @override
  Future<Challenge?> getChallenge(String id) async {
    for (final challenge in [...sent, ...received]) {
      if (challenge.id == id) return challenge;
    }
    return null;
  }

  @override
  Future<List<Challenge>> getReceivedChallenges(String playerUid) async =>
      List.unmodifiable(received);

  @override
  Future<List<Challenge>> getSentChallenges(String playerUid) async =>
      List.unmodifiable(sent);
}
