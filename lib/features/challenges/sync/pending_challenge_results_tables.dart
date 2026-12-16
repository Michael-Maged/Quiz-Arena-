import '../../../core/database/table_definition.dart';

const pendingChallengeResultsTables = TableDefinition(
  name: 'pending_challenge_results',
  createStatements: [
    '''
    CREATE TABLE IF NOT EXISTS pending_challenge_results (
      challenge_id TEXT NOT NULL,
      player_uid   TEXT NOT NULL,
      result_json  TEXT NOT NULL,
      created_at   INTEGER NOT NULL,
      attempts     INTEGER NOT NULL DEFAULT 0,
      last_error   TEXT,
      PRIMARY KEY (challenge_id, player_uid)
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_pending_challenge_created '
        'ON pending_challenge_results(created_at, challenge_id)',
  ],
);
