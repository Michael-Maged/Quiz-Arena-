import 'package:cloud_firestore/cloud_firestore.dart';

import '../repositories/leaderboard_repository.dart';

/// Reads the leaderboards written by `FirestoreScoreUploader`:
/// ```
/// leaderboards/global/entries/{uid}           { nickname, totalScore, gamesPlayed }
/// leaderboards/weekly_{weekId}/entries/{uid}  { nickname, bestScore }
/// ```
class FirestoreLeaderboardRepository implements LeaderboardRepository {
  FirestoreLeaderboardRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _entries(LeaderboardScope scope, String weekId) =>
      _firestore
          .collection('leaderboards')
          .doc(scope == LeaderboardScope.global ? 'global' : 'weekly_$weekId')
          .collection('entries');

  static String _scoreField(LeaderboardScope scope) =>
      scope == LeaderboardScope.global ? 'totalScore' : 'bestScore';

  LeaderboardEntry _toEntry(DocumentSnapshot<Map<String, dynamic>> doc, String field) {
    final data = doc.data() ?? const {};
    return LeaderboardEntry(
      uid: doc.id,
      nickname: data['nickname'] as String? ?? 'Player',
      score: (data[field] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<List<LeaderboardEntry>> top({
    required LeaderboardScope scope,
    required String weekId,
    int limit = 50,
  }) async {
    final field = _scoreField(scope);
    final snapshot =
        await _entries(scope, weekId).orderBy(field, descending: true).limit(limit).get();
    return snapshot.docs.map((doc) => _toEntry(doc, field)).toList();
  }

  @override
  Future<RankedEntry?> rankOf({
    required LeaderboardScope scope,
    required String weekId,
    required String uid,
  }) async {
    final field = _scoreField(scope);
    final entries = _entries(scope, weekId);
    final doc = await entries.doc(uid).get();
    if (!doc.exists) return null;

    final entry = _toEntry(doc, field);
    // Rank = 1 + how many players have a higher score. A count query reads no documents.
    final higher = await entries.where(field, isGreaterThan: entry.score).count().get();
    return RankedEntry(rank: (higher.count ?? 0) + 1, entry: entry);
  }
}
