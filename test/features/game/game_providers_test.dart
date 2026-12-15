import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/app_dependencies.dart';
import 'package:quiz_arena/app/providers.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/game/data_sources/match_tables.dart';
import 'package:quiz_arena/features/game/game_providers.dart';
import 'package:quiz_arena/features/game/repositories/match_repository.dart';
import 'package:quiz_arena/features/history/repositories/match_history_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

AppDependencies _deps() => AppDependencies(
      database: AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath),
    );

void main() {
  setUpAll(sqfliteFfiInit);

  test('gameProviders registers the match tables', () async {
    final deps = _deps();

    gameProviders(deps);

    expect(deps.database.tables, contains(matchTables));
    expect(await deps.database.tableExists('matches'), isTrue);
    expect(await deps.database.tableExists('match_answers'), isTrue);
    await deps.database.close();
  });

  group('built like the app does (buildProviders)', () {
    late AppDependencies deps;

    setUp(() {
      deps = _deps();
      buildProviders(deps);
    });

    tearDown(() => deps.database.close());

    test('matches comes after players and before pending_scores', () {
      final names = [for (final table in deps.database.tables) table.name];

      expect(names, containsAllInOrder(['players', 'matches', 'pending_scores']));
    });

    test('opening the database creates matches and match_answers', () async {
      expect(await deps.database.tableExists('matches'), isTrue);
      expect(await deps.database.tableExists('match_answers'), isTrue);
    });

    test("Part 4's history reads the empty tables without crashing", () async {
      final history = MatchHistoryRepositoryImpl(deps.database);

      expect(await history.recentMatches(playerUid: 'uid-1'), isEmpty);
      expect(await history.playedDays(playerUid: 'uid-1'), isEmpty);
      expect(await history.accuracyByCategory(playerUid: 'uid-1'), isEmpty);
    });
  });

  testWidgets('the app\'s providers give GamePage its match, score and challenge deps',
      (tester) async {
    // Like test/app_smoke_test.dart: Part 4's SyncTriggers start a sync (which opens
    // the database) as soon as the providers are built, so the test lets it settle.
    final deps = _deps();
    late BuildContext context;

    await tester.pumpWidget(
      MultiProvider(
        providers: buildProviders(deps),
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(context.read<MatchRepository>(), isA<MatchRepository>());
    expect(context.read<ScoreSubmitter>(), isA<ScoreSubmitter>());
    expect(context.read<ChallengeRepository>(), isA<ChallengeRepository>());
  });
}
