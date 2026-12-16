import '../../../core/database/table_definition.dart';

const packTables = TableDefinition(
  name: 'question_packs',
  createStatements: [
    '''
    CREATE TABLE IF NOT EXISTS question_packs (
      id          TEXT PRIMARY KEY,
      owner_uid   TEXT,
      title       TEXT NOT NULL,
      description TEXT,
      share_code  TEXT UNIQUE,
      is_imported INTEGER NOT NULL DEFAULT 0 CHECK (is_imported IN (0, 1)),
      created_at  INTEGER NOT NULL,
      updated_at  INTEGER NOT NULL
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_question_packs_imported_updated '
        'ON question_packs(is_imported, updated_at DESC)',
    '''
    CREATE TABLE IF NOT EXISTS pack_questions (
      id                TEXT PRIMARY KEY,
      pack_id           TEXT NOT NULL REFERENCES question_packs(id) ON DELETE CASCADE,
      position          INTEGER NOT NULL,
      text              TEXT NOT NULL,
      correct_answer    TEXT NOT NULL,
      incorrect_answers TEXT NOT NULL,
      UNIQUE(pack_id, position)
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_pack_questions_pack '
        'ON pack_questions(pack_id, position)',
  ],
);
