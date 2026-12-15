import '../../../core/database/table_definition.dart';

/// Part 2's two tables: the cached categories and the cached questions.
///
/// Registered with `AppDatabase.registerTables` in `setup_providers.dart`.
/// `categories` comes first, because `cached_questions` points to it.
const triviaTables = TableDefinition(
  name: 'trivia_cache',
  createStatements: [
    '''
    CREATE TABLE IF NOT EXISTS categories (
      id         INTEGER PRIMARY KEY,
      name       TEXT NOT NULL,
      fetched_at INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS cached_questions (
      id                TEXT PRIMARY KEY,
      category_id       INTEGER NOT NULL REFERENCES categories(id),
      difficulty        TEXT NOT NULL,
      text              TEXT NOT NULL,
      correct_answer    TEXT NOT NULL,
      incorrect_answers TEXT NOT NULL,
      used              INTEGER NOT NULL DEFAULT 0,
      fetched_at        INTEGER NOT NULL
    )
    ''',
    // Offline play asks "unused questions of category X (and difficulty Y)":
    // this index answers it without reading the whole table.
    'CREATE INDEX IF NOT EXISTS idx_cached_q_cat_used '
        'ON cached_questions(category_id, difficulty, used)',
  ],
);
