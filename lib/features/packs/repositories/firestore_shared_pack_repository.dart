import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../../core/contracts/models/question.dart';
import '../../../core/contracts/models/question_pack.dart';
import '../logic/question_validator.dart';
import 'question_pack_repository.dart';
import 'shared_pack_repository.dart';

class FirestoreSharedPackRepository implements SharedPackRepository {
  FirestoreSharedPackRepository({
    required FirebaseFirestore firestore,
    required QuestionPackRepository localPacks,
    Random? random,
    Uuid? uuid,
  }) : this._(firestore, localPacks, random: random, uuid: uuid);

  FirestoreSharedPackRepository._(
    this._firestore,
    this._localPacks, {
    Random? random,
    Uuid? uuid,
  }) : _random = random ?? Random.secure(),
       _uuid = uuid ?? const Uuid();

  static const shareCodeLength = 6;
  static const _shareCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const _maxCodeAttempts = 8;

  final FirebaseFirestore _firestore;
  final QuestionPackRepository _localPacks;
  final Random _random;
  final Uuid _uuid;

  CollectionReference<Map<String, dynamic>> get _sharedPacks =>
      _firestore.collection('shared_packs');

  @override
  Future<String> sharePack({
    required String packId,
    required String ownerUid,
    required String ownerNickname,
  }) async {
    final pack = await _localPacks.getPack(packId);
    if (pack == null) {
      throw StateError('Question pack $packId does not exist on this device.');
    }
    final countError = QuestionValidator.validatePackQuestionCount(
      pack.questions.length,
    );
    if (countError != null) throw ArgumentError(countError);
    if (ownerUid.trim().isEmpty || ownerNickname.trim().isEmpty) {
      throw ArgumentError('A signed-in player is required to share a pack.');
    }

    for (var attempt = 0; attempt < _maxCodeAttempts; attempt++) {
      final code =
          attempt == 0 &&
              pack.shareCode != null &&
              _isValidShareCode(pack.shareCode!)
          ? pack.shareCode!
          : _newShareCode();
      final canWrite = await _writeSharedPack(
        code: code,
        pack: pack,
        ownerUid: ownerUid,
        ownerNickname: ownerNickname,
        mayUpdateExisting: code == pack.shareCode,
      );
      if (!canWrite) continue;

      final updated = QuestionPack(
        id: pack.id,
        ownerUid: ownerUid,
        title: pack.title,
        description: pack.description,
        shareCode: code,
        isImported: pack.isImported,
        questions: pack.questions,
        createdAt: pack.createdAt,
        updatedAt: DateTime.now(),
      );
      try {
        await _localPacks.updatePack(updated);
      } catch (error) {
        throw PackShareException(
          'The pack was shared with code $code, but its local copy could not '
          'save the code: $error',
          shareCode: code,
        );
      }
      return code;
    }
    throw StateError(
      'Could not create a unique share code. Please try sharing again.',
    );
  }

  Future<bool> _writeSharedPack({
    required String code,
    required QuestionPack pack,
    required String ownerUid,
    required String ownerNickname,
    required bool mayUpdateExisting,
  }) => _firestore.runTransaction((transaction) async {
    final reference = _sharedPacks.doc(code);
    final snapshot = await transaction.get(reference);
    final existing = snapshot.data();
    if (snapshot.exists) {
      if (!mayUpdateExisting || existing?['ownerUid'] != ownerUid) {
        return false;
      }
    }

    transaction.set(reference, {
      'title': pack.title,
      'description': pack.description,
      'ownerUid': ownerUid,
      'ownerNickname': ownerNickname.trim(),
      'questions': [for (final question in pack.questions) question.toMap()],
      'createdAt': existing?['createdAt'] ?? FieldValue.serverTimestamp(),
    });
    return true;
  });

  @override
  Future<QuestionPack> importPack(String shareCode) async {
    final code = shareCode.trim().toUpperCase();
    if (!_isValidShareCode(code)) {
      throw const FormatException('Enter a valid 6-character share code.');
    }

    final alreadyImported = (await _localPacks.getPacks()).where(
      (pack) => pack.shareCode == code,
    );
    if (alreadyImported.isNotEmpty) return alreadyImported.first;

    final snapshot = await _sharedPacks.doc(code).get();
    if (!snapshot.exists) {
      throw const SharedPackNotFoundException(
        'No shared pack was found for that code.',
      );
    }
    final data = snapshot.data();
    if (data == null) {
      throw const FormatException('The shared pack has no data.');
    }
    final pack = _parseSharedPack(code, data);
    return _localPacks.createPack(
      title: pack.title,
      ownerUid: pack.ownerUid,
      description: pack.description,
      questions: [
        for (final question in pack.questions)
          Question(
            id: _uuid.v4(),
            categoryId: question.categoryId,
            difficulty: question.difficulty,
            text: question.text,
            correctAnswer: question.correctAnswer,
            incorrectAnswers: question.incorrectAnswers,
          ),
      ],
      imported: true,
      shareCode: code,
    );
  }

  String _newShareCode() => List.generate(
    shareCodeLength,
    (_) => _shareCodeAlphabet[_random.nextInt(_shareCodeAlphabet.length)],
  ).join();

  static bool _isValidShareCode(String code) =>
      RegExp(r'^[A-HJ-NP-Z2-9]{6}$').hasMatch(code);

  static QuestionPack _parseSharedPack(String code, Map<String, dynamic> data) {
    final title = data['title'];
    final description = data['description'];
    final ownerUid = data['ownerUid'];
    final ownerNickname = data['ownerNickname'];
    final rawQuestions = data['questions'];
    final rawCreatedAt = data['createdAt'];
    if (title is! String ||
        title.trim().isEmpty ||
        (description != null && description is! String) ||
        ownerUid is! String ||
        ownerUid.trim().isEmpty ||
        ownerNickname is! String ||
        ownerNickname.trim().isEmpty ||
        rawQuestions is! List ||
        rawCreatedAt is! Timestamp) {
      throw const FormatException('The shared pack data is incomplete.');
    }

    final questions = <Question>[];
    for (final rawQuestion in rawQuestions) {
      if (rawQuestion is! Map) {
        throw const FormatException('A shared question has invalid data.');
      }
      try {
        questions.add(Question.fromMap(Map<String, Object?>.from(rawQuestion)));
      } on TypeError catch (error) {
        throw FormatException('A shared question has invalid fields: $error');
      }
    }

    final countError = QuestionValidator.validatePackQuestionCount(
      questions.length,
    );
    if (countError != null) throw FormatException(countError);
    for (var index = 0; index < questions.length; index++) {
      final question = questions[index];
      final validation = QuestionValidator.validateQuestion(
        questionText: question.text,
        options: question.allAnswers,
        correctOption: 0,
      );
      if (!validation.isValid) {
        throw FormatException(
          'Question ${index + 1} in the shared pack is invalid.',
        );
      }
    }

    final createdAt = rawCreatedAt.toDate();
    return QuestionPack(
      id: code,
      ownerUid: ownerUid,
      title: title.trim(),
      description: (description as String?)?.trim(),
      shareCode: code,
      isImported: true,
      questions: List.unmodifiable(questions),
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }
}

class PackShareException implements Exception {
  const PackShareException(this.message, {required this.shareCode});

  final String message;
  final String shareCode;

  @override
  String toString() => message;
}

class SharedPackNotFoundException implements Exception {
  const SharedPackNotFoundException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SharedPackUnavailableRepository implements SharedPackRepository {
  const SharedPackUnavailableRepository();

  @override
  Future<QuestionPack> importPack(String shareCode) =>
      Future<QuestionPack>.error(
        StateError('Pack sharing requires Firebase to be configured.'),
      );

  @override
  Future<String> sharePack({
    required String packId,
    required String ownerUid,
    required String ownerNickname,
  }) => Future<String>.error(
    StateError('Pack sharing requires Firebase to be configured.'),
  );
}
