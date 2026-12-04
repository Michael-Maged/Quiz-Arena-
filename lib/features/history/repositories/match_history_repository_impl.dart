import '../../../core/contracts/contracts.dart';
import '../../../core/database/app_database.dart';

/// Reads the player's history from Part 3's `matches` / `match_answers` tables
/// (read-only), and category names from Part 2's `categories` table.
///
/// - Until Part 3's tables exist, every method returns an empty result.
/// - Pass-and-play matches are left out of the history and stats: several people
///   share one match, so its scores aren't the signed-in player's. They still count
///   as a played day for the streak.
///
/// Indexes used: `idx_matches_player_time (player_uid, finished_at DESC)` for the
/// player's matches newest first, and `idx_answers_match (match_id)` for the join.
class MatchHistoryRepositoryImpl implements MatchHistoryRepository {
  MatchHistoryRepositoryImpl(this._database);

  final AppDatabase _database;

  static const _personalModes = "m.mode != 'passAndPlay'";

  Future<bool> _hasMatches() async =>
      await _database.tableExists('matches') && await _database.tableExists('match_answers');

  @override
  Future<List<MatchSummary>> recentMatches({required String playerUid, int limit = 50}) async {
    if (!await _hasMatches()) return const [];
    final rows = await _database.run(
      (db) => db.rawQuery(
        '''
        SELECT m.id, m.mode, m.category_id, m.question_count, m.finished_at,
               COALESCE(SUM(a.points), 0)     AS score,
               COALESCE(SUM(a.is_correct), 0) AS correct
        FROM matches m
        LEFT JOIN match_answers a ON a.match_id = m.id
        WHERE m.player_uid = ? AND $_personalModes
        GROUP BY m.id
        ORDER BY m.finished_at DESC
        LIMIT ?
        ''',
        [playerUid, limit],
      ),
    );
    return [
      for (final row in rows)
        MatchSummary(
          matchId: row['id'] as String,
          mode: GameMode.parse(row['mode'] as String),
          categoryId: row['category_id'] as int?,
          score: (row['score'] as num).toInt(),
          correctCount: (row['correct'] as num).toInt(),
          questionCount: row['question_count'] as int,
          finishedAt: DateTime.fromMillisecondsSinceEpoch(row['finished_at'] as int),
        ),
    ];
  }

  @override
  Future<Set<DateTime>> playedDays({required String playerUid}) async {
    if (!await _database.tableExists('matches')) return const {};
    final rows = await _database.run(
      (db) => db.rawQuery(
        'SELECT finished_at FROM matches WHERE player_uid = ?',
        [playerUid],
      ),
    );
    return {
      for (final row in rows)
        _localDay(DateTime.fromMillisecondsSinceEpoch(row['finished_at'] as int)),
    };
  }

  @override
  Future<List<CategoryAccuracy>> accuracyByCategory({required String playerUid}) async {
    if (!await _hasMatches()) return const [];
    final hasCategories = await _database.tableExists('categories');
    final rows = await _database.run(
      (db) => db.rawQuery(
        '''
        SELECT m.category_id,
               ${hasCategories ? 'c.name' : 'NULL'} AS category_name,
               SUM(a.is_correct) AS correct,
               COUNT(a.id)       AS total
        FROM matches m
        JOIN match_answers a ON a.match_id = m.id
        ${hasCategories ? 'LEFT JOIN categories c ON c.id = m.category_id' : ''}
        WHERE m.player_uid = ? AND $_personalModes
        GROUP BY m.category_id
        ORDER BY total DESC
        ''',
        [playerUid],
      ),
    );
    return [
      for (final row in rows)
        CategoryAccuracy(
          categoryId: row['category_id'] as int?,
          categoryName: row['category_name'] as String? ??
              (row['category_id'] == null ? 'Mixed' : 'Category ${row['category_id']}'),
          correct: (row['correct'] as num).toInt(),
          total: (row['total'] as num).toInt(),
        ),
    ];
  }

  static DateTime _localDay(DateTime time) {
    final local = time.toLocal();
    return DateTime(local.year, local.month, local.day);
  }
}
