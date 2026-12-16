import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../core/database/app_database.dart';
import 'pending_challenge_result.dart';

class PendingChallengeResultsStore {
  const PendingChallengeResultsStore(this._database);

  final AppDatabase _database;

  static const _table = 'pending_challenge_results';

  Future<bool> add(PendingChallengeResult result) => _database.run((db) async {
    final rowId = await db.insert(
      _table,
      result.toRow(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return rowId != 0;
  });

  Future<List<PendingChallengeResult>> oldestFirst() =>
      _database.run((db) async {
        final rows = await db.query(
          _table,
          orderBy: 'created_at ASC, challenge_id ASC, player_uid ASC',
        );
        return rows.map(PendingChallengeResult.fromRow).toList();
      });

  Future<int> count() => _database.run((db) async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS n FROM $_table');
    return rows.first['n'] as int;
  });

  Future<void> remove(String challengeId, String playerUid) => _database.run(
    (db) => db.delete(
      _table,
      where: 'challenge_id = ? AND player_uid = ?',
      whereArgs: [challengeId, playerUid],
    ),
  );

  Future<void> markFailed(String challengeId, String playerUid, String error) =>
      _database.run(
        (db) => db.rawUpdate(
          'UPDATE $_table SET attempts = attempts + 1, last_error = ? '
          'WHERE challenge_id = ? AND player_uid = ?',
          [error, challengeId, playerUid],
        ),
      );
}
