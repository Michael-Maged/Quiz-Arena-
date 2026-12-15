import 'dart:convert';

import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../core/contracts/models/category.dart';
import '../../../core/contracts/models/enums.dart';
import '../../../core/contracts/models/question.dart';
import '../../../core/database/app_database.dart';

/// The offline copy of the API: categories and questions in SQLite.
/// Owner: Part 2. Tables: see `trivia_tables.dart`.
///
/// **No-repeat rule**: offline play never repeats a cached question until every
/// cached question of that choice (category + difficulty) has been used. Then a
/// new cycle starts. See [takeQuestions].
class QuestionCache {
  /// [clock] is only passed by tests, to check `fetched_at`.
  QuestionCache({required this._database, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final DateTime Function() _clock;

  int get _now => _clock().millisecondsSinceEpoch;

  // ---------------------------------------------------------------- categories

  /// Saves (or updates) the categories from the API.
  ///
  /// "Upsert": a new id is inserted; a known id only gets its name and time
  /// updated. (`INSERT OR REPLACE` would delete the row first, which the foreign
  /// key from `cached_questions` doesn't allow.)
  Future<void> saveCategories(List<Category> categories) => _database.run(
        (db) => db.transaction((txn) async {
          final batch = txn.batch();
          for (final category in categories) {
            batch.rawInsert(
              'INSERT INTO categories (id, name, fetched_at) VALUES (?, ?, ?) '
              'ON CONFLICT(id) DO UPDATE SET '
              'name = excluded.name, fetched_at = excluded.fetched_at',
              [category.id, category.name, _now],
            );
          }
          await batch.commit(noResult: true);
        }),
      );

  /// Every cached category, A → Z.
  Future<List<Category>> categories() => _database.run((db) async {
        final rows = await db.query('categories', orderBy: 'name COLLATE NOCASE');
        return [
          for (final row in rows)
            Category(id: row['id'] as int, name: row['name'] as String),
        ];
      });

  /// How many questions are saved for each category id, e.g. `{17: 32, 23: 10}`.
  /// Categories with none are not in the map. Setup shows it as "(32 offline)".
  Future<Map<int, int>> questionCounts() => _database.run((db) async {
        final rows = await db.rawQuery(
          'SELECT category_id, COUNT(*) AS n FROM cached_questions GROUP BY category_id',
        );
        return {for (final row in rows) row['category_id'] as int: row['n'] as int};
      });

  // ----------------------------------------------------------------- questions

  /// Saves questions from the API. A question already in the cache (same stable
  /// id) is skipped, so it keeps its `used` mark.
  ///
  /// A question without a `categoryId` can't be stored (the column is required)
  /// and is skipped. Its category must already be saved with [saveCategories].
  Future<void> saveQuestions(List<Question> questions) => _database.run(
        (db) => db.transaction((txn) async {
          final batch = txn.batch();
          for (final question in questions) {
            if (question.categoryId == null) continue;
            batch.insert(
              'cached_questions',
              _toRow(question),
              conflictAlgorithm: ConflictAlgorithm.ignore, // INSERT OR IGNORE
            );
          }
          await batch.commit(noResult: true);
        }),
      );

  /// Takes up to [count] cached questions for offline play and marks them used.
  /// [categoryId] and [difficulty] `null` mean "any".
  ///
  /// The no-repeat rule, for example 14 cached and the player wants 10:
  /// 1. game 1: take 10 unused ones → mark them used (4 unused left);
  /// 2. game 2: take the 4 unused ones → mark them used;
  ///    not enough, so start a new cycle: every **other** question of this
  ///    choice becomes unused again → take 6 more (never those 4).
  ///
  /// Never returns the same question twice. Returns fewer than [count] only if
  /// fewer are cached (the repository decides what to do then).
  ///
  /// Everything runs in **one transaction**: if the app crashes halfway, SQLite
  /// undoes it all, so no question is left marked without being played.
  Future<List<Question>> takeQuestions({
    int? categoryId,
    Difficulty? difficulty,
    required int count,
  }) =>
      _database.run(
        (db) => db.transaction((txn) async {
          // The "choice": only the asked category and difficulty.
          final filters = [
            if (categoryId != null) 'category_id = ?',
            if (difficulty != null) 'difficulty = ?',
          ];
          final args = [?categoryId, ?difficulty?.name];

          // 1. Unused questions first, in random order.
          final taken = await _pickUnused(txn, filters, args, count);
          await _markUsed(txn, taken);

          // 2. Not enough: new cycle for this choice, without what we just took.
          if (taken.length < count) {
            final takenIds = [for (final q in taken) q.id];
            await txn.update(
              'cached_questions',
              {'used': 0},
              where: _where([
                ...filters,
                if (takenIds.isNotEmpty) 'id NOT IN (${_marks(takenIds.length)})',
              ]),
              whereArgs: [...args, ...takenIds],
            );
            final more = await _pickUnused(txn, filters, args, count - taken.length);
            await _markUsed(txn, more);
            taken.addAll(more);
          }
          return taken;
        }),
      );

  Future<List<Question>> _pickUnused(
    Transaction txn,
    List<String> filters,
    List<Object> args,
    int limit,
  ) async {
    final rows = await txn.query(
      'cached_questions',
      where: _where([...filters, 'used = 0']),
      whereArgs: args,
      orderBy: 'RANDOM()', // a different mix each game
      limit: limit,
    );
    return [for (final row in rows) _fromRow(row)];
  }

  Future<void> _markUsed(Transaction txn, List<Question> questions) async {
    if (questions.isEmpty) return;
    await txn.update(
      'cached_questions',
      {'used': 1},
      where: 'id IN (${_marks(questions.length)})',
      whereArgs: [for (final q in questions) q.id],
    );
  }

  /// `['a = ?', 'b = ?']` → `'a = ? AND b = ?'` (`null` for no filter = every row).
  static String? _where(List<String> parts) =>
      parts.isEmpty ? null : parts.join(' AND ');

  /// `3` → `'?, ?, ?'`: one placeholder per value, so values are never pasted
  /// into the SQL text (no SQL injection).
  static String _marks(int n) => List.filled(n, '?').join(', ');

  // ------------------------------------------------------------ row ↔ Question

  Map<String, Object?> _toRow(Question question) => {
        'id': question.id,
        'category_id': question.categoryId,
        'difficulty': question.difficulty.name,
        'text': question.text,
        'correct_answer': question.correctAnswer,
        // SQLite has no list type, so the 3 answers are stored as JSON text.
        'incorrect_answers': jsonEncode(question.incorrectAnswers),
        'used': 0,
        'fetched_at': _now,
      };

  static Question _fromRow(Map<String, Object?> row) => Question(
        id: row['id'] as String,
        categoryId: row['category_id'] as int,
        difficulty:
            Difficulty.tryParse(row['difficulty'] as String) ?? Difficulty.medium,
        text: row['text'] as String,
        correctAnswer: row['correct_answer'] as String,
        incorrectAnswers: List<String>.from(
          jsonDecode(row['incorrect_answers'] as String) as List<Object?>,
        ),
      );
}
