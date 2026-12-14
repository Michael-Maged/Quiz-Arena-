import '../../../core/database/table_definition.dart';

/// Part 3's tables: every finished match and every answer given in it.
///
/// - One `matches` row per match. In pass-and-play the 2–4 players share that row
///   (`player_uid` is `NULL`), and each answer says whose it is in `player_name`.
/// - A player's score is the sum of their `points`; it is not stored twice.
/// - Part 4 **reads** these tables for the history and the stats, so the column
///   names must not change.
///
/// `player_uid` has no foreign key to `players(uid)`: Part 1 removes out-of-date
/// player rows (a nickname taken by another account), and the guest and fake
/// accounts are not always in `players`. A foreign key would make those fail.
const matchTables = TableDefinition(
  name: 'matches',
  createStatements: [
    '''
    CREATE TABLE IF NOT EXISTS matches (
      id             TEXT PRIMARY KEY,
      player_uid     TEXT,
      mode           TEXT NOT NULL,
      category_id    INTEGER,
      difficulty     TEXT,
      question_count INTEGER NOT NULL,
      challenge_id   TEXT,
      pack_id        TEXT,
      started_at     INTEGER NOT NULL,
      finished_at    INTEGER NOT NULL
    )
    ''',
    // The history list: one player's matches, newest first.
    'CREATE INDEX IF NOT EXISTS idx_matches_player_time '
        'ON matches(player_uid, finished_at DESC)',
    '''
    CREATE TABLE IF NOT EXISTS match_answers (
      id             INTEGER PRIMARY KEY AUTOINCREMENT,
      match_id       TEXT NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
      player_name    TEXT NOT NULL,
      question_order INTEGER NOT NULL,
      question_text  TEXT NOT NULL,
      correct_answer TEXT NOT NULL,
      chosen_answer  TEXT,
      is_correct     INTEGER NOT NULL,
      time_taken_ms  INTEGER NOT NULL,
      points         INTEGER NOT NULL
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_answers_match ON match_answers(match_id)',
  ],
);
