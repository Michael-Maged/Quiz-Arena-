/// Which leaderboard to show.
enum LeaderboardScope {
  /// All-time: the sum of every counted score (`totalScore`).
  global,

  /// This ISO week: each player's best single score (`bestScore`).
  weekly,
}

/// One player on a leaderboard.
class LeaderboardEntry {
  const LeaderboardEntry({required this.uid, required this.nickname, required this.score});

  final String uid;
  final String nickname;

  /// `totalScore` on the global board, `bestScore` on a weekly board.
  final int score;
}

/// A player and their position (1 = first).
class RankedEntry {
  const RankedEntry({required this.rank, required this.entry});

  final int rank;
  final LeaderboardEntry entry;
}

/// Reads the online leaderboards. Owner: Part 4.
abstract interface class LeaderboardRepository {
  /// The best [limit] players, best first.
  Future<List<LeaderboardEntry>> top({
    required LeaderboardScope scope,
    required String weekId,
    int limit = 50,
  });

  /// The player's own entry and rank, or `null` if they have no score on this board.
  Future<RankedEntry?> rankOf({
    required LeaderboardScope scope,
    required String weekId,
    required String uid,
  });
}

/// Used while Firebase is not configured: every board is empty.
class EmptyLeaderboardRepository implements LeaderboardRepository {
  const EmptyLeaderboardRepository();

  @override
  Future<List<LeaderboardEntry>> top({
    required LeaderboardScope scope,
    required String weekId,
    int limit = 50,
  }) async =>
      const [];

  @override
  Future<RankedEntry?> rankOf({
    required LeaderboardScope scope,
    required String weekId,
    required String uid,
  }) async =>
      null;
}
