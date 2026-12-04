import '../contracts/contracts.dart';

/// Returns a few made-up matches. Replaced by Part 4's SQLite version.
class FakeMatchHistoryRepository implements MatchHistoryRepository {
  FakeMatchHistoryRepository({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;

  List<MatchSummary> get _matches => [
        for (var i = 0; i < 6; i++)
          MatchSummary(
            matchId: 'fake-match-$i',
            mode: GameMode.solo,
            categoryId: i.isEven ? 9 : 17,
            score: 600 + i * 120,
            correctCount: 5 + i % 4,
            questionCount: 10,
            finishedAt: _now.subtract(Duration(days: i)),
          ),
      ];

  @override
  Future<List<MatchSummary>> recentMatches({required String playerUid, int limit = 50}) async =>
      _matches.take(limit).toList();

  @override
  Future<Set<DateTime>> playedDays({required String playerUid}) async => {
        for (final m in _matches)
          DateTime(m.finishedAt.year, m.finishedAt.month, m.finishedAt.day),
      };

  @override
  Future<List<CategoryAccuracy>> accuracyByCategory({required String playerUid}) async => const [
        CategoryAccuracy(categoryId: 9, categoryName: 'General Knowledge', correct: 21, total: 30),
        CategoryAccuracy(categoryId: 17, categoryName: 'Science & Nature', correct: 18, total: 30),
      ];
}
