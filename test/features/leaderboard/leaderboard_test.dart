import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/medal_colors.dart';
import 'package:quiz_arena/features/leaderboard/data_sources/firestore_leaderboard.dart';
import 'package:quiz_arena/features/leaderboard/repositories/leaderboard_repository.dart';
import 'package:quiz_arena/features/leaderboard/view_models/leaderboard_view_model.dart';
import 'package:quiz_arena/features/leaderboard/views/leaderboard_tab.dart';

/// FakeAuthRepository is signed in as uid `fake-uid`, nickname `Tester`.
const _me = 'fake-uid';

LeaderboardEntry _entry(String uid, int score) =>
    LeaderboardEntry(uid: uid, nickname: uid == _me ? 'Tester' : 'Player $uid', score: score);

/// In-memory boards: scope → entries.
class _MemoryLeaderboard implements LeaderboardRepository {
  _MemoryLeaderboard({List<LeaderboardEntry> global = const [], List<LeaderboardEntry> weekly = const []})
      : boards = {LeaderboardScope.global: global, LeaderboardScope.weekly: weekly};

  final Map<LeaderboardScope, List<LeaderboardEntry>> boards;
  final requestedWeeks = <String>[];
  bool fail = false;

  List<LeaderboardEntry> _sorted(LeaderboardScope scope) =>
      [...boards[scope]!]..sort((a, b) => b.score.compareTo(a.score));

  @override
  Future<List<LeaderboardEntry>> top({
    required LeaderboardScope scope,
    required String weekId,
    int limit = 50,
  }) async {
    if (fail) throw Exception('offline');
    requestedWeeks.add(weekId);
    return _sorted(scope).take(limit).toList();
  }

  @override
  Future<RankedEntry?> rankOf({
    required LeaderboardScope scope,
    required String weekId,
    required String uid,
  }) async {
    final sorted = _sorted(scope);
    final i = sorted.indexWhere((e) => e.uid == uid);
    return i < 0 ? null : RankedEntry(rank: i + 1, entry: sorted[i]);
  }
}

LeaderboardViewModel _vm(LeaderboardRepository repo, {AuthRepository? auth}) =>
    LeaderboardViewModel(
      repository: repo,
      auth: auth ?? FakeAuthRepository(),
      clock: () => DateTime(2026, 12, 4),
    );

void main() {
  group('FirestoreLeaderboardRepository', () {
    late FakeFirebaseFirestore firestore;
    late FirestoreLeaderboardRepository repo;

    Future<void> addGlobal(String uid, int total) => firestore
        .collection('leaderboards')
        .doc('global')
        .collection('entries')
        .doc(uid)
        .set({'nickname': 'N$uid', 'totalScore': total, 'gamesPlayed': 1});

    setUp(() {
      firestore = FakeFirebaseFirestore();
      repo = FirestoreLeaderboardRepository(firestore);
    });

    test('top returns the best players first, limited', () async {
      for (var i = 1; i <= 5; i++) {
        await addGlobal('u$i', i * 100);
      }

      final top = await repo.top(scope: LeaderboardScope.global, weekId: '2026-W49', limit: 3);

      expect(top.map((e) => e.score), [500, 400, 300]);
      expect(top.first.nickname, 'Nu5');
    });

    test('weekly reads bestScore from that week only', () async {
      Future<void> addWeekly(String week, String uid, int best) => firestore
          .collection('leaderboards')
          .doc('weekly_$week')
          .collection('entries')
          .doc(uid)
          .set({'nickname': uid, 'bestScore': best});
      await addWeekly('2026-W49', 'a', 300);
      await addWeekly('2026-W48', 'b', 900);

      final top = await repo.top(scope: LeaderboardScope.weekly, weekId: '2026-W49');

      expect(top.map((e) => e.uid), ['a']);
      expect(top.single.score, 300);
    });

    test('rankOf counts the players with a higher score', () async {
      await addGlobal('a', 900);
      await addGlobal('b', 700);
      await addGlobal('me', 500);
      await addGlobal('c', 100);

      final mine = await repo.rankOf(scope: LeaderboardScope.global, weekId: 'x', uid: 'me');

      expect(mine!.rank, 3);
      expect(mine.entry.score, 500);
      expect(await repo.rankOf(scope: LeaderboardScope.global, weekId: 'x', uid: 'nobody'), isNull);
    });
  });

  group('LeaderboardViewModel', () {
    test('highlights the own row when in the top 50', () async {
      final vm = _vm(_MemoryLeaderboard(global: [_entry('a', 900), _entry(_me, 500), _entry('b', 100)]));

      await vm.load();

      expect(vm.rows.map((r) => r.rank), [1, 2, 3]);
      expect(vm.rows.where((r) => r.isMe).single.entry.uid, _me);
      expect(vm.pinnedMe, isNull);
    });

    test('pins the own row at the bottom when outside the top 50', () async {
      final others = [for (var i = 0; i < 60; i++) _entry('p$i', 1000 + i)];
      final vm = _vm(_MemoryLeaderboard(global: [...others, _entry(_me, 10)]));

      await vm.load();

      expect(vm.rows, hasLength(LeaderboardViewModel.topCount));
      expect(vm.rows.any((r) => r.isMe), isFalse);
      expect(vm.pinnedMe!.rank, 61);
      expect(vm.pinnedMe!.isMe, isTrue);
    });

    test('no pinned row when the player has no score yet', () async {
      final vm = _vm(_MemoryLeaderboard(global: [_entry('a', 900)]));

      await vm.load();

      expect(vm.pinnedMe, isNull);
    });

    test('switching to This week loads the weekly board for the current ISO week', () async {
      final repo = _MemoryLeaderboard(
        global: [_entry('a', 900)],
        weekly: [_entry('w', 300), _entry(_me, 250)],
      );
      final vm = _vm(repo);
      await vm.load();

      await vm.setScope(LeaderboardScope.weekly);

      expect(vm.scope, LeaderboardScope.weekly);
      expect(vm.rows.map((r) => r.entry.uid), ['w', _me]);
      expect(repo.requestedWeeks.last, '2026-W49');
    });

    test('a failed load keeps an error to show', () async {
      final repo = _MemoryLeaderboard()..fail = true;
      final vm = _vm(repo);

      await vm.load();

      expect(vm.error, isNotNull);
      expect(vm.isLoading, isFalse);
    });
  });

  group('MedalColors', () {
    test('gold, silver and bronze for ranks 1 to 3, nothing after', () {
      const m = MedalColors.light;
      expect([for (var r = 1; r <= 4; r++) m.forRank(r)], [m.gold, m.silver, m.bronze, null]);
    });

    test('both app themes carry their own medal colours', () {
      expect(AppTheme.light.extension<MedalColors>(), MedalColors.light);
      expect(AppTheme.dark.extension<MedalColors>(), MedalColors.dark);
    });
  });

  group('LeaderboardTab', () {
    Future<LeaderboardViewModel> pumpTab(WidgetTester tester, ThemeData theme, LeaderboardRepository repo) async {
      final vm = _vm(repo);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(theme: theme, home: const Scaffold(body: LeaderboardTab())),
        ),
      );
      await tester.pumpAndSettle();
      return vm;
    }

    for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
      testWidgets('shows the rows and highlights the player ($name theme)', (tester) async {
        await pumpTab(tester, theme, _MemoryLeaderboard(global: [_entry('a', 900), _entry(_me, 500)]));

        expect(find.text('Player a'), findsOneWidget);
        expect(find.text('Tester (you)'), findsOneWidget);
        final mine = tester.widget<ListTile>(find.byKey(const ValueKey('leaderboard-row-$_me')));
        expect(mine.tileColor, theme.colorScheme.primaryContainer);
      });
    }

    for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
      testWidgets('the top three get the theme\'s medal colours ($name theme)', (tester) async {
        await pumpTab(
          tester,
          theme,
          _MemoryLeaderboard(
            global: [_entry('a', 900), _entry('b', 800), _entry('c', 700), _entry('d', 600)],
          ),
        );

        final medals = theme.extension<MedalColors>()!;
        Color? avatarOf(String uid) => tester
            .widget<CircleAvatar>(find.descendant(
              of: find.byKey(ValueKey('leaderboard-row-$uid')),
              matching: find.byType(CircleAvatar),
            ))
            .backgroundColor;

        expect(avatarOf('a'), medals.gold);
        expect(avatarOf('b'), medals.silver);
        expect(avatarOf('c'), medals.bronze);
        expect(avatarOf('d'), theme.colorScheme.surfaceContainerHighest);

        // The rank number is readable on the medal: it uses onMedal, not the
        // text theme's own colour (which is light in the dark theme).
        Color? rankColour(String rank) => tester.renderObject<RenderParagraph>(find.text(rank)).text.style?.color;
        expect(rankColour('1'), medals.onMedal);
        expect(rankColour('4'), theme.colorScheme.onSurfaceVariant);
      });
    }

    testWidgets('the toggle switches to This week', (tester) async {
      await pumpTab(
        tester,
        AppTheme.light,
        _MemoryLeaderboard(global: [_entry('a', 900)], weekly: [_entry('w', 300)]),
      );

      await tester.tap(find.text('This week'));
      await tester.pumpAndSettle();

      expect(find.text('Player w'), findsOneWidget);
      expect(find.text('Player a'), findsNothing);
    });

    testWidgets('own row is pinned below the list when outside the top 50', (tester) async {
      final others = [for (var i = 0; i < 55; i++) _entry('p$i', 1000 + i)];
      await pumpTab(tester, AppTheme.light, _MemoryLeaderboard(global: [...others, _entry(_me, 5)]));

      expect(find.byKey(const ValueKey('leaderboard-row-$_me-pinned')), findsOneWidget);
      expect(find.text('56'), findsOneWidget);
    });

    testWidgets('empty board shows a message', (tester) async {
      await pumpTab(tester, AppTheme.dark, _MemoryLeaderboard());

      expect(find.textContaining('No scores yet'), findsOneWidget);
    });
  });
}
