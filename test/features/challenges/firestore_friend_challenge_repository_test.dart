import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/challenge.dart';
import 'package:quiz_arena/core/contracts/models/enums.dart';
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
