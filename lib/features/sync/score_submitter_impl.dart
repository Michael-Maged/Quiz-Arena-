import 'dart:async';

import '../../core/contracts/contracts.dart';
import 'pending_score.dart';
import 'sync_service.dart';
import 'week_id.dart';

/// The real [ScoreSubmitter]: queues the score locally (works offline), then asks
/// [SyncService] to upload it.
///
/// Skipped (nothing queued):
/// - modes that don't count for the leaderboards (only solo and daily do);
/// - guests and matches without a signed-in player (the rules don't let them write).
class ScoreSubmitterImpl implements ScoreSubmitter {
  ScoreSubmitterImpl({required this._sync, required this._auth});

  final SyncService _sync;
  final AuthRepository _auth;

  @override
  Future<void> submit(MatchResult result) async {
    if (!result.config.mode.countsForLeaderboard) return;
    final uid = result.playerUid;
    if (uid == null) return;
    final player = _auth.currentPlayer;
    if (player != null && player.uid == uid && player.isGuest) return;

    final playedAt = result.finishedAt.toLocal();
    await _sync.enqueue(
      PendingScore(
        matchId: result.matchId,
        playerUid: uid,
        nickname: player?.uid == uid ? player!.nickname : result.playerName,
        score: result.score,
        mode: result.config.mode.name,
        weekId: isoWeekId(playedAt), // the week it was PLAYED, not uploaded
        createdAt: playedAt,
      ),
    );
    // Don't make the results screen wait for the network.
    unawaited(_sync.syncNow());
  }
}
