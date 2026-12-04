import '../contracts/contracts.dart';

/// Keeps challenge results in memory; a second result for the same challenge is
/// rejected, like the real one. Replaced by Part 5's Firestore version.
class FakeChallengeRepository implements ChallengeRepository {
  final results = <String, MatchResult>{};

  @override
  Future<void> submitChallengeResult(String challengeId, MatchResult result) async {
    if (results.containsKey(challengeId)) {
      throw StateError('Only your first attempt counts.');
    }
    results[challengeId] = result;
  }
}
