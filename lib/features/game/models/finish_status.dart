import 'package:flutter/foundation.dart';

/// A step after a match that did not work.
enum FinishFailure {
  /// The match is not saved on this device.
  save,

  /// The score was not queued for the leaderboards.
  score,

  /// The friend challenge's result was not sent.
  challenge,
}

/// How saving and sending a finished match is going. Owner: Part 3.
///
/// The Question screen (and its view-model) is gone as soon as the match ends, while
/// the match is still being saved. This object travels to the Results screen with the
/// `GameOutcome`, so a failure can be shown there, even one that comes later.
///
/// Nobody disposes it: the match may still be saved after the Results screen closed.
/// Whoever listens removes their own listener.
class FinishStatus extends ChangeNotifier {
  final List<FinishFailure> _failures = [];
  bool _done = false;

  /// What failed so far, in the order it happened.
  List<FinishFailure> get failures => List.unmodifiable(_failures);

  /// `true` once every step has been tried, whether it worked or not.
  bool get done => _done;

  bool get saveFailed => _failures.contains(FinishFailure.save);

  bool get submitFailed => _failures.contains(FinishFailure.score);

  bool get challengeSubmitFailed => _failures.contains(FinishFailure.challenge);

  void fail(FinishFailure failure) {
    if (_failures.contains(failure)) return;
    _failures.add(failure);
    notifyListeners();
  }

  void complete() {
    if (_done) return;
    _done = true;
    notifyListeners();
  }
}
