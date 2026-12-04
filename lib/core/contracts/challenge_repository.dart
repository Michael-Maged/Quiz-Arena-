import 'models/match_result.dart';

/// Friend challenges. Owner: Part 5. Used by Part 3.
abstract interface class ChallengeRepository {
  /// Saves the player's result for a challenge. Only the first completed attempt counts;
  /// later attempts are rejected. Works offline (sent when the connection returns).
  Future<void> submitChallengeResult(String challengeId, MatchResult result);
}
