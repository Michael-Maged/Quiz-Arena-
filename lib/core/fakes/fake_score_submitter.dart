import '../contracts/contracts.dart';

/// Remembers submitted results in memory. Replaced by Part 4's queue + sync version.
class FakeScoreSubmitter implements ScoreSubmitter {
  final submitted = <MatchResult>[];

  @override
  Future<void> submit(MatchResult result) async {
    if (submitted.any((r) => r.matchId == result.matchId)) return;
    submitted.add(result);
  }
}
