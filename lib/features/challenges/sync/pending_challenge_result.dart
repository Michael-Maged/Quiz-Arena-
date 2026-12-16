import 'dart:convert';

import '../../../core/contracts/models/match_result.dart';

class PendingChallengeResult {
  const PendingChallengeResult({
    required this.challengeId,
    required this.playerUid,
    required this.result,
    this.attempts = 0,
    this.lastError,
  });

  final String challengeId;
  final String playerUid;
  final MatchResult result;
  final int attempts;
  final String? lastError;

  Map<String, Object?> toRow() => {
    'challenge_id': challengeId,
    'player_uid': playerUid,
    'result_json': jsonEncode(result.toMap()),
    'created_at': result.finishedAt.millisecondsSinceEpoch,
    'attempts': attempts,
    'last_error': lastError,
  };

  factory PendingChallengeResult.fromRow(Map<String, Object?> row) {
    final challengeId = row['challenge_id'];
    final playerUid = row['player_uid'];
    final encodedResult = row['result_json'];
    if (challengeId is! String ||
        playerUid is! String ||
        encodedResult is! String) {
      throw const FormatException('Pending challenge result has invalid data.');
    }

    final decodedResult = jsonDecode(encodedResult);
    if (decodedResult is! Map) {
      throw const FormatException('Pending challenge result is invalid JSON.');
    }
    final result = MatchResult.fromMap(
      Map<String, Object?>.from(decodedResult),
    );
    if (result.playerUid != playerUid ||
        result.config.challengeId != challengeId) {
      throw const FormatException(
        'Pending challenge result does not match its queue entry.',
      );
    }

    return PendingChallengeResult(
      challengeId: challengeId,
      playerUid: playerUid,
      result: result,
      attempts: row['attempts'] as int,
      lastError: row['last_error'] as String?,
    );
  }
}
