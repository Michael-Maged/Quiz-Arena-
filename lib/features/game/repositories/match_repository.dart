import '../../../core/contracts/contracts.dart';
import '../../../core/database/app_database.dart';
import '../models/game_outcome.dart';

/// Saves finished matches in Part 3's `matches` and `match_answers` tables
/// (see `data_sources/match_tables.dart`). Owner: Part 3. Part 4 reads the same
/// tables for the history and the stats.
class MatchRepository {
  MatchRepository(this._database);

  final AppDatabase _database;

  /// Saves [outcome]: one `matches` row and every answer of every player, in
  /// **one transaction**. If any row fails, nothing of the match is saved.
  ///
  /// - The row's id is [GameOutcome.matchId], so all the players of a
  ///   pass-and-play match share one `matches` row, and each answer names its
  ///   player in `player_name`.
  /// - `player_uid` is `NULL` in pass-and-play (the players are guests), otherwise
  ///   the result's `playerUid`.
  /// - `question_order` starts at **0**: the question's position in the match, the
  ///   same for every player.
  /// - `question_count` is the number of questions actually played.
  /// - Times are milliseconds since the epoch.
  ///
  /// **Idempotent:** saving a match whose id is already saved does nothing. The
  /// first save is kept as it is, and no answer is written twice.
  Future<void> saveMatch(GameOutcome outcome) => _database.run(
        (db) => db.transaction((txn) async {
          final existing = await txn.query(
            'matches',
            columns: ['id'],
            where: 'id = ?',
            whereArgs: [outcome.matchId],
            limit: 1,
          );
          if (existing.isNotEmpty) return;

          final config = outcome.config;
          final passAndPlay = outcome.isPassAndPlay || config.mode == GameMode.passAndPlay;
          await txn.insert('matches', {
            'id': outcome.matchId,
            'player_uid': passAndPlay ? null : outcome.results.first.playerUid,
            'mode': config.mode.name,
            'category_id': config.categoryId,
            'difficulty': config.difficulty?.name,
            'question_count': outcome.results.first.answers.length,
            'challenge_id': config.challengeId,
            'pack_id': config.packId,
            'started_at': outcome.startedAt.millisecondsSinceEpoch,
            'finished_at': outcome.finishedAt.millisecondsSinceEpoch,
          });

          final batch = txn.batch();
          for (final result in outcome.results) {
            for (var order = 0; order < result.answers.length; order++) {
              final answer = result.answers[order];
              batch.insert('match_answers', {
                'match_id': outcome.matchId,
                'player_name': result.playerName,
                'question_order': order,
                'question_text': answer.questionText,
                'correct_answer': answer.correctAnswer,
                'chosen_answer': answer.chosenAnswer,
                'is_correct': answer.isCorrect ? 1 : 0,
                'time_taken_ms': answer.timeTakenMs,
                'points': answer.points,
              });
            }
          }
          await batch.commit(noResult: true);
        }),
      );
}
