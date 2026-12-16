import '../../../core/contracts/models/challenge.dart';

enum ChallengeWinner { sender, recipient, draw }

ChallengeWinner compareChallengeResults({
  required int senderScore,
  required int senderTimeMs,
  required int recipientScore,
  required int recipientTimeMs,
}) {
  if (senderScore > recipientScore) return ChallengeWinner.sender;
  if (recipientScore > senderScore) return ChallengeWinner.recipient;
  if (senderTimeMs < recipientTimeMs) return ChallengeWinner.sender;
  if (recipientTimeMs < senderTimeMs) return ChallengeWinner.recipient;
  return ChallengeWinner.draw;
}

ChallengeWinner? winnerForChallenge(Challenge challenge) {
  final senderScore = challenge.fromScore;
  final senderTimeMs = challenge.fromTimeMs;
  final recipientScore = challenge.toScore;
  final recipientTimeMs = challenge.toTimeMs;
  if (senderScore == null ||
      senderTimeMs == null ||
      recipientScore == null ||
      recipientTimeMs == null) {
    return null;
  }
  return compareChallengeResults(
    senderScore: senderScore,
    senderTimeMs: senderTimeMs,
    recipientScore: recipientScore,
    recipientTimeMs: recipientTimeMs,
  );
}

String challengeWinnerLabel(Challenge challenge, String currentPlayerUid) {
  final winner = winnerForChallenge(challenge);
  if (winner == null) return 'Result unavailable';
  if (winner == ChallengeWinner.draw) return 'Draw';

  final currentPlayerWon =
      (currentPlayerUid == challenge.fromUid &&
          winner == ChallengeWinner.sender) ||
      (currentPlayerUid == challenge.toUid &&
          winner == ChallengeWinner.recipient);
  if (currentPlayerWon) return 'You won';
  final winnerNickname = winner == ChallengeWinner.sender
      ? challenge.fromNickname
      : challenge.toNickname;
  return '$winnerNickname won';
}
