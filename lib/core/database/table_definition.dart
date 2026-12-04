/// The SQL one part needs for its own tables.
///
/// Every part writes one of these in its own `*_tables.dart` file and registers it
/// with `AppDatabase.registerTables`, so nobody edits another part's table file.
class TableDefinition {
  const TableDefinition({
    required this.name,
    required this.createStatements,
    this.migrations = const {},
  });

  /// A short name for logs and errors, for example `'matches'`.
  final String name;

  /// `CREATE TABLE IF NOT EXISTS ...` and `CREATE INDEX IF NOT EXISTS ...` statements.
  /// Always use `IF NOT EXISTS`: they also run on upgrade, so new tables get created.
  final List<String> createStatements;

  /// Statements to run when upgrading **to** a version, for example
  /// `{2: ['ALTER TABLE matches ADD COLUMN pack_id TEXT']}`.
  final Map<int, List<String>> migrations;
}
