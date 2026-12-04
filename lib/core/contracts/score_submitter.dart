import 'models/match_result.dart';

/// Queues a finished match's score for the online leaderboards.
/// Owner: Part 4. Used by Part 3.
///
/// Part 3 saves the match itself (in `matches` / `match_answers`) before calling [submit].
/// [submit] works offline: the score waits in a local queue until it can be uploaded,
/// and submitting the same match twice never counts it twice.
abstract interface class ScoreSubmitter {
  Future<void> submit(MatchResult result);
}
