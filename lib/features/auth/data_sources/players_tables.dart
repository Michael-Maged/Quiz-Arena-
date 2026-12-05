import '../../../core/database/table_definition.dart';

/// Part 1's table: the players who signed in on this device.
///
/// It is a local copy of `players/{uid}` in Firestore, so the profile (nickname,
/// avatar) can be shown offline. The unique index compares nicknames without case,
/// matching the uniqueness rule in Firestore ("Ali" = "ali").
const playersTables = TableDefinition(
  name: 'players',
  createStatements: [
    '''
    CREATE TABLE IF NOT EXISTS players (
      uid        TEXT PRIMARY KEY,
      nickname   TEXT NOT NULL,
      is_guest   INTEGER NOT NULL DEFAULT 0,
      avatar     TEXT,
      created_at INTEGER NOT NULL
    )
    ''',
    'CREATE UNIQUE INDEX IF NOT EXISTS idx_players_nickname '
        'ON players(nickname COLLATE NOCASE)',
  ],
);
