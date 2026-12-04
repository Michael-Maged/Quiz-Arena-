import '../../core/database/table_definition.dart';

/// Part 4's table: scores waiting to be uploaded to the leaderboards.
///
/// `match_id` is the primary key (the same UUID as `matches.id`), so the same match
/// can never be queued twice.
const pendingScoresTables = TableDefinition(
  name: 'pending_scores',
  createStatements: [
    '''
    CREATE TABLE IF NOT EXISTS pending_scores (
      match_id   TEXT PRIMARY KEY,
      player_uid TEXT NOT NULL,
      nickname   TEXT NOT NULL,
      score      INTEGER NOT NULL,
      mode       TEXT NOT NULL,
      week_id    TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      attempts   INTEGER NOT NULL DEFAULT 0,
      last_error TEXT
    )
    ''',
    // Sync uploads the oldest score first.
    'CREATE INDEX IF NOT EXISTS idx_pending_created ON pending_scores(created_at)',
  ],
);
