import 'dart:convert';

import 'package:sqflite_sqlcipher/sqlite_api.dart';
import 'package:uuid/uuid.dart';

import '../../../core/contracts/models/question.dart';
import '../../../core/contracts/models/question_pack.dart';
import '../../../core/database/app_database.dart';
import '../logic/question_validator.dart';
import 'question_pack_repository.dart';

class QuestionPackRepositoryImpl implements QuestionPackRepository {
  QuestionPackRepositoryImpl(this._database, {Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase _database;
  final Uuid _uuid;

  static const _selectPacks = '''
    SELECT
      p.id AS pack_id,
      p.owner_uid,
      p.title AS pack_title,
      p.description AS pack_description,
      p.share_code,
      p.is_imported,
      p.created_at,
      p.updated_at,
      q.id AS question_id,
      q.text AS question_text,
      q.correct_answer,
      q.incorrect_answers
    FROM question_packs p
    LEFT JOIN pack_questions q ON q.pack_id = p.id
  ''';

  @override
  Future<List<QuestionPack>> getPacks({bool? imported}) =>
      _database.run((db) async {
        final rows = await db.rawQuery(
          '$_selectPacks'
          '${imported == null ? '' : ' WHERE p.is_imported = ?'}'
          ' ORDER BY p.updated_at DESC, p.title COLLATE NOCASE, q.position',
          imported == null ? null : [imported ? 1 : 0],
        );
        return _packsFromRows(rows);
      });

  @override
  Future<QuestionPack?> getPack(String id) async {
    final rows = await _database.run(
      (db) =>
          db.rawQuery('$_selectPacks WHERE p.id = ? ORDER BY q.position', [id]),
    );
    final packs = _packsFromRows(rows);
    return packs.isEmpty ? null : packs.single;
  }

  @override
  Future<QuestionPack> createPack({
    required String title,
    String? ownerUid,
    String? description,
    List<Question> questions = const [],
    bool imported = false,
    String? shareCode,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(title, 'title');
    final cleanQuestions = _cleanQuestions(questions);
    _validateQuestions(cleanQuestions);

    final now = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch,
    );
    final pack = QuestionPack(
      id: _uuid.v4(),
      ownerUid: ownerUid,
      title: cleanTitle,
      description: _cleanOptionalText(description),
      shareCode: shareCode,
      isImported: imported,
      questions: List.unmodifiable(cleanQuestions),
      createdAt: now,
      updatedAt: now,
    );
    await _database.run(
      (db) => db.transaction((txn) async {
        await txn.insert('question_packs', _packToRow(pack));
        await _insertQuestions(txn, pack);
      }),
    );
    return pack;
  }

  @override
  Future<QuestionPack> updatePack(QuestionPack pack) async {
    final cleanTitle = pack.title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError.value(pack.title, 'title');
    final cleanQuestions = _cleanQuestions(pack.questions);
    _validateQuestions(cleanQuestions);

    final updated = QuestionPack(
      id: pack.id,
      ownerUid: pack.ownerUid,
      title: cleanTitle,
      description: _cleanOptionalText(pack.description),
      shareCode: pack.shareCode,
      isImported: pack.isImported,
      questions: List.unmodifiable(cleanQuestions),
      createdAt: pack.createdAt,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await _database.run(
      (db) => db.transaction((txn) async {
        final count = await txn.update(
          'question_packs',
          _packToRow(updated)..remove('id'),
          where: 'id = ?',
          whereArgs: [updated.id],
        );
        if (count == 0) {
          throw StateError('Question pack ${updated.id} does not exist.');
        }
        await txn.delete(
          'pack_questions',
          where: 'pack_id = ?',
          whereArgs: [updated.id],
        );
        await _insertQuestions(txn, updated);
      }),
    );
    return updated;
  }

  @override
  Future<void> deletePack(String id) => _database.run(
    (db) => db.delete('question_packs', where: 'id = ?', whereArgs: [id]),
  );

  static Map<String, Object?> _packToRow(QuestionPack pack) => {
    'id': pack.id,
    'owner_uid': pack.ownerUid,
    'title': pack.title,
    'description': pack.description,
    'share_code': pack.shareCode,
    'is_imported': pack.isImported ? 1 : 0,
    'created_at': pack.createdAt.millisecondsSinceEpoch,
    'updated_at': pack.updatedAt.millisecondsSinceEpoch,
  };

  static Future<void> _insertQuestions(
    Transaction txn,
    QuestionPack pack,
  ) async {
    final batch = txn.batch();
    for (var index = 0; index < pack.questions.length; index++) {
      final question = pack.questions[index];
      batch.insert('pack_questions', {
        'id': question.id,
        'pack_id': pack.id,
        'position': index,
        'text': question.text.trim(),
        'correct_answer': question.correctAnswer.trim(),
        'incorrect_answers': jsonEncode(
          question.incorrectAnswers.map((answer) => answer.trim()).toList(),
        ),
      });
    }
    await batch.commit(noResult: true);
  }

  static void _validateQuestions(List<Question> questions) {
    for (var index = 0; index < questions.length; index++) {
      final question = questions[index];
      final validation = QuestionValidator.validateQuestion(
        questionText: question.text,
        options: question.allAnswers,
        correctOption: 0,
      );
      if (!validation.isValid) {
        final errors = [
          if (validation.questionError != null) validation.questionError,
          ...validation.optionErrors.whereType<String>(),
          if (validation.correctOptionError != null)
            validation.correctOptionError,
        ];
        throw ArgumentError(
          'Invalid question at position ${index + 1}: ${errors.join(' ')}',
        );
      }
    }
  }

  static List<Question> _cleanQuestions(List<Question> questions) => [
    for (final question in questions)
      Question(
        id: question.id,
        text: question.text.trim(),
        correctAnswer: question.correctAnswer.trim(),
        incorrectAnswers: [
          for (final answer in question.incorrectAnswers) answer.trim(),
        ],
      ),
  ];

  static String? _cleanOptionalText(String? value) {
    final clean = value?.trim();
    return clean == null || clean.isEmpty ? null : clean;
  }

  static List<QuestionPack> _packsFromRows(List<Map<String, Object?>> rows) {
    final builders = <String, _QuestionPackBuilder>{};
    for (final row in rows) {
      final id = row['pack_id']! as String;
      final builder = builders.putIfAbsent(
        id,
        () => _QuestionPackBuilder(
          id: id,
          ownerUid: row['owner_uid'] as String?,
          title: row['pack_title']! as String,
          description: row['pack_description'] as String?,
          shareCode: row['share_code'] as String?,
          isImported: row['is_imported'] == 1,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            row['created_at']! as int,
          ),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(
            row['updated_at']! as int,
          ),
        ),
      );

      final questionId = row['question_id'] as String?;
      if (questionId != null) {
        final encodedIncorrect = row['incorrect_answers']! as String;
        final decodedIncorrect = jsonDecode(encodedIncorrect);
        if (decodedIncorrect is! List) {
          throw const FormatException(
            'Stored incorrect answers must be a list.',
          );
        }
        builder.questions.add(
          Question(
            id: questionId,
            text: row['question_text']! as String,
            correctAnswer: row['correct_answer']! as String,
            incorrectAnswers: List<String>.from(decodedIncorrect),
          ),
        );
      }
    }

    return [
      for (final builder in builders.values)
        QuestionPack(
          id: builder.id,
          ownerUid: builder.ownerUid,
          title: builder.title,
          description: builder.description,
          shareCode: builder.shareCode,
          isImported: builder.isImported,
          questions: List.unmodifiable(builder.questions),
          createdAt: builder.createdAt,
          updatedAt: builder.updatedAt,
        ),
    ];
  }
}

class _QuestionPackBuilder {
  _QuestionPackBuilder({
    required this.id,
    required this.ownerUid,
    required this.title,
    required this.description,
    required this.shareCode,
    required this.isImported,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? ownerUid;
  final String title;
  final String? description;
  final String? shareCode;
  final bool isImported;
  final DateTime createdAt;
  final DateTime updatedAt;
  final questions = <Question>[];
}
