import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/contracts/contracts.dart';
import '../logic/game_state.dart';
import '../logic/lifelines.dart';
import '../logic/player_progress.dart';
import '../logic/scoring.dart';
import '../models/finish_status.dart';
import '../models/game_outcome.dart';
import '../models/game_question.dart';
import '../repositories/match_repository.dart';

/// Runs one match: the questions, the timer, the scores, the lifelines and the
/// pass-and-play turns. Owner: Part 3.
///
/// **The timer survives rotation.** The view-model is created once at the `/game`
/// route, above the layout switch, so rotating only rebuilds the view. It keeps the
/// question's **deadline** (`now + 20 s`), never a "seconds left" counter: one
/// `Timer.periodic` works out the time left from the deadline every 100 ms. Whatever
/// is rebuilt, the time left is the same.
///
/// [clock] is injectable so tests can move time forward without waiting.
class GameViewModel extends ChangeNotifier {
  GameViewModel({
    required this.config,
    required this._trivia,
    required this._matches,
    required this._scores,
    required this._challenges,
    this.notifications,
    this.playerUid,
    String? playerName,
    Random? random,
    DateTime Function()? clock,
    String Function()? newMatchId,
    this.questionTime = Scoring.questionTime,
    this.revealTime = const Duration(milliseconds: 1500),
    this.tickInterval = const Duration(milliseconds: 100),
  })  : _random = random ?? Random(),
        _now = clock ?? DateTime.now,
        _newMatchId = newMatchId ?? const Uuid().v4 {
    final names = config.playerNames.where((n) => n.trim().isNotEmpty).toList();
    final passAndPlay = config.mode == GameMode.passAndPlay && names.length > 1;
    _players = passAndPlay
        ? [for (final name in names) PlayerProgress(name.trim())]
        : [PlayerProgress(playerName ?? (names.isEmpty ? 'Player' : names.first))];
  }

  final GameConfig config;

  /// The signed-in player for solo, daily, challenge and pack games. Pass-and-play
  /// players are guests, so their results have no uid.
  final String? playerUid;

  final Duration questionTime;

  /// How long the correct / wrong colours stay before the next question.
  final Duration revealTime;

  final Duration tickInterval;

  final TriviaRepository _trivia;

  /// Saves the finished match (`matches` / `match_answers`).
  final MatchRepository _matches;

  /// Queues a solo or daily score for the leaderboards (Part 4).
  final ScoreSubmitter _scores;

  /// Sends the result of a friend challenge (Part 5).
  final ChallengeRepository _challenges;
  final NotificationService? notifications;

  final Random _random;
  final DateTime Function() _now;
  final String Function() _newMatchId;

  late final List<PlayerProgress> _players;
  List<GameQuestion> _questions = const [];

  GameState _state = GameState.setup;
  QuestionPhase _phase = QuestionPhase.showing;
  bool _loading = false;
  String? _error;

  int _playerIndex = 0;
  int _questionIndex = 0;

  /// When the current question was shown and when its time runs out.
  DateTime? _shownAt;
  DateTime? _deadline;

  /// While the answer is shown: the time left when it was given, and when to move on.
  Duration _frozenTimeLeft = Duration.zero;
  DateTime? _revealUntil;

  int? _chosenIndex;
  final Set<int> _hiddenOptions = {};
  int? _lastPoints;
  int _turn = 0;

  DateTime? _startedAt;
  Timer? _ticker;
  bool _quit = false;
  GameOutcome? _outcome;
  Future<void>? _finishPipeline;

  /// Given to the Results screen with the [outcome]; it outlives this view-model.
  final FinishStatus _finishStatus = FinishStatus();
  bool _disposed = false;

  // ---------------------------------------------------------------- state

  GameState get state => _state;

  QuestionPhase get phase => _phase;

  /// `true` while the questions are loading.
  bool get loading => _loading;

  /// A message for the player when the questions could not be loaded.
  String? get error => _error;

  bool get isPassAndPlay => _players.length > 1;

  List<PlayerProgress> get players => List.unmodifiable(_players);

  PlayerProgress get currentPlayer => _players[_playerIndex];

  /// The player who plays after the phone is passed (only in [GameState.passingPhone]).
  PlayerProgress? get nextPlayer =>
      _state == GameState.passingPhone ? _players[_playerIndex] : null;

  int get questionCount => _questions.length;

  /// 1-based, for "Question 3 / 10".
  int get questionNumber => _questionIndex + 1;

  /// Goes up each time a question is shown to a player; 0 before the first one. In
  /// pass-and-play the same question is a new turn for each player. Tells a new
  /// question from a rebuild (it is read aloud once per turn).
  int get turn => _turn;

  GameQuestion? get currentQuestion =>
      _questions.isEmpty ? null : _questions[_questionIndex];

  /// The option the player picked (only while [QuestionPhase.answered]).
  int? get chosenIndex => _chosenIndex;

  /// The options hidden by 50/50 for the current question.
  Set<int> get hiddenOptions => Set.unmodifiable(_hiddenOptions);

  /// Points won by the last answer; `null` before the first answer of a question.
  int? get lastPoints => _lastPoints;

  /// Whether the last answer was correct (only while [QuestionPhase.answered]).
  bool? get lastAnswerCorrect {
    final chosen = _chosenIndex;
    if (_phase != QuestionPhase.answered) return null;
    return chosen != null && currentQuestion!.isCorrect(chosen);
  }

  /// Time left on the current question. Frozen while the answer is shown.
  Duration get timeLeft {
    if (_state != GameState.playing) return Duration.zero;
    if (_phase == QuestionPhase.answered) return _frozenTimeLeft;
    final left = _deadline!.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Whole seconds shown on screen: 20 at the start, 1 just before the end.
  int get secondsLeft => (timeLeft.inMilliseconds / 1000).ceil();

  /// 1.0 at the start of a question, 0.0 when the time runs out.
  double get timeFraction =>
      (timeLeft.inMilliseconds / questionTime.inMilliseconds).clamp(0.0, 1.0);

  /// Whether the current question takes an answer (or a lifeline) right now.
  bool get canAnswer => _state == GameState.playing && _phase == QuestionPhase.showing;

  bool canUse(Lifeline lifeline) => canAnswer && currentPlayer.lifelines.isAvailable(lifeline);

  /// The result of the match, once it is [GameState.finished].
  GameOutcome? get outcome => _outcome;

  /// Saving the match and submitting its score, started once when the match
  /// finishes; `null` before that. It never fails: errors end up in [saveFailed],
  /// [submitFailed] and [challengeSubmitFailed]. Tests (and anything else) can
  /// await it.
  Future<void>? get finishPipeline => _finishPipeline;

  /// `true` if the finished match could not be saved on this device.
  bool get saveFailed => _finishStatus.saveFailed;

  /// `true` if the score could not be queued for the leaderboards.
  bool get submitFailed => _finishStatus.submitFailed;

  /// `true` if a friend challenge's result could not be sent, for example because
  /// the challenge was already played (only the first attempt counts).
  bool get challengeSubmitFailed => _finishStatus.challengeSubmitFailed;

  /// What "read aloud" says: "Question: ... A: ... B: ... C: ... D: ...".
  /// Options hidden by 50/50 are left out.
  String get spokenQuestion {
    final q = currentQuestion;
    if (q == null) return '';
    final buffer = StringBuffer('Question: ${q.question.text}');
    for (var i = 0; i < q.options.length; i++) {
      if (_hiddenOptions.contains(i)) continue;
      buffer.write('. ${optionLetter(i)}: ${q.options[i]}');
    }
    return buffer.toString();
  }

  static String optionLetter(int index) => const ['A', 'B', 'C', 'D'][index];

  // -------------------------------------------------------------- actions

  /// Loads the questions (the preset ones, or from the trivia repository), then starts.
  Future<void> load() async {
    if (_state != GameState.setup || _loading) return;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final preset = config.presetQuestions;
      final questions = preset != null && preset.isNotEmpty
          ? preset
          : await _trivia.getQuestions(
              categoryId: config.categoryId,
              difficulty: config.difficulty,
              count: config.questionCount,
            );
      if (_disposed) return;
      if (questions.isEmpty) throw StateError('no questions');
      _questions = [
        for (final q in questions)
          GameQuestion(question: q, options: [...q.allAnswers]..shuffle(_random)),
      ];
      _loading = false;
      start();
    } catch (_) {
      if (_disposed) return;
      _loading = false;
      _error = 'Could not load the questions. Check your connection and try again.';
      notifyListeners();
    }
  }

  /// setup → playing. Refused (returns `false`) in any other state or without questions.
  bool start() {
    if (_questions.isEmpty || !_goTo(GameState.playing)) return false;
    _startedAt = _now();
    _showQuestion();
    _ticker = Timer.periodic(tickInterval, (_) => checkTime());
    notifyListeners();
    return true;
  }

  /// Answers the current question with option [index] (0–3).
  ///
  /// Refused outside [GameState.playing], after the question was already answered,
  /// and for an option hidden by 50/50.
  bool answer(int index) {
    final q = currentQuestion;
    if (!canAnswer || q == null) return false;
    if (index < 0 || index >= q.options.length || _hiddenOptions.contains(index)) {
      return false;
    }

    final left = timeLeft;
    final player = currentPlayer;
    final correct = q.isCorrect(index);
    var points = 0;
    if (correct) {
      player.streak++;
      points = Scoring.pointsFor(
        difficulty: q.question.difficulty,
        timeLeft: left,
        streak: player.streak,
      );
    } else {
      player.streak = 0;
    }
    _record(chosen: q.options[index], correct: correct, points: points);
    _chosenIndex = index;
    _reveal(left);
    return true;
  }

  /// 50/50: hides two wrong options of the current question. Once per player.
  bool useFiftyFifty() {
    final q = currentQuestion;
    if (!canUse(Lifeline.fiftyFifty) || q == null) return false;
    currentPlayer.lifelines.use(Lifeline.fiftyFifty);
    for (final option in fiftyFifty(q.question, _random)) {
      _hiddenOptions.add(q.options.indexOf(option));
    }
    notifyListeners();
    return true;
  }

  /// Skip: 0 points, the streak is kept, straight to the next question. Once per player.
  bool skip() {
    if (!canUse(Lifeline.skip)) return false;
    currentPlayer.lifelines.use(Lifeline.skip);
    _record(chosen: null, correct: false, points: 0);
    _advance();
    return true;
  }

  /// passingPhone → playing: the next player is holding the phone.
  bool ready() {
    if (!_goTo(GameState.playing)) return false;
    _showQuestion();
    notifyListeners();
    return true;
  }

  /// The player left the match: it can't finish any more, so it is not saved or sent.
  /// The screen is still there while it closes, and the last answer's reveal could end
  /// in that moment. Does nothing to a match that is already finished.
  void quit() {
    _quit = true;
    _ticker?.cancel();
  }

  /// Called by the timer every [tickInterval]: ends the question when its deadline has
  /// passed and moves on when the answer has been shown long enough.
  @visibleForTesting
  void checkTime() {
    if (_state != GameState.playing) return;
    final now = _now();
    switch (_phase) {
      case QuestionPhase.showing:
        if (!now.isBefore(_deadline!)) return _timeUp();
        notifyListeners(); // moves the timer bar
      case QuestionPhase.answered:
        if (!now.isBefore(_revealUntil!)) _advance();
    }
  }

  // ------------------------------------------------------------- internal

  /// The one place the state changes. Refuses every move the state machine forbids.
  bool _goTo(GameState next) {
    if (!_state.canGoTo(next)) return false;
    _state = next;
    return true;
  }

  void _showQuestion() {
    final now = _now();
    _turn++;
    _phase = QuestionPhase.showing;
    _shownAt = now;
    _deadline = now.add(questionTime);
    _revealUntil = null;
    _chosenIndex = null;
    _hiddenOptions.clear();
    _lastPoints = null;
  }

  /// The time ran out: counts as wrong, streak back to 0.
  void _timeUp() {
    currentPlayer.streak = 0;
    _record(chosen: null, correct: false, points: 0);
    _chosenIndex = null;
    _reveal(Duration.zero);
  }

  void _record({required String? chosen, required bool correct, required int points}) {
    final q = currentQuestion!.question;
    final taken = _now().difference(_shownAt!);
    final takenMs = taken.inMilliseconds.clamp(0, questionTime.inMilliseconds);
    currentPlayer.record(
      AnswerRecord(
        questionId: q.id,
        questionText: q.text,
        correctAnswer: q.correctAnswer,
        chosenAnswer: chosen,
        isCorrect: correct,
        timeTakenMs: takenMs,
        points: points,
      ),
    );
    _lastPoints = points;
  }

  /// Shows the answer as correct / wrong for [revealTime].
  void _reveal(Duration timeLeft) {
    _phase = QuestionPhase.answered;
    _frozenTimeLeft = timeLeft;
    _revealUntil = _now().add(revealTime);
    notifyListeners();
  }

  /// Next question, next player, or the end of the match.
  void _advance() {
    if (_questionIndex < _questions.length - 1) {
      _questionIndex++;
      _showQuestion();
    } else if (_playerIndex < _players.length - 1) {
      _playerIndex++;
      _questionIndex = 0;
      _goTo(GameState.passingPhone);
    } else {
      _finish();
    }
    notifyListeners();
  }

  void _finish() {
    if (_quit || !_goTo(GameState.finished)) return;
    _ticker?.cancel();
    final matchId = _newMatchId();
    final finishedAt = _now();
    _outcome = GameOutcome(
      config: config,
      startedAt: _startedAt!,
      finishStatus: _finishStatus,
      results: [
        for (final player in _players)
          MatchResult(
            matchId: matchId,
            config: config,
            playerUid: isPassAndPlay ? null : playerUid,
            playerName: player.name,
            score: player.score,
            answers: player.answers,
            finishedAt: finishedAt,
          ),
      ],
    );
    // Not awaited: the screen goes to Results at once, while this runs.
    _finishPipeline ??= _runFinishPipeline(_outcome!);
  }

  /// After a match: save it, queue the score for the leaderboards, then send a
  /// friend challenge's result.
  ///
  /// - Runs **once** per match: [_finish] can only happen once (the state machine
  ///   refuses `finished → finished`), and [_finishPipeline] is only set once.
  /// - Each step has its own `try`: a failed save still submits the score and the
  ///   challenge result, and a failed submit leaves the saved match saved. Nothing
  ///   is thrown.
  /// - Keeps going after [dispose] (the screen leaves for Results at once), but
  ///   only notifies listeners while the view-model is alive. The Results screen
  ///   hears about failures through the outcome's [FinishStatus].
  /// - Only solo and daily scores of a signed-in player are submitted; pass-and-play
  ///   players are guests, and challenge and pack scores don't go to the boards.
  /// - A challenge result is sent whenever the config has a `challengeId` (never
  ///   for pass-and-play), signed in or not, as the plan says.
  Future<void> _runFinishPipeline(GameOutcome outcome) async {
    try {
      await _matches.saveMatch(outcome);
    } catch (error) {
      _finishStatus.fail(FinishFailure.save);
      debugPrint('Could not save match ${outcome.matchId}: $error');
    }

    final result = outcome.results.first;
    final notificationService = notifications;
    if (result.playerUid != null && notificationService != null) {
      try {
        await notificationService.cancel(NotificationIds.streakReminder);
      } catch (error) {
        debugPrint(
          'Could not cancel the streak reminder after playing: $error',
        );
      }
    }

    final submits = outcome.config.mode.countsForLeaderboard &&
        !outcome.isPassAndPlay &&
        result.playerUid != null;
    if (submits) {
      try {
        await _scores.submit(result);
      } catch (error) {
        _finishStatus.fail(FinishFailure.score);
        debugPrint('Could not submit the score of match ${outcome.matchId}: $error');
      }
    }

    final challengeId = outcome.config.challengeId;
    final passAndPlay = outcome.isPassAndPlay || outcome.config.mode == GameMode.passAndPlay;
    if (challengeId != null && !passAndPlay) {
      try {
        await _challenges.submitChallengeResult(challengeId, result);
      } catch (error) {
        _finishStatus.fail(FinishFailure.challenge);
        debugPrint('Could not send the result of challenge $challengeId: $error');
      }
    }

    _finishStatus.complete();
    if (_finishStatus.failures.isNotEmpty && !_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }
}
