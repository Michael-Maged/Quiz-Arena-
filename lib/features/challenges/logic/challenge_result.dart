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
