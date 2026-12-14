import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/fakes/fake_challenge_repository.dart';
import 'package:quiz_arena/core/fakes/fake_score_submitter.dart';
import 'package:quiz_arena/features/game/data_sources/match_tables.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/game/repositories/match_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// What a `GameViewModel` needs to finish a match, for tests: a [MatchRepository]
/// and the score and challenge fakes.
///
/// Not a test file itself (no `_test.dart`): the game tests share it.
class GameTestDeps {
  GameTestDeps._(this.database, this.matches)
      : scores = FakeScoreSubmitter(),
        challenges = FakeChallengeRepository();

  /// For unit tests: a real [MatchRepository] on a fresh in-memory SQLite
  /// database with the match tables, closed when the test ends.
  factory GameTestDeps() {
    sqfliteFfiInit();
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    )..registerTables(matchTables);
    addTearDown(database.close);
    return GameTestDeps._(database, MatchRepository(database));
  }

  /// For widget tests: an [InMemoryMatchRepository] that never opens SQLite.
  ///
  /// SQLite runs in the background, and its work can't finish inside a widget
  /// test's fake clock (it leaves timers pending), so widget tests keep the
  /// matches in a map instead.
  factory GameTestDeps.inMemory() {
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    return GameTestDeps._(database, InMemoryMatchRepository(database));
  }

  final AppDatabase database;
  final MatchRepository matches;
  final FakeScoreSubmitter scores;
  final FakeChallengeRepository challenges;
}

/// Keeps saved matches in a map; the database it is given is never opened.
/// Like the real one, saving the same match twice keeps the first save.
class InMemoryMatchRepository extends MatchRepository {
  InMemoryMatchRepository(super.database);

  final saved = <String, GameOutcome>{};

  @override
  Future<void> saveMatch(GameOutcome outcome) async =>
      saved.putIfAbsent(outcome.matchId, () => outcome);

  @override
  Future<GameOutcome?> loadMatch(String matchId) async => saved[matchId];
}
