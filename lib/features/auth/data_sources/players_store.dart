import '../../../core/contracts/contracts.dart';
import '../../../core/database/app_database.dart';

/// Reads and writes the local `players` table. Owner: Part 1.
class PlayersStore {
  PlayersStore(this._database, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final DateTime Function() _clock;

  static const _table = 'players';

  /// Adds the player, or updates their nickname and guest flag if they are already
  /// saved. The avatar and creation time of an existing row are kept.
  ///
  /// Nicknames are unique on the server, so another local row with the same
  /// nickname is out of date (that account changed its nickname, and someone else
  /// took the old one). It is removed first, so the unique index never fails.
  Future<void> save(PlayerProfile player) => _database.run(
        (db) => db.transaction((txn) async {
          await txn.delete(
            _table,
            where: 'nickname = ? COLLATE NOCASE AND uid != ?',
            whereArgs: [player.nickname, player.uid],
          );
          await txn.rawInsert(
            '''
            INSERT INTO $_table (uid, nickname, is_guest, created_at) VALUES (?, ?, ?, ?)
            ON CONFLICT(uid) DO UPDATE SET
              nickname = excluded.nickname,
              is_guest = excluded.is_guest
            ''',
            [
              player.uid,
              player.nickname,
              player.isGuest ? 1 : 0,
              _clock().millisecondsSinceEpoch,
            ],
          );
        }),
      );

  /// The saved player, or `null` if this device has never seen them.
  Future<PlayerProfile?> find(String uid) => _database.run((db) async {
        final rows = await db.query(
          _table,
          columns: ['uid', 'nickname', 'is_guest'],
          where: 'uid = ?',
          whereArgs: [uid],
        );
        if (rows.isEmpty) return null;
        final row = rows.first;
        return PlayerProfile(
          uid: row['uid'] as String,
          nickname: row['nickname'] as String,
          isGuest: row['is_guest'] == 1,
        );
      });

  /// The player's avatar (an icon name chosen in the profile tab), or `null`.
  Future<String?> avatar(String uid) => _database.run((db) async {
        final rows = await db.query(
          _table,
          columns: ['avatar'],
          where: 'uid = ?',
          whereArgs: [uid],
        );
        return rows.isEmpty ? null : rows.first['avatar'] as String?;
      });

  Future<void> setAvatar(String uid, String? avatar) => _database.run(
        (db) => db.update(_table, {'avatar': avatar}, where: 'uid = ?', whereArgs: [uid]),
      );
}
