import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/challenge_repository.dart';
import 'package:quiz_arena/core/contracts/models/challenge.dart';
import 'package:quiz_arena/core/contracts/models/enums.dart';
import 'package:quiz_arena/core/contracts/models/game_config.dart';
import 'package:quiz_arena/core/contracts/models/match_result.dart';
import 'package:quiz_arena/core/contracts/models/player_profile.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/challenges/repositories/firestore_friend_challenge_repository.dart';
import 'package:quiz_arena/features/challenges/sync/challenge_result_sync_service.dart';
import 'package:quiz_arena/features/challenges/sync/pending_challenge_results_store.dart';
import 'package:quiz_arena/features/challenges/sync/pending_challenge_results_tables.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

List<Question> _questions() => [
  for (var index = 0; index < 5; index++)
    Question(
      id: 'question-$index',
      text: 'Question $index?',
      correctAnswer: 'Correct $index',
      incorrectAnswers: ['Wrong $index A', 'Wrong $index B', 'Wrong $index C'],
    ),
];

MatchResult _result(Challenge challenge) => MatchResult(
  matchId: 'match-from',
  config: GameConfig(
    mode: GameMode.challenge,
    questionCount: challenge.questions.length,
    presetQuestions: challenge.questions,
    challengeId: challenge.id,
  ),
  playerUid: challenge.fromUid,
  playerName: challenge.fromNickname,
  score: 9,
  answers: [
    for (final question in challenge.questions)
      AnswerRecord(
        questionId: question.id,
        questionText: question.text,
        correctAnswer: question.correctAnswer,
        chosenAnswer: question.correctAnswer,
        isCorrect: true,
        timeTakenMs: 1000,
        points: 1,
      ),
  ],
  finishedAt: DateTime.utc(2026, 12, 16),
);

class _LoseFirstResponse implements ChallengeRepository {
  _LoseFirstResponse(this.delegate);

  final ChallengeRepository delegate;
  bool loseNextResponse = true;

  @override
  Future<void> submitChallengeResult(
    String challengeId,
    MatchResult result,
  ) async {
    await delegate.submitChallengeResult(challengeId, result);
    if (loseNextResponse) {
      loseNextResponse = false;
      throw Exception('response lost after server commit');
    }
  }
}

void main() {
  setUpAll(sqfliteFfiInit);

  late FakeFirebaseFirestore firestore;
  late AppDatabase database;
  late PendingChallengeResultsStore store;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    )..registerTables(pendingChallengeResultsTables);
    store = PendingChallengeResultsStore(database);
  });

  tearDown(() async {
    await database.close();
    await firestore.clearPersistence();
  });

  test(
    'keeps an offline result and retries safely after a lost response',
    () async {
      final remote = FirestoreFriendChallengeRepository(firestore);
      final challenge = await remote.createChallenge(
        fromPlayer: const PlayerProfile(uid: 'from-1', nickname: 'Sara'),
        toPlayer: const PlayerProfile(uid: 'to-1', nickname: 'Omar'),
        questions: _questions(),
      );
      final result = _result(challenge);
      final sync = ChallengeResultSyncService(
        store: store,
        uploader: _LoseFirstResponse(remote),
      );

      await sync.submitChallengeResult(challenge.id, result);
      await sync.syncNow();

      var pending = await store.oldestFirst();
      expect(pending, hasLength(1));
      expect(pending.single.result.matchId, result.matchId);
      expect(pending.single.attempts, 1);
      expect(pending.single.lastError, contains('response lost'));
      var stored =
          (await firestore.collection('challenges').doc(challenge.id).get())
              .data()!;
      expect(stored['status'], ChallengeStatus.pending.name);
      expect(stored['fromScore'], result.score);

      await sync.syncNow();

      pending = await store.oldestFirst();
      stored =
          (await firestore.collection('challenges').doc(challenge.id).get())
              .data()!;
      expect(pending, isEmpty);
      expect(stored['status'], ChallengeStatus.pending.name);
      expect(stored['fromScore'], result.score);
    },
  );

  test(
    'stores one first result per player and challenge when offline',
    () async {
      final challenge = Challenge(
        id: 'offline-1',
        fromUid: 'from-1',
        fromNickname: 'Sara',
        toUid: 'to-1',
        toNickname: 'Omar',
        questions: _questions(),
        status: ChallengeStatus.waitingForSender,
        createdAt: DateTime.utc(2026, 12, 16),
      );
      final first = _result(challenge);
      final duplicate = MatchResult(
        matchId: 'another-match',
        config: first.config,
        playerUid: first.playerUid,
        playerName: first.playerName,
        score: 2,
        answers: first.answers,
        finishedAt: first.finishedAt.add(const Duration(seconds: 1)),
      );
      final sync = ChallengeResultSyncService(store: store, uploader: null);
      final incomplete = MatchResult(
        matchId: 'incomplete-match',
        config: first.config,
        playerUid: first.playerUid,
        playerName: first.playerName,
        score: first.score,
        answers: first.answers.take(4).toList(),
        finishedAt: first.finishedAt,
      );

      await expectLater(
        sync.submitChallengeResult(challenge.id, incomplete),
        throwsStateError,
      );
      expect(await store.count(), 0);

      await sync.submitChallengeResult(challenge.id, first);
      await sync.submitChallengeResult(challenge.id, duplicate);

      final pending = await store.oldestFirst();
      expect(pending, hasLength(1));
      expect(pending.single.result.matchId, first.matchId);
      expect(pending.single.result.score, first.score);
    },
  );
}
