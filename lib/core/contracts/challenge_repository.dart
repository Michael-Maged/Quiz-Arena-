import 'models/match_result.dart';

/// Friend challenges. Owner: Part 5. Used by Part 3.
abstract interface class ChallengeRepository {
  /// Saves a completed challenge attempt. Only the first attempt counts;
  /// later attempts are rejected. The real repository persists results locally
  /// and retries them after connectivity returns.
  Future<void> submitChallengeResult(String challengeId, MatchResult result);
}
