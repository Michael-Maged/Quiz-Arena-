/// One row of `pending_scores`: a score waiting to be uploaded.
class PendingScore {
  const PendingScore({
    required this.matchId,
    required this.playerUid,
    required this.nickname,
    required this.score,
    required this.mode,
    required this.weekId,
    required this.createdAt,
    this.attempts = 0,
    this.lastError,
  });

  final String matchId;
  final String playerUid;
  final String nickname;
  final int score;

  /// `GameMode.name` of the match.
  final String mode;

  /// The ISO week the match was played, e.g. `2026-W49`.
  final String weekId;

  /// When the match was played.
  final DateTime createdAt;

  /// Failed upload attempts so far.
  final int attempts;
  final String? lastError;

  Map<String, Object?> toRow() => {
        'match_id': matchId,
        'player_uid': playerUid,
        'nickname': nickname,
        'score': score,
        'mode': mode,
        'week_id': weekId,
        'created_at': createdAt.millisecondsSinceEpoch,
        'attempts': attempts,
        'last_error': lastError,
      };

  factory PendingScore.fromRow(Map<String, Object?> row) => PendingScore(
        matchId: row['match_id'] as String,
        playerUid: row['player_uid'] as String,
        nickname: row['nickname'] as String,
        score: row['score'] as int,
        mode: row['mode'] as String,
        weekId: row['week_id'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
        attempts: row['attempts'] as int,
        lastError: row['last_error'] as String?,
      );
}
