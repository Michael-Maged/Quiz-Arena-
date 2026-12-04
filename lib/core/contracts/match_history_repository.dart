import 'models/enums.dart';

/// A short summary of one finished match, for lists and charts.
class MatchSummary {
  const MatchSummary({
    required this.matchId,
    required this.mode,
    required this.categoryId,
    required this.score,
    required this.correctCount,
    required this.questionCount,
    required this.finishedAt,
  });

  final String matchId;
  final GameMode mode;
  final int? categoryId;
  final int score;
  final int correctCount;
  final int questionCount;
  final DateTime finishedAt;

  /// 0.0–1.0
  double get accuracy => questionCount == 0 ? 0 : correctCount / questionCount;
}

/// How well the player does in one category.
class CategoryAccuracy {
  const CategoryAccuracy({
    required this.categoryId,
    required this.categoryName,
    required this.correct,
    required this.total,
  });

  /// `null` for matches without a category (packs, mixed questions).
  final int? categoryId;
  final String categoryName;
  final int correct;
  final int total;

  /// 0.0–1.0
  double get accuracy => total == 0 ? 0 : correct / total;
}

/// Reads the player's match history (Part 3's `matches` tables, read-only).
/// Owner: Part 4. Used by Part 1 (day streak) and Part 4 (history and charts).
abstract interface class MatchHistoryRepository {
  /// Most recent first.
  Future<List<MatchSummary>> recentMatches({required String playerUid, int limit = 50});

  /// The local calendar days on which the player finished at least one match.
  Future<Set<DateTime>> playedDays({required String playerUid});

  Future<List<CategoryAccuracy>> accuracyByCategory({required String playerUid});
}
