import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/challenge.dart';
import 'package:quiz_arena/core/contracts/models/question.dart';
import 'package:quiz_arena/features/challenges/logic/challenge_result.dart';

Challenge _challenge({
  int? fromScore,
  int? fromTimeMs,
  int? toScore,
  int? toTimeMs,
}) => Challenge(
  id: 'challenge-1',
  fromUid: 'sender',
  fromNickname: 'Sara',
  toUid: 'recipient',
  toNickname: 'Omar',
  questions: const <Question>[],
  status: ChallengeStatus.completed,
  fromScore: fromScore,
  fromTimeMs: fromTimeMs,
  toScore: toScore,
  toTimeMs: toTimeMs,
  createdAt: DateTime.utc(2026, 12, 16),
);

void main() {
  test('higher score wins even when that player took longer', () {
    expect(
      compareChallengeResults(
        senderScore: 8,
        senderTimeMs: 120000,
        recipientScore: 7,
        recipientTimeMs: 60000,
      ),
      ChallengeWinner.sender,
    );
    expect(
      compareChallengeResults(
        senderScore: 7,
        senderTimeMs: 60000,
        recipientScore: 8,
        recipientTimeMs: 120000,
      ),
      ChallengeWinner.recipient,
    );
  });

  test('equal scores are decided by lower total time', () {
    expect(
      compareChallengeResults(
        senderScore: 7,
        senderTimeMs: 60000,
        recipientScore: 7,
        recipientTimeMs: 70000,
      ),
      ChallengeWinner.sender,
    );
    expect(
      compareChallengeResults(
        senderScore: 7,
        senderTimeMs: 70000,
        recipientScore: 7,
        recipientTimeMs: 60000,
      ),
      ChallengeWinner.recipient,
    );
  });

  test('equal scores and times produce a draw', () {
    expect(
      compareChallengeResults(
        senderScore: 7,
        senderTimeMs: 60000,
        recipientScore: 7,
        recipientTimeMs: 60000,
      ),
      ChallengeWinner.draw,
    );
  });

  test('challenge summaries require both complete results', () {
    final challenge = _challenge(
      fromScore: 7,
      fromTimeMs: 60000,
      toScore: 7,
      toTimeMs: 60000,
    );

    expect(winnerForChallenge(challenge), ChallengeWinner.draw);
    expect(challengeWinnerLabel(challenge, 'sender'), 'Draw');
    expect(
      winnerForChallenge(_challenge(fromScore: 7, fromTimeMs: 60000)),
      isNull,
    );
    expect(
      challengeWinnerLabel(
        _challenge(fromScore: 7, fromTimeMs: 60000),
        'sender',
      ),
      'Result unavailable',
    );
  });
}
