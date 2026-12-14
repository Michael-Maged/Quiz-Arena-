import 'package:flutter/foundation.dart';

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

  /// The answers of one match, in the order they were saved: player 1's answers in
  /// question order, then player 2's, and so on.
  ///
  /// Uses `idx_answers_match`: the index on `match_id` also holds each row's `id`,
  /// so it finds the rows and gives them in `id` order without reading the table.
  @visibleForTesting
  static const answersQuery = 'SELECT player_name, question_order, question_text, '
      'correct_answer, chosen_answer, is_correct, time_taken_ms, points '
      'FROM match_answers WHERE match_id = ? ORDER BY id';

  /// Rebuilds the [GameOutcome] saved by [saveMatch], or `null` if there is no
  /// match with this id (or it has no answers, which [saveMatch] never writes).
  ///
  /// - The players come back **in the order they played**, so a pass-and-play
  ///   ranking and the review show the same order as the original outcome.
  /// - Each player's score is the sum of their answers' `points`.
  /// - The config has the mode, category, difficulty, question count, challenge and
  ///   pack ids, and the players' names. It has **no `presetQuestions`**: the
  ///   questions' answer options are not saved.
  /// - `match_answers` has no question id column, so each [AnswerRecord.questionId]
  ///   is made up from its position: `'q0'`, `'q1'`, ... It is the same for every
  ///   player, but it is not the trivia question's real id.
  Future<GameOutcome?> loadMatch(String matchId) => _database.run((db) async {
        final matchRows = await db.query(
          'matches',
          where: 'id = ?',
          whereArgs: [matchId],
          limit: 1,
        );
        if (matchRows.isEmpty) return null;
        final match = matchRows.single;
        final answerRows = await db.rawQuery(answersQuery, [matchId]);
        if (answerRows.isEmpty) return null;

        // A new player starts when the name changes or the questions start again,
        // so two players with the same name still stay apart.
        final players = <({String name, List<AnswerRecord> answers})>[];
        var previousOrder = -1;
        for (final row in answerRows) {
          final name = row['player_name']! as String;
          final order = row['question_order']! as int;
          if (players.isEmpty || players.last.name != name || order <= previousOrder) {
            players.add((name: name, answers: []));
          }
          previousOrder = order;
          players.last.answers.add(
            AnswerRecord(
              questionId: 'q$order',
              questionText: row['question_text']! as String,
              correctAnswer: row['correct_answer']! as String,
              chosenAnswer: row['chosen_answer'] as String?,
              isCorrect: row['is_correct'] == 1,
              timeTakenMs: row['time_taken_ms']! as int,
              points: row['points']! as int,
            ),
          );
        }

        final config = GameConfig(
          mode: GameMode.parse(match['mode']! as String),
          categoryId: match['category_id'] as int?,
          difficulty: Difficulty.tryParse(match['difficulty'] as String?),
          questionCount: match['question_count']! as int,
          playerNames: [for (final p in players) p.name],
          challengeId: match['challenge_id'] as String?,
          packId: match['pack_id'] as String?,
        );
        final playerUid = match['player_uid'] as String?;
        final finishedAt =
            DateTime.fromMillisecondsSinceEpoch(match['finished_at']! as int);

        return GameOutcome(
          config: config,
          startedAt: DateTime.fromMillisecondsSinceEpoch(match['started_at']! as int),
          results: [
            for (final p in players)
              MatchResult(
                matchId: matchId,
                config: config,
                playerUid: playerUid,
                playerName: p.name,
                score: p.answers.fold(0, (sum, a) => sum + a.points),
                answers: List.unmodifiable(p.answers),
                finishedAt: finishedAt,
              ),
          ],
        );
      });
}
