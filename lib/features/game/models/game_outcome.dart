import '../../../core/contracts/contracts.dart';
import 'finish_status.dart';

/// Everything a finished match produced: one [MatchResult] per player.
///
/// Passed as the `extra` of the `/results` route. Solo, daily, challenge and pack
/// games have one result; pass-and-play has one for each of the 2–4 players. All the
/// results of a match share the same `matchId`.
class GameOutcome {
  GameOutcome({
    required this.config,
    required List<MatchResult> results,
    required this.startedAt,
    this.finishStatus,
  }) : results = List.unmodifiable(results) {
    if (results.isEmpty) throw ArgumentError.value(results, 'results', 'is empty');
  }

  final GameConfig config;

  /// In turn order (player 1 first).
  final List<MatchResult> results;

  final DateTime startedAt;

  /// How saving and sending this match is going. Only for a match that was just
  /// played; `null` for one read from the database.
  final FinishStatus? finishStatus;

  String get matchId => results.first.matchId;

  DateTime get finishedAt => results.last.finishedAt;

  bool get isPassAndPlay => results.length > 1;

  /// Highest score first. On a tie, the player who took less time is ahead.
  List<MatchResult> get ranking => [...results]..sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.totalTimeMs.compareTo(b.totalTimeMs);
    });
}
