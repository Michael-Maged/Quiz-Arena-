import 'package:flutter/foundation.dart';

import '../../../core/contracts/contracts.dart';
import '../../game/models/game_outcome.dart';
import '../../game/repositories/match_repository.dart';

/// What the Results screen shows.
enum ResultsStatus {
  /// Opened without a match.
  empty,

  /// Reading a saved match from the database.
  loading,

  /// There is a match to show.
  ready,

  /// No saved match has the given id.
  notFound,

  /// Reading the match failed; it can be tried again.
  failed,
}

/// The Results & Review screen's state: the finished match and whose answers are
/// shown in the review. Owner: Part 3.
///
/// The match is either given (right after a game) or read from the database by its
/// id with [load] (from the history list).
///
/// Created at the `/results` route, above the layout switch, so rotating keeps the
/// chosen player and doesn't load the match again.
class ResultsViewModel extends ChangeNotifier {
  ResultsViewModel({GameOutcome? outcome})
      : _outcome = outcome,
        _matchId = null,
        _matches = null,
        _status = outcome == null ? ResultsStatus.empty : ResultsStatus.ready;

  /// Shows the saved match [matchId]. Call [load] to read it.
  ResultsViewModel.saved({
    required String this._matchId,
    required MatchRepository this._matches,
  }) : _status = ResultsStatus.loading;

  final String? _matchId;
  final MatchRepository? _matches;

  GameOutcome? _outcome;
  ResultsStatus _status;
  bool _reading = false;
  bool _disposed = false;
  int _selected = 0;

  ResultsStatus get status => _status;

  /// The match to show; `null` unless [status] is [ResultsStatus.ready].
  GameOutcome? get outcome => _outcome;

  bool get hasResult => _outcome != null;

  /// Reads the saved match, also for "Try again". Does nothing when there is no id,
  /// when the match is already shown, or while it is being read.
  Future<void> load() async {
    final id = _matchId;
    final matches = _matches;
    if (id == null || matches == null || hasResult || _reading) return;
    _reading = true;
    _status = ResultsStatus.loading;
    notifyListeners();

    try {
      _outcome = await matches.loadMatch(id);
      _status = hasResult ? ResultsStatus.ready : ResultsStatus.notFound;
    } catch (error) {
      _status = ResultsStatus.failed;
      debugPrint('Could not load match $id: $error');
    }
    _reading = false;
    if (!_disposed) notifyListeners();
  }

  bool get isPassAndPlay => outcome?.isPassAndPlay ?? false;

  /// Highest score first; ties go to the faster player.
  List<MatchResult> get ranking => outcome?.ranking ?? const [];

  /// The player whose summary and answers are shown. The winner at first.
  MatchResult? get selected {
    final players = ranking;
    return players.isEmpty ? null : players[_selected.clamp(0, players.length - 1)];
  }

  /// Index in [ranking] of the [selected] player.
  int get selectedRank => _selected;

  void select(int rankIndex) {
    if (rankIndex == _selected || rankIndex < 0 || rankIndex >= ranking.length) return;
    _selected = rankIndex;
    notifyListeners();
  }

  /// Replaying a friend challenge or the daily challenge doesn't count, so those
  /// results only offer "Home". So does a pack match read from the database: the
  /// pack's questions are not saved with it, so it would play random ones instead.
  bool get canPlayAgain {
    final config = outcome?.config;
    if (config == null) return false;
    return switch (config.mode) {
      GameMode.solo || GameMode.passAndPlay => true,
      GameMode.pack => config.presetQuestions?.isNotEmpty ?? false,
      GameMode.challenge || GameMode.daily => false,
    };
  }

  /// 0.0–1.0 for the [selected] player.
  double get accuracy {
    final result = selected;
    if (result == null || result.answers.isEmpty) return 0;
    return result.correctCount / result.answers.length;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// What happened to one answer, for the review list.
enum AnswerOutcome {
  correct,
  wrong,
  skipped,
  timedOut;

  /// The game saves skips and timeouts the same way (no chosen answer). A timeout
  /// always used the full time, a skip never does.
  static AnswerOutcome of(AnswerRecord answer, {Duration questionTime = const Duration(seconds: 20)}) {
    if (answer.isCorrect) return AnswerOutcome.correct;
    if (answer.chosenAnswer != null) return AnswerOutcome.wrong;
    return answer.timeTakenMs >= questionTime.inMilliseconds
        ? AnswerOutcome.timedOut
        : AnswerOutcome.skipped;
  }
}

/// "4.2 s", "1 min 05 s".
String formatDuration(int milliseconds) {
  final duration = Duration(milliseconds: milliseconds);
  if (duration.inMinutes == 0) {
    return '${(milliseconds / 1000).toStringAsFixed(1)} s';
  }
  final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
  return '${duration.inMinutes} min $seconds s';
}
