import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/database/table_definition.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_match_history_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/history/repositories/match_history_repository_impl.dart';
import 'package:quiz_arena/features/history/view_models/history_view_model.dart';
import 'package:quiz_arena/features/history/views/history_tab.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Copies of Part 2's and Part 3's tables (from their plans), until theirs are merged.
const _categories = TableDefinition(
  name: 'categories',
  createStatements: [
    'CREATE TABLE IF NOT EXISTS categories (id INTEGER PRIMARY KEY, name TEXT NOT NULL, '
        'fetched_at INTEGER NOT NULL)',
  ],
);

const _matchTables = TableDefinition(
  name: 'matches',
  createStatements: [
    '''
    CREATE TABLE IF NOT EXISTS matches (
      id TEXT PRIMARY KEY, player_uid TEXT, mode TEXT NOT NULL, category_id INTEGER,
      difficulty TEXT, question_count INTEGER NOT NULL, challenge_id TEXT, pack_id TEXT,
      started_at INTEGER NOT NULL, finished_at INTEGER NOT NULL)
    ''',
    'CREATE INDEX IF NOT EXISTS idx_matches_player_time ON matches(player_uid, finished_at DESC)',
    '''
    CREATE TABLE IF NOT EXISTS match_answers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      match_id TEXT NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
      player_name TEXT NOT NULL, question_order INTEGER NOT NULL, question_text TEXT NOT NULL,
      correct_answer TEXT NOT NULL, chosen_answer TEXT, is_correct INTEGER NOT NULL,
      time_taken_ms INTEGER NOT NULL, points INTEGER NOT NULL)
    ''',
    'CREATE INDEX IF NOT EXISTS idx_answers_match ON match_answers(match_id)',
  ],
);

const _me = 'fake-uid';

Future<void> _addMatch(
  AppDatabase appDb, {
  required String id,
  required DateTime finishedAt,
  required List<bool> answers,
  String uid = _me,
  String mode = 'solo',
  int? categoryId = 9,
  int pointsEach = 100,
}) =>
    appDb.run((db) async {
      await db.insert('matches', {
        'id': id,
        'player_uid': uid,
        'mode': mode,
        'category_id': categoryId,
        'question_count': answers.length,
        'started_at': finishedAt.millisecondsSinceEpoch - 60000,
        'finished_at': finishedAt.millisecondsSinceEpoch,
      });
      for (var i = 0; i < answers.length; i++) {
        await db.insert('match_answers', {
          'match_id': id,
          'player_name': 'Tester',
          'question_order': i,
          'question_text': 'Q$i',
          'correct_answer': 'A',
          'chosen_answer': answers[i] ? 'A' : 'B',
          'is_correct': answers[i] ? 1 : 0,
          'time_taken_ms': 3000,
          'points': answers[i] ? pointsEach : 0,
        });
      }
    });

AppDatabase _db({bool withMatches = true, bool withCategories = true}) {
  final appDb = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath);
  if (withCategories) appDb.registerTables(_categories);
  if (withMatches) appDb.registerTables(_matchTables);
  return appDb;
}

void main() {
  setUpAll(sqfliteFfiInit);

  group('MatchHistoryRepositoryImpl', () {
    late AppDatabase appDb;
    late MatchHistoryRepositoryImpl repo;

    setUp(() {
      appDb = _db();
      repo = MatchHistoryRepositoryImpl(appDb);
    });

    tearDown(() => appDb.close());

    test('recent matches: newest first, score and correct answers summed', () async {
      await _addMatch(appDb, id: 'old', finishedAt: DateTime(2026, 12, 1), answers: [true, false]);
      await _addMatch(appDb, id: 'new', finishedAt: DateTime(2026, 12, 3), answers: [true, true, true]);

      final matches = await repo.recentMatches(playerUid: _me);

      expect(matches.map((m) => m.matchId), ['new', 'old']);
      expect(matches.first.score, 300);
      expect(matches.first.correctCount, 3);
      expect(matches.last.accuracy, 0.5);
      expect(matches.first.mode, GameMode.solo);
    });

    test('only the player\'s matches, without pass-and-play, limited', () async {
      await _addMatch(appDb, id: 'mine', finishedAt: DateTime(2026, 12, 1), answers: [true]);
      await _addMatch(appDb, id: 'other', uid: 'someone', finishedAt: DateTime(2026, 12, 2), answers: [true]);
      await _addMatch(appDb, id: 'pass', mode: 'passAndPlay', finishedAt: DateTime(2026, 12, 3), answers: [true]);
      for (var i = 0; i < 5; i++) {
        await _addMatch(appDb, id: 'd$i', mode: 'daily', finishedAt: DateTime(2026, 11, 20 + i), answers: [true]);
      }

      final all = await repo.recentMatches(playerUid: _me);
      final limited = await repo.recentMatches(playerUid: _me, limit: 2);

      expect(all.map((m) => m.matchId), isNot(contains('other')));
      expect(all.map((m) => m.matchId), isNot(contains('pass')));
      expect(all, hasLength(6));
      expect(limited.map((m) => m.matchId), ['mine', 'd4']);
    });

    test('accuracy by category from a few matches, with category names', () async {
      await appDb.run((db) async {
        await db.insert('categories', {'id': 9, 'name': 'General Knowledge', 'fetched_at': 0});
        await db.insert('categories', {'id': 17, 'name': 'Science & Nature', 'fetched_at': 0});
      });
      await _addMatch(appDb, id: 'a', categoryId: 9, finishedAt: DateTime(2026, 12, 1), answers: [true, true, false, false]);
      await _addMatch(appDb, id: 'b', categoryId: 9, finishedAt: DateTime(2026, 12, 2), answers: [true, true]);
      await _addMatch(appDb, id: 'c', categoryId: 17, finishedAt: DateTime(2026, 12, 3), answers: [true, false]);
      await _addMatch(appDb, id: 'd', categoryId: null, finishedAt: DateTime(2026, 12, 4), answers: [false]);

      final stats = await repo.accuracyByCategory(playerUid: _me);

      final general = stats.firstWhere((s) => s.categoryId == 9);
      expect(general.categoryName, 'General Knowledge');
      expect(general.correct, 4);
      expect(general.total, 6);
      expect(stats.firstWhere((s) => s.categoryId == 17).accuracy, 0.5);
      expect(stats.firstWhere((s) => s.categoryId == null).categoryName, 'Mixed');
      expect(stats.first.categoryId, 9, reason: 'most played first');
    });

    test('played days are local calendar days, pass-and-play included', () async {
      await _addMatch(appDb, id: 'a', finishedAt: DateTime(2026, 12, 1, 9), answers: [true]);
      await _addMatch(appDb, id: 'b', finishedAt: DateTime(2026, 12, 1, 22), answers: [true]);
      await _addMatch(appDb, id: 'c', mode: 'passAndPlay', finishedAt: DateTime(2026, 12, 3, 12), answers: [true]);

      final days = await repo.playedDays(playerUid: _me);

      expect(days, {DateTime(2026, 12, 1), DateTime(2026, 12, 3)});
    });

    test('category names fall back when Part 2\'s table is missing', () async {
      final noCategories = _db(withCategories: false);
      await _addMatch(noCategories, id: 'a', finishedAt: DateTime(2026, 12, 1), answers: [true]);

      final stats = await MatchHistoryRepositoryImpl(noCategories).accuracyByCategory(playerUid: _me);

      expect(stats.single.categoryName, 'Category 9');
      await noCategories.close();
    });

    test('everything is empty until Part 3\'s tables exist', () async {
      final empty = _db(withMatches: false);
      final emptyRepo = MatchHistoryRepositoryImpl(empty);

      expect(await emptyRepo.recentMatches(playerUid: _me), isEmpty);
      expect(await emptyRepo.accuracyByCategory(playerUid: _me), isEmpty);
      expect(await emptyRepo.playedDays(playerUid: _me), isEmpty);
      await empty.close();
    });
  });

  group('HistoryViewModel', () {
    test('trend is the last 10 matches, oldest first', () async {
      final now = DateTime(2026, 12, 4);
      final vm = HistoryViewModel(
        repository: FakeMatchHistoryRepository(now: now),
        auth: FakeAuthRepository(),
      );

      await vm.load();

      expect(vm.matches.first.finishedAt, now);
      expect(vm.trend.last.finishedAt, now);
      expect(vm.trend.length, lessThanOrEqualTo(HistoryViewModel.trendLength));
      expect(vm.categoryName(9), 'General Knowledge');
      expect(vm.categoryName(99), 'Category 99');
    });

    test('nobody signed in → nothing to show', () async {
      final auth = FakeAuthRepository();
      await auth.signOut();
      final vm = HistoryViewModel(repository: FakeMatchHistoryRepository(), auth: auth);

      await vm.load();

      expect(vm.hasPlayer, isFalse);
      expect(vm.matches, isEmpty);
    });
  });

  group('HistoryTab', () {
    Future<void> pumpTab(WidgetTester tester, ThemeData theme, {Size size = const Size(400, 800)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Scaffold(body: HistoryTab())),
          GoRoute(
            path: Routes.results,
            builder: (_, state) => Scaffold(body: Text('Results for ${state.extra}')),
          ),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => HistoryViewModel(
            repository: FakeMatchHistoryRepository(now: DateTime(2026, 12, 4)),
            auth: FakeAuthRepository(),
          ),
          child: MaterialApp.router(theme: theme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
      testWidgets('both charts and the matches render ($name theme)', (tester) async {
        await pumpTab(tester, theme);

        expect(find.byType(BarChart), findsOneWidget);
        expect(find.byType(LineChart), findsOneWidget);
        expect(find.text('Accuracy by category'), findsOneWidget);
        await tester.scrollUntilVisible(find.byKey(const ValueKey('history-fake-match-0')), 300);
        expect(find.textContaining('Solo · General Knowledge'), findsWidgets);
      });
    }

    testWidgets('tablet width puts the charts side by side', (tester) async {
      await pumpTab(tester, AppTheme.light, size: const Size(1000, 800));

      final bar = tester.getTopLeft(find.byType(BarChart));
      final line = tester.getTopLeft(find.byType(LineChart));
      expect(line.dx, greaterThan(bar.dx));
      expect(line.dy, closeTo(bar.dy, 1));
    });

    testWidgets('tapping a match opens its results', (tester) async {
      await pumpTab(tester, AppTheme.light);
      final tile = find.byKey(const ValueKey('history-fake-match-0'));
      await tester.scrollUntilVisible(tile, 300);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.text('Results for fake-match-0'), findsOneWidget);
    });
  });
}
