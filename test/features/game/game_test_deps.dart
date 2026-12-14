import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/fakes/fake_challenge_repository.dart';
import 'package:quiz_arena/core/fakes/fake_score_submitter.dart';
import 'package:quiz_arena/features/game/data_sources/match_tables.dart';
import 'package:quiz_arena/features/game/repositories/match_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// What a `GameViewModel` needs to finish a match, for tests: a [MatchRepository]
/// on an in-memory database with the match tables, and the score and challenge fakes.
///
/// Not a test file itself (no `_test.dart`): the game tests share it.
class GameTestDeps {
  GameTestDeps._(this.database)
      : matches = MatchRepository(database),
        scores = FakeScoreSubmitter(),
        challenges = FakeChallengeRepository();

  /// A fresh in-memory database, closed when the test ends.
  factory GameTestDeps() {
    sqfliteFfiInit();
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    )..registerTables(matchTables);
    addTearDown(database.close);
    return GameTestDeps._(database);
  }

  final AppDatabase database;
  final MatchRepository matches;
  final FakeScoreSubmitter scores;
  final FakeChallengeRepository challenges;
}
