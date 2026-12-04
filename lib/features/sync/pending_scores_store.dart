import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../core/database/app_database.dart';
import 'pending_score.dart';

/// Reads and writes the `pending_scores` queue.
class PendingScoresStore {
  const PendingScoresStore(this._database);

  final AppDatabase _database;

  static const _table = 'pending_scores';

  /// Adds a score. Returns `false` if this match was already queued (nothing changes).
  Future<bool> add(PendingScore score) => _database.run((db) async {
        final rowId = await db.insert(
          _table,
          score.toRow(),
          conflictAlgorithm: ConflictAlgorithm.ignore, // INSERT OR IGNORE
        );
        return rowId != 0;
      });

  /// The waiting scores, oldest first (uses `idx_pending_created`).
  Future<List<PendingScore>> oldestFirst() => _database.run((db) async {
        final rows = await db.query(_table, orderBy: 'created_at ASC, match_id ASC');
        return rows.map(PendingScore.fromRow).toList();
      });

  Future<int> count() => _database.run((db) async {
        final rows = await db.rawQuery('SELECT COUNT(*) AS n FROM $_table');
        return rows.first['n'] as int;
      });

  /// Removes an uploaded (or already counted) score.
  Future<void> remove(String matchId) => _database.run(
        (db) => db.delete(_table, where: 'match_id = ?', whereArgs: [matchId]),
      );

  /// Records a failed upload: one more attempt and the error message.
  Future<void> markFailed(String matchId, String error) => _database.run(
        (db) => db.rawUpdate(
          'UPDATE $_table SET attempts = attempts + 1, last_error = ? WHERE match_id = ?',
          [error, matchId],
        ),
      );
}
