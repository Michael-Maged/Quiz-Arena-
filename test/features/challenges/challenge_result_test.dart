import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/challenges/logic/challenge_result.dart';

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
}
