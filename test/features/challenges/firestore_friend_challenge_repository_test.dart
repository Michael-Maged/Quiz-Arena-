import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/challenge.dart';
import 'package:quiz_arena/core/contracts/models/enums.dart';
import 'package:quiz_arena/core/contracts/models/game_config.dart';
import 'package:quiz_arena/core/contracts/models/match_result.dart';
import 'package:quiz_arena/core/contracts/models/player_profile.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/features/challenges/repositories/firestore_friend_challenge_repository.dart';

List<Question> _questions() => [
  for (var index = 0; index < 5; index++)
    Question(
      id: 'question-$index',
      categoryId: 17,
      difficulty: Difficulty.hard,
      text: 'Question $index?',
      correctAnswer: 'Correct $index',
      incorrectAnswers: ['Wrong $index A', 'Wrong $index B', 'Wrong $index C'],
    ),
];

MatchResult _result(
  Challenge challenge, {
  required String playerUid,
  required int score,
  int? answerCount,
  List<Question>? presetQuestions,
}) {
  final answers = challenge.questions
      .take(answerCount ?? challenge.questions.length)
      .map(
        (question) => AnswerRecord(
          questionId: question.id,
          questionText: question.text,
          correctAnswer: question.correctAnswer,
          chosenAnswer: question.correctAnswer,
          isCorrect: true,
          timeTakenMs: 1000,
          points: 1,
        ),
      )
      .toList();
  return MatchResult(
    matchId: 'match-$playerUid',
    config: GameConfig(
      mode: GameMode.challenge,
      questionCount: challenge.questions.length,
      presetQuestions: presetQuestions ?? challenge.questions,
      challengeId: challenge.id,
    ),
    playerUid: playerUid,
    playerName: playerUid,
    score: score,
    answers: answers,
    finishedAt: DateTime.utc(2026, 12, 16),
  );
}

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreFriendChallengeRepository repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = FirestoreFriendChallengeRepository(firestore);
  });

  tearDown(() => firestore.clearPersistence());

  test('creates a challenge with the exact selected questions', () async {
    final questions = _questions();
    final challenge = await repository.createChallenge(
      fromPlayer: const PlayerProfile(uid: 'from-1', nickname: 'Sara'),
      toPlayer: const PlayerProfile(uid: 'to-1', nickname: 'Omar'),
      questions: questions,
    );
    final stored =
        (await firestore.collection('challenges').doc(challenge.id).get())
            .data()!;

    expect(challenge.status, ChallengeStatus.waitingForSender);
    expect(challenge.fromUid, 'from-1');
    expect(challenge.toUid, 'to-1');
    expect(stored['status'], 'waitingForSender');
    expect(stored['questions'], [
      for (final question in questions) question.toMap(),
    ]);
    expect(stored['createdAt'], isA<Timestamp>());
    expect(
      (await repository.getSentChallenges('from-1')).single.id,
      challenge.id,
    );
  });

  test('received list excludes sender-only challenges', () async {
    Future<void> seed(String id, String status, DateTime createdAt) async {
      await firestore.collection('challenges').doc(id).set({
        'fromUid': 'from-$id',
        'fromNickname': 'Sender$id',
        'toUid': 'recipient-1',
        'toNickname': 'Receiver',
        'questions': [for (final question in _questions()) question.toMap()],
        'status': status,
        'createdAt': Timestamp.fromDate(createdAt),
      });
    }

    await seed('waiting', 'waitingForSender', DateTime.utc(2026, 12, 14));
    await seed('pending', 'pending', DateTime.utc(2026, 12, 15));
    await seed('completed', 'completed', DateTime.utc(2026, 12, 16));

    final received = await repository.getReceivedChallenges('recipient-1');

    expect(received.map((challenge) => challenge.id), ['completed', 'pending']);
    expect(received.last.fromNickname, 'Senderpending');
    expect(received.last.questions, hasLength(5));
  });

  test('submits sender and recipient results as one-way transitions', () async {
    final challenge = await repository.createChallenge(
      fromPlayer: const PlayerProfile(uid: 'from-1', nickname: 'Sara'),
      toPlayer: const PlayerProfile(uid: 'to-1', nickname: 'Omar'),
      questions: _questions(),
    );

    await repository.submitChallengeResult(
      challenge.id,
      _result(challenge, playerUid: 'from-1', score: 9),
    );
    var stored =
        (await firestore.collection('challenges').doc(challenge.id).get())
            .data()!;
    expect(stored['status'], ChallengeStatus.pending.name);
    expect(stored['fromScore'], 9);
    expect(stored['fromTimeMs'], 5000);
    expect(stored.containsKey('toScore'), isFalse);

    await repository.submitChallengeResult(
      challenge.id,
      _result(challenge, playerUid: 'to-1', score: 8),
    );
    stored = (await firestore.collection('challenges').doc(challenge.id).get())
        .data()!;
    expect(stored['status'], ChallengeStatus.completed.name);
    expect(stored['fromScore'], 9);
    expect(stored['toScore'], 8);
    expect(stored['toTimeMs'], 5000);
    expect(stored['completedAt'], isA<Timestamp>());
  });

  test(
    'rejects repeat attempts and recipient attempts before sender',
    () async {
      final challenge = await repository.createChallenge(
        fromPlayer: const PlayerProfile(uid: 'from-1', nickname: 'Sara'),
        toPlayer: const PlayerProfile(uid: 'to-1', nickname: 'Omar'),
        questions: _questions(),
      );
      final senderResult = _result(challenge, playerUid: 'from-1', score: 9);
      final recipientResult = _result(challenge, playerUid: 'to-1', score: 8);

      await expectLater(
        repository.submitChallengeResult(challenge.id, recipientResult),
        throwsA(isA<StateError>()),
      );
      await repository.submitChallengeResult(challenge.id, senderResult);
      await repository.submitChallengeResult(challenge.id, senderResult);
      await expectLater(
        repository.submitChallengeResult(
          challenge.id,
          _result(challenge, playerUid: 'from-1', score: 10),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Only your first attempt counts'),
          ),
        ),
      );
      await repository.submitChallengeResult(challenge.id, recipientResult);
      await repository.submitChallengeResult(challenge.id, recipientResult);
      await expectLater(
        repository.submitChallengeResult(
          challenge.id,
          _result(challenge, playerUid: 'to-1', score: 7),
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Only your first attempt counts'),
          ),
        ),
      );
    },
  );

  test(
    'rejects outsiders and incomplete games without storing a result',
    () async {
      final challenge = await repository.createChallenge(
        fromPlayer: const PlayerProfile(uid: 'from-1', nickname: 'Sara'),
        toPlayer: const PlayerProfile(uid: 'to-1', nickname: 'Omar'),
        questions: _questions(),
      );

      await expectLater(
        repository.submitChallengeResult(
          challenge.id,
          _result(challenge, playerUid: 'outsider', score: 9),
        ),
        throwsA(isA<StateError>()),
      );
      final mismatchedQuestions = [
        Question(
          id: challenge.questions.first.id,
          categoryId: challenge.questions.first.categoryId,
          difficulty: challenge.questions.first.difficulty,
          text: 'Different question?',
          correctAnswer: challenge.questions.first.correctAnswer,
          incorrectAnswers: challenge.questions.first.incorrectAnswers,
        ),
        ...challenge.questions.skip(1),
      ];
      await expectLater(
        repository.submitChallengeResult(
          challenge.id,
          _result(
            challenge,
            playerUid: 'from-1',
            score: 9,
            presetQuestions: mismatchedQuestions,
          ),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repository.submitChallengeResult(
          challenge.id,
          _result(challenge, playerUid: 'from-1', score: 9, answerCount: 4),
        ),
        throwsA(isA<StateError>()),
      );

      final stored =
          (await firestore.collection('challenges').doc(challenge.id).get())
              .data()!;
      expect(stored['status'], ChallengeStatus.waitingForSender.name);
      expect(stored.containsKey('fromScore'), isFalse);
    },
  );

  test(
    'rejects self-challenges, guests, and question counts outside the limit',
    () async {
      const sender = PlayerProfile(uid: 'same', nickname: 'Sara');
      await expectLater(
        repository.createChallenge(
          fromPlayer: sender,
          toPlayer: sender,
          questions: _questions(),
        ),
        throwsArgumentError,
      );
      await expectLater(
        repository.createChallenge(
          fromPlayer: const PlayerProfile(
            uid: 'guest',
            nickname: 'Guest',
            isGuest: true,
          ),
          toPlayer: const PlayerProfile(uid: 'friend', nickname: 'Friend'),
          questions: _questions(),
        ),
        throwsStateError,
      );
      await expectLater(
        repository.createChallenge(
          fromPlayer: const PlayerProfile(uid: 'from', nickname: 'Sara'),
          toPlayer: const PlayerProfile(uid: 'to', nickname: 'Omar'),
          questions: _questions().take(4).toList(),
        ),
        throwsArgumentError,
      );
      expect((await firestore.collection('challenges').get()).docs, isEmpty);
    },
  );
}
