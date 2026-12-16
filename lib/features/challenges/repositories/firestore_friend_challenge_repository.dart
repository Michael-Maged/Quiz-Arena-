import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/contracts/challenge_repository.dart';
import '../../../core/contracts/models/challenge.dart';
import '../../../core/contracts/models/enums.dart';
import '../../../core/contracts/models/match_result.dart';
import '../../../core/contracts/models/player_profile.dart';
import '../../../core/contracts/models/question.dart';
import '../../auth/auth_validators.dart';
import 'friend_challenge_repository.dart';

class FirestoreFriendChallengeRepository
    implements FriendChallengeRepository, ChallengeRepository {
  FirestoreFriendChallengeRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _players =>
      _firestore.collection('players');

  CollectionReference<Map<String, dynamic>> get _nicknames =>
      _firestore.collection('nicknames');

  CollectionReference<Map<String, dynamic>> get _challenges =>
      _firestore.collection('challenges');

  @override
  Future<List<PlayerProfile>> searchPlayers({
    required String nicknamePrefix,
    required String excludingUid,
  }) async {
    final prefix = AuthValidators.nicknameKey(nicknamePrefix);
    if (prefix.isEmpty) return const [];

    final snapshot = await _nicknames
        .orderBy(FieldPath.documentId)
        .startAt([prefix])
        .endAt(['$prefix\uf8ff'])
        .limit(10)
        .get();
    final uids = <String>[];
    for (final document in snapshot.docs) {
      final uid = document.data()['uid'];
      if (uid is! String || uid.isEmpty) {
        throw FormatException(
          'Nickname ${document.id} has invalid account data.',
        );
      }
      if (uid != excludingUid) uids.add(uid);
    }
    final playerDocuments = await Future.wait([
      for (final uid in uids) _players.doc(uid).get(),
    ]);
    return [
      for (final document in playerDocuments) _playerFromDocument(document),
    ];
  }

  @override
  Future<Challenge> createChallenge({
    required PlayerProfile fromPlayer,
    required PlayerProfile toPlayer,
    required List<Question> questions,
  }) async {
    if (fromPlayer.isGuest || toPlayer.isGuest) {
      throw StateError('Only registered players can send challenges.');
    }
    if (fromPlayer.uid == toPlayer.uid) {
      throw ArgumentError('You cannot challenge yourself.');
    }
    if (questions.length < 5 || questions.length > 50) {
      throw ArgumentError('A challenge needs 5–50 questions.');
    }

    final document = _challenges.doc();
    await document.set({
      'fromUid': fromPlayer.uid,
      'fromNickname': fromPlayer.nickname,
      'toUid': toPlayer.uid,
      'toNickname': toPlayer.nickname,
      'questions': [for (final question in questions) question.toMap()],
      'status': ChallengeStatus.waitingForSender.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return Challenge(
      id: document.id,
      fromUid: fromPlayer.uid,
      fromNickname: fromPlayer.nickname,
      toUid: toPlayer.uid,
      toNickname: toPlayer.nickname,
      questions: List.unmodifiable(questions),
      status: ChallengeStatus.waitingForSender,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<Challenge?> getChallenge(String id) async {
    final document = await _challenges.doc(id).get();
    if (!document.exists) return null;
    return _challengeFromDocument(document);
  }

  @override
  Future<void> submitChallengeResult(
    String challengeId,
    MatchResult result,
  ) async {
    if (result.config.mode != GameMode.challenge ||
        result.config.challengeId != challengeId) {
      throw ArgumentError('The result does not belong to this challenge.');
    }
    final playerUid = result.playerUid;
    if (playerUid == null || playerUid.trim().isEmpty) {
      throw StateError('Sign in with an account to submit a challenge result.');
    }
    final elapsedMs = result.totalTimeMs;
    if (result.score < 0 || result.score > 30000 || elapsedMs < 0) {
      throw ArgumentError(
        'Challenge scores and times are outside valid limits.',
      );
    }

    await _firestore.runTransaction((transaction) async {
      final reference = _challenges.doc(challengeId);
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        throw StateError('Challenge $challengeId does not exist.');
      }
      final challenge = _challengeFromDocument(snapshot);
      if (playerUid != challenge.fromUid && playerUid != challenge.toUid) {
        throw StateError('You are not a participant in this challenge.');
      }

      final presetQuestions = result.config.presetQuestions;
      if (result.config.questionCount != challenge.questions.length ||
          presetQuestions == null ||
          !_sameQuestions(presetQuestions, challenge.questions) ||
          !_answersMatchChallenge(result, challenge.questions)) {
        throw StateError(
          'Only a completed attempt using this challenge\'s questions can be submitted.',
        );
      }

      if (playerUid == challenge.fromUid) {
        if (challenge.fromScore != null) {
          if (challenge.status != ChallengeStatus.waitingForSender &&
              challenge.fromScore == result.score &&
              challenge.fromTimeMs == elapsedMs) {
            return;
          }
          throw StateError(
            'You already played this challenge. Only your first attempt counts.',
          );
        }
        if (challenge.status != ChallengeStatus.waitingForSender) {
          throw StateError(
            'The sender cannot play this challenge in its current state.',
          );
        }
        transaction.update(reference, {
          'fromScore': result.score,
          'fromTimeMs': elapsedMs,
          'status': ChallengeStatus.pending.name,
        });
        return;
      }

      if (challenge.toScore != null) {
        if (challenge.status == ChallengeStatus.completed &&
            challenge.toScore == result.score &&
            challenge.toTimeMs == elapsedMs) {
          return;
        }
        throw StateError(
          'You already played this challenge. Only your first attempt counts.',
        );
      }
      if (challenge.status != ChallengeStatus.pending) {
        throw StateError('This challenge is not ready for you to play.');
      }
      transaction.update(reference, {
        'toScore': result.score,
        'toTimeMs': elapsedMs,
        'status': ChallengeStatus.completed.name,
        'completedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<List<Challenge>> getSentChallenges(String playerUid) async {
    final snapshot = await _challenges
        .where('fromUid', isEqualTo: playerUid)
        .get();
    final challenges = [
      for (final document in snapshot.docs) _challengeFromDocument(document),
    ];
    challenges.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return challenges;
  }

  @override
  Future<List<Challenge>> getReceivedChallenges(String playerUid) async {
    final snapshot = await _challenges
        .where('toUid', isEqualTo: playerUid)
        .get();
    final challenges = [
      for (final document in snapshot.docs)
        if (document.data()['status'] != ChallengeStatus.waitingForSender.name)
          _challengeFromDocument(document),
    ];
    challenges.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return challenges;
  }

  static PlayerProfile _playerFromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (!document.exists || data == null) {
      throw FormatException('Player ${document.id} does not exist.');
    }
    final nickname = data['nickname'];
    if (nickname is! String || nickname.trim().isEmpty) {
      throw FormatException('Player ${document.id} has invalid profile data.');
    }
    return PlayerProfile(uid: document.id, nickname: nickname);
  }

  static Challenge _challengeFromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw FormatException('Challenge ${document.id} has no data.');
    }
    final fromUid = data['fromUid'];
    final fromNickname = data['fromNickname'];
    final toUid = data['toUid'];
    final toNickname = data['toNickname'];
    final rawQuestions = data['questions'];
    final rawStatus = data['status'];
    final rawCreatedAt = data['createdAt'];
    final rawCompletedAt = data['completedAt'];
    if (fromUid is! String ||
        fromNickname is! String ||
        toUid is! String ||
        toNickname is! String ||
        rawQuestions is! List ||
        rawStatus is! String ||
        rawCreatedAt is! Timestamp ||
        (rawCompletedAt != null && rawCompletedAt is! Timestamp)) {
      throw FormatException('Challenge ${document.id} has invalid data.');
    }

    ChallengeStatus? status;
    for (final value in ChallengeStatus.values) {
      if (value.name == rawStatus) {
        status = value;
        break;
      }
    }
    if (status == null) {
      throw FormatException('Challenge ${document.id} has an invalid status.');
    }
    if (rawQuestions.length < 5 || rawQuestions.length > 50) {
      throw FormatException(
        'Challenge ${document.id} must contain 5–50 questions.',
      );
    }
    final questions = <Question>[];
    for (final rawQuestion in rawQuestions) {
      if (rawQuestion is! Map) {
        throw FormatException(
          'Challenge ${document.id} has an invalid question.',
        );
      }
      try {
        questions.add(Question.fromMap(Map<String, Object?>.from(rawQuestion)));
      } on TypeError catch (error) {
        throw FormatException(
          'Challenge ${document.id} has an invalid question: $error',
        );
      }
    }

    return Challenge(
      id: document.id,
      fromUid: fromUid,
      fromNickname: fromNickname,
      toUid: toUid,
      toNickname: toNickname,
      questions: List.unmodifiable(questions),
      status: status,
      fromScore: _optionalInt(data['fromScore']),
      fromTimeMs: _optionalInt(data['fromTimeMs']),
      toScore: _optionalInt(data['toScore']),
      toTimeMs: _optionalInt(data['toTimeMs']),
      createdAt: rawCreatedAt.toDate(),
      completedAt: (rawCompletedAt as Timestamp?)?.toDate(),
    );
  }

  static int? _optionalInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    throw const FormatException('Challenge scores must be integers.');
  }

  static bool _sameQuestions(List<Question> first, List<Question> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      final left = first[index];
      final right = second[index];
      if (left.id != right.id ||
          left.categoryId != right.categoryId ||
          left.difficulty != right.difficulty ||
          left.text != right.text ||
          left.correctAnswer != right.correctAnswer ||
          left.incorrectAnswers.length != right.incorrectAnswers.length) {
        return false;
      }
      for (var answer = 0; answer < left.incorrectAnswers.length; answer++) {
        if (left.incorrectAnswers[answer] != right.incorrectAnswers[answer]) {
          return false;
        }
      }
    }
    return true;
  }

  static bool _answersMatchChallenge(
    MatchResult result,
    List<Question> questions,
  ) {
    if (result.answers.length != questions.length) return false;
    for (var index = 0; index < questions.length; index++) {
      if (result.answers[index].questionId != questions[index].id) {
        return false;
      }
    }
    return true;
  }
}

class UnavailableFriendChallengeRepository
    implements FriendChallengeRepository {
  const UnavailableFriendChallengeRepository();

  StateError _unavailable() =>
      StateError('Friend challenges require Firebase to be configured.');

  @override
  Future<List<PlayerProfile>> searchPlayers({
    required String nicknamePrefix,
    required String excludingUid,
  }) => Future<List<PlayerProfile>>.error(_unavailable());

  @override
  Future<Challenge> createChallenge({
    required PlayerProfile fromPlayer,
    required PlayerProfile toPlayer,
    required List<Question> questions,
  }) => Future<Challenge>.error(_unavailable());

  @override
  Future<Challenge?> getChallenge(String id) =>
      Future<Challenge?>.error(_unavailable());

  @override
  Future<List<Challenge>> getSentChallenges(String playerUid) =>
      Future<List<Challenge>>.error(_unavailable());

  @override
  Future<List<Challenge>> getReceivedChallenges(String playerUid) =>
      Future<List<Challenge>>.error(_unavailable());
}
