import 'package:flutter/foundation.dart';

import '../../../core/contracts/contracts.dart';
import '../../game/models/game_outcome.dart';

/// The Results & Review screen's state: the finished match and whose answers are
/// shown in the review. Owner: Part 3.
///
/// Created at the `/results` route, above the layout switch, so rotating keeps the
/// chosen player.
class ResultsViewModel extends ChangeNotifier {
  ResultsViewModel({this.outcome});

  /// `null` when the screen was opened without a finished match (for example from the
  /// history list before matches are saved on the device).
  final GameOutcome? outcome;

  int _selected = 0;

  bool get hasResult => outcome != null;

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
  /// results only offer "Home".
  bool get canPlayAgain {
    final mode = outcome?.config.mode;
    return mode != null && mode != GameMode.challenge && mode != GameMode.daily;
  }

  /// 0.0–1.0 for the [selected] player.
  double get accuracy {
    final result = selected;
    if (result == null || result.answers.isEmpty) return 0;
    return result.correctCount / result.answers.length;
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
