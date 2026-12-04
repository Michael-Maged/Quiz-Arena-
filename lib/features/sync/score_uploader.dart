import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'pending_score.dart';

/// What happened to an upload.
enum UploadOutcome {
  /// The score was added to the leaderboards now.
  counted,

  /// The score had already been counted before (a retry). Nothing was added.
  alreadyCounted,
}

/// Uploads one queued score to the online leaderboards.
abstract interface class ScoreUploader {
  /// Throws if the upload failed (no internet, permission denied, ...).
  Future<UploadOutcome> upload(PendingScore score);
}

/// Uploads to Firestore in **one transaction**, so a score is counted exactly once
/// however many times it is sent:
///
/// ```
/// scores/{matchId}                            "already counted" marker
/// leaderboards/global/entries/{uid}           totalScore + score, gamesPlayed + 1
/// leaderboards/weekly_{weekId}/entries/{uid}  bestScore = max(old, score)
/// ```
/// Each entry stores lastMatchId, so irestore.rules can check that the new totals match
/// the marker created in the same transaction.
///
/// If the marker exists, the transaction changes nothing. Otherwise it writes the
/// marker and the totals together. If two devices race, Firestore retries the
/// transaction that lost, which then sees the marker.
class FirestoreScoreUploader implements ScoreUploader {
  FirestoreScoreUploader(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _marker(String matchId) =>
      _firestore.collection('scores').doc(matchId);

  DocumentReference<Map<String, dynamic>> _globalEntry(String uid) =>
      _firestore.collection('leaderboards').doc('global').collection('entries').doc(uid);

  DocumentReference<Map<String, dynamic>> _weeklyEntry(String weekId, String uid) => _firestore
      .collection('leaderboards')
      .doc('weekly_$weekId')
      .collection('entries')
      .doc(uid);

  @override
  Future<UploadOutcome> upload(PendingScore score) {
    final marker = _marker(score.matchId);
    final global = _globalEntry(score.playerUid);
    final weekly = _weeklyEntry(score.weekId, score.playerUid);

    return _firestore.runTransaction((tx) async {
      // A transaction must do all its reads before any write.
      final markerSnap = await tx.get(marker);
      if (markerSnap.exists) return UploadOutcome.alreadyCounted;
      final globalSnap = await tx.get(global);
      final weeklySnap = await tx.get(weekly);

      // Totals are computed from what the transaction read. If another device changes
      // the entry before this commits, Firestore re-runs the transaction with fresh data.
      final oldTotal = (globalSnap.data()?['totalScore'] as num?)?.toInt() ?? 0;
      final oldGames = (globalSnap.data()?['gamesPlayed'] as num?)?.toInt() ?? 0;
      final oldBest = (weeklySnap.data()?['bestScore'] as num?)?.toInt();
      final now = FieldValue.serverTimestamp();

      tx.set(marker, {
        'uid': score.playerUid,
        'score': score.score,
        'mode': score.mode,
        'weekId': score.weekId,
        'createdAt': Timestamp.fromDate(score.createdAt),
      });
      tx.set(
        global,
        {
          'nickname': score.nickname,
          'lastMatchId': score.matchId,
          'totalScore': oldTotal + score.score,
          'gamesPlayed': oldGames + 1,
          'updatedAt': now,
        },
        SetOptions(merge: true),
      );
      tx.set(
        weekly,
        {
          'nickname': score.nickname,
          'lastMatchId': score.matchId,
          'bestScore': oldBest == null ? score.score : max(oldBest, score.score),
          'updatedAt': now,
        },
        SetOptions(merge: true),
      );
      return UploadOutcome.counted;
    });
  }
}
