import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_challenge_repository.dart';
import 'package:quiz_arena/core/fakes/fake_notification_service.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/features/game/logic/game_state.dart';
import 'package:quiz_arena/features/game/logic/lifelines.dart';
import 'package:quiz_arena/features/game/models/finish_status.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/game/repositories/match_repository.dart';
import 'package:quiz_arena/features/game/view_models/game_view_model.dart';

import 'game_test_deps.dart';

/// A clock the test moves by hand.
class _Clock {
  DateTime now = DateTime(2026, 12, 8, 10);

  void advance(Duration by) => now = now.add(by);
}

/// Counts the calls, and can fail the first one.
class _Trivia extends FakeTriviaRepository {
  int calls = 0;
  bool failNext = false;

  @override
  Future<List<Question>> getQuestions({
    int? categoryId,
    Difficulty? difficulty,
    required int count,
  }) {
    calls++;
    if (failNext) {
      failNext = false;
      throw Exception('offline');
    }
    return super.getQuestions(categoryId: categoryId, difficulty: difficulty, count: count);
  }
}

/// Counts the saves, and can fail them.
class _Matches extends MatchRepository {
  _Matches(super.database, {this.fail = false});

  final bool fail;
  int calls = 0;

  @override
  Future<void> saveMatch(GameOutcome outcome) async {
    calls++;
    if (fail) throw Exception('disk full');
    await super.saveMatch(outcome);
  }
}

/// Counts every submit (the shared fake ignores repeats), can fail, and notes
/// whether the match was already saved when its score was submitted.
class _Scores implements ScoreSubmitter {
  _Scores(this._matches, {this.fail = false});

  final MatchRepository _matches;
  final bool fail;
  final submitted = <MatchResult>[];
  final savedBeforeSubmit = <bool>[];

  @override
  Future<void> submit(MatchResult result) async {
    submitted.add(result);
    savedBeforeSubmit.add(await _matches.loadMatch(result.matchId) != null);
    if (fail) throw Exception('offline');
  }
}

/// Counts every challenge result sent (the shared fake doesn't), can fail, and
/// notes whether the match was already saved when its result was sent.
class _Challenges implements ChallengeRepository {
  _Challenges(this._matches, {this.fail = false});

  final MatchRepository _matches;
  final bool fail;
  final sent = <(String, MatchResult)>[];
  final savedBeforeSend = <bool>[];

  @override
  Future<void> submitChallengeResult(String challengeId, MatchResult result) async {
    sent.add((challengeId, result));
    savedBeforeSend.add(await _matches.loadMatch(result.matchId) != null);
    if (fail) throw Exception('offline');
  }
}

class _RecordingNotifications extends FakeNotificationService {
  final cancelled = <int>[];

  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

List<Question> _questions(int count, {Difficulty difficulty = Difficulty.medium}) => [
      for (var i = 0; i < count; i++)
        Question(
          id: 'q$i',
          text: 'Question $i?',
          correctAnswer: 'Right $i',
          incorrectAnswers: ['Wrong A$i', 'Wrong B$i', 'Wrong C$i'],
          difficulty: difficulty,
        ),
    ];

void main() {
  late _Clock clock;
  late _Trivia trivia;
  late GameTestDeps deps;

  setUp(() {
    clock = _Clock();
    trivia = _Trivia();
    deps = GameTestDeps();
  });

  /// [autoDispose] `false` leaves disposing to the test.
  GameViewModel create({
    GameMode mode = GameMode.solo,
    List<String> names = const ['Player'],
    List<Question>? preset,
    int count = 5,
    String? challengeId,
    String? packId,
    String? playerUid = 'uid-1',
    MatchRepository? matches,
    ScoreSubmitter? scores,
    ChallengeRepository? challenges,
    NotificationService? notifications,
    String matchId = 'match-1',
    bool autoDispose = true,
  }) {
    final vm = GameViewModel(
      config: GameConfig(
        mode: mode,
        questionCount: count,
        playerNames: names,
        presetQuestions: preset,
        challengeId: challengeId,
        packId: packId,
      ),
      trivia: trivia,
      matches: matches ?? deps.matches,
      scores: scores ?? deps.scores,
      challenges: challenges ?? deps.challenges,
      notifications: notifications,
      playerUid: playerUid,
      random: Random(1),
      clock: () => clock.now,
      newMatchId: () => matchId,
      // The test drives the time with checkTime(); the real ticker stays quiet.
      tickInterval: const Duration(hours: 1),
    );
    if (autoDispose) addTearDown(vm.dispose);
    // Runs before dispose and before the database closes: a finished match's
    // save is not cut off.
    addTearDown(() async => vm.finishPipeline);
    return vm;
  }

  int correctIndex(GameViewModel vm) => vm.currentQuestion!.correctIndex;
  int wrongIndex(GameViewModel vm) => (correctIndex(vm) + 1) % 4;

  /// Shows the answer for 1.5 s, then the next question.
  void next(GameViewModel vm) {
    clock.advance(vm.revealTime);
    vm.checkTime();
  }

  group('states', () {
    test('setup → playing → finished, answering after the end is refused', () async {
      final vm = create(preset: _questions(2));
      expect(vm.state, GameState.setup);

      await vm.load();
      expect(vm.state, GameState.playing);

      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(correctIndex(vm));
      next(vm);

      expect(vm.state, GameState.finished);
      expect(vm.answer(0), isFalse);
      expect(vm.skip(), isFalse);
      expect(vm.useFiftyFifty(), isFalse);
      expect(vm.ready(), isFalse);
      expect(vm.outcome!.results.single.answers, hasLength(2));
    });

    test('answering in setup is refused and start() twice is refused', () async {
      final vm = create(preset: _questions(2));
      expect(vm.answer(0), isFalse);
      expect(vm.start(), isFalse, reason: 'no questions yet');

      await vm.load(); // starts the game
      expect(vm.start(), isFalse);
      expect(vm.state, GameState.playing);
    });

    test('an answered question takes no second answer', () async {
      final vm = create(preset: _questions(2));
      await vm.load();
      expect(vm.answer(wrongIndex(vm)), isTrue);
      expect(vm.answer(correctIndex(vm)), isFalse);
      expect(vm.currentPlayer.answers, hasLength(1));
    });
  });

  group('loading', () {
    test('preset questions are played without asking the trivia repository', () async {
      final vm = create(preset: _questions(3), count: 10);
      await vm.load();
      expect(trivia.calls, 0);
      expect(vm.questionCount, 3);
    });

    test('otherwise the trivia repository gives questionCount questions', () async {
      final vm = create(count: 7);
      await vm.load();
      expect(trivia.calls, 1);
      expect(vm.questionCount, 7);
    });

    test('a failed load shows an error and can be tried again', () async {
      trivia.failNext = true;
      final vm = create();
      await vm.load();
      expect(vm.error, isNotNull);
      expect(vm.state, GameState.setup);

      await vm.load();
      expect(vm.error, isNull);
      expect(vm.state, GameState.playing);
    });

    test('every question has its 4 options, the correct one among them', () async {
      final vm = create(preset: _questions(1));
      await vm.load();
      final q = vm.currentQuestion!;
      expect(q.options.toSet(), q.question.allAnswers.toSet());
      expect(q.options[q.correctIndex], q.question.correctAnswer);
    });
  });

  group('scoring and streaks', () {
    test('a correct answer scores base + time bonus', () async {
      final vm = create(preset: _questions(2));
      await vm.load();
      clock.advance(const Duration(milliseconds: 7500)); // 12.5 s left → 12 full seconds
      vm.answer(correctIndex(vm));
      expect(vm.lastPoints, 150 + 60);
      expect(vm.lastAnswerCorrect, isTrue);
      expect(vm.currentPlayer.score, 210);
    });

    test('the 3rd correct in a row is ×1.5 (the 315 example), the 5th ×2', () async {
      final vm = create(preset: _questions(5));
      await vm.load();
      final points = <int>[];
      for (var i = 0; i < 5; i++) {
        clock.advance(const Duration(seconds: 8)); // 12 s left
        vm.answer(correctIndex(vm));
        points.add(vm.lastPoints!);
        next(vm);
      }
      expect(points, [210, 210, 315, 315, 420]);
      expect(vm.outcome!.results.single.score, 1470);
    });

    test('a wrong answer: 0 points and the streak back to 0', () async {
      final vm = create(preset: _questions(3));
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(correctIndex(vm));
      expect(vm.currentPlayer.streak, 2);
      next(vm);

      vm.answer(wrongIndex(vm));
      expect(vm.lastPoints, 0);
      expect(vm.lastAnswerCorrect, isFalse);
      expect(vm.currentPlayer.streak, 0);
    });

    test('the answer stays on screen for 1.5 s, with the timer frozen', () async {
      final vm = create(preset: _questions(2));
      await vm.load();
      clock.advance(const Duration(seconds: 5));
      vm.answer(correctIndex(vm));
      final left = vm.timeLeft;

      clock.advance(const Duration(seconds: 1));
      vm.checkTime();
      expect(vm.phase, QuestionPhase.answered);
      expect(vm.questionNumber, 1);
      expect(vm.timeLeft, left);

      clock.advance(const Duration(milliseconds: 500));
      vm.checkTime();
      expect(vm.phase, QuestionPhase.showing);
      expect(vm.questionNumber, 2);
      expect(vm.secondsLeft, 20);
    });
  });

  group('timer', () {
    test('time running out counts as wrong and resets the streak', () async {
      final vm = create(preset: _questions(2));
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      expect(vm.currentPlayer.streak, 1);

      clock.advance(const Duration(seconds: 19));
      vm.checkTime();
      expect(vm.phase, QuestionPhase.showing);
      expect(vm.secondsLeft, 1);

      clock.advance(const Duration(seconds: 1));
      vm.checkTime();
      expect(vm.phase, QuestionPhase.answered);
      expect(vm.lastAnswerCorrect, isFalse);
      expect(vm.currentPlayer.streak, 0);

      final record = vm.currentPlayer.answers.last;
      expect(record.chosenAnswer, isNull);
      expect(record.isCorrect, isFalse);
      expect(record.points, 0);
      expect(record.timeTakenMs, 20000);
    });

    test('the time left comes from the deadline, not from a counter', () async {
      final vm = create(preset: _questions(1));
      await vm.load();
      expect(vm.secondsLeft, 20);
      expect(vm.timeFraction, 1.0);

      // No ticks in between: the time left is still right.
      clock.advance(const Duration(milliseconds: 15200));
      expect(vm.secondsLeft, 5);
      expect(vm.timeFraction, closeTo(0.24, 0.001));
    });

    test('the time taken is saved with each answer', () async {
      final vm = create(preset: _questions(1));
      await vm.load();
      clock.advance(const Duration(milliseconds: 3250));
      vm.answer(correctIndex(vm));
      expect(vm.currentPlayer.answers.single.timeTakenMs, 3250);
    });
  });

  group('lifelines', () {
    test('50/50 hides two wrong options, never the correct one', () async {
      final vm = create(preset: _questions(1));
      await vm.load();
      expect(vm.useFiftyFifty(), isTrue);
      expect(vm.hiddenOptions, hasLength(2));
      expect(vm.hiddenOptions, isNot(contains(correctIndex(vm))));
    });

    test('a hidden option cannot be picked', () async {
      final vm = create(preset: _questions(1));
      await vm.load();
      vm.useFiftyFifty();
      expect(vm.answer(vm.hiddenOptions.first), isFalse);
      expect(vm.phase, QuestionPhase.showing);
    });

    test('50/50 once per match; the next question shows all 4 options', () async {
      final vm = create(preset: _questions(2));
      await vm.load();
      vm.useFiftyFifty();
      expect(vm.canUse(Lifeline.fiftyFifty), isFalse);
      vm.answer(correctIndex(vm));
      next(vm);

      expect(vm.hiddenOptions, isEmpty);
      expect(vm.useFiftyFifty(), isFalse);
    });

    test('skip: 0 points, streak kept, straight to the next question, once', () async {
      final vm = create(preset: _questions(3));
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);

      expect(vm.skip(), isTrue);
      expect(vm.questionNumber, 3);
      expect(vm.phase, QuestionPhase.showing);
      expect(vm.currentPlayer.streak, 1);
      final skipped = vm.currentPlayer.answers.last;
      expect(skipped.chosenAnswer, isNull);
      expect(skipped.points, 0);

      expect(vm.skip(), isFalse);
    });

    test('read aloud leaves out the options hidden by 50/50', () async {
      final vm = create(preset: _questions(1));
      await vm.load();
      expect(vm.spokenQuestion, startsWith('Question: Question 0?. A: '));
      expect(vm.spokenQuestion, contains('D: '));

      vm.useFiftyFifty();
      final hidden = vm.hiddenOptions.map((i) => vm.currentQuestion!.options[i]);
      for (final option in hidden) {
        expect(vm.spokenQuestion, isNot(contains(option)));
      }
      expect(vm.spokenQuestion, contains('Right 0'));
    });
  });

  group('pass-and-play', () {
    test('player 1 answers every question, then the phone is passed', () async {
      final vm = create(
        mode: GameMode.passAndPlay,
        names: const ['Sara', 'Omar'],
        preset: _questions(2),
      );
      await vm.load();
      expect(vm.isPassAndPlay, isTrue);
      expect(vm.currentPlayer.name, 'Sara');
      final saraOptions = vm.currentQuestion!.options;

      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(correctIndex(vm));
      next(vm);

      expect(vm.state, GameState.passingPhone);
      expect(vm.nextPlayer!.name, 'Omar');
      expect(vm.answer(0), isFalse, reason: 'no answering while the phone is passed');

      expect(vm.ready(), isTrue);
      expect(vm.state, GameState.playing);
      expect(vm.currentPlayer.name, 'Omar');
      expect(vm.questionNumber, 1);
      expect(vm.currentQuestion!.options, saraOptions, reason: 'same questions, same order');
    });

    test('each player has their own score, streak and lifelines; ranked at the end',
        () async {
      final vm = create(
        mode: GameMode.passAndPlay,
        names: const ['Sara', 'Omar', 'Lina'],
        preset: _questions(2),
      );
      await vm.load();

      // Sara: one right, one wrong, uses 50/50.
      vm.useFiftyFifty();
      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(wrongIndex(vm));
      next(vm);
      vm.ready();

      // Omar: both right, and can still use his own 50/50.
      expect(vm.currentPlayer.streak, 0);
      expect(vm.canUse(Lifeline.fiftyFifty), isTrue);
      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(correctIndex(vm));
      next(vm);
      vm.ready();

      // Lina: both wrong.
      vm.answer(wrongIndex(vm));
      next(vm);
      vm.answer(wrongIndex(vm));
      next(vm);

      expect(vm.state, GameState.finished);
      final outcome = vm.outcome!;
      expect(outcome.isPassAndPlay, isTrue);
      expect(outcome.results.map((r) => r.playerName), ['Sara', 'Omar', 'Lina']);
      expect(outcome.ranking.map((r) => r.playerName), ['Omar', 'Sara', 'Lina']);
      expect(outcome.results.map((r) => r.matchId).toSet(), {'match-1'});
      expect(outcome.results.every((r) => r.playerUid == null), isTrue,
          reason: 'pass-and-play players are guests');
    });

    test('a tie is broken by the faster player', () async {
      final vm = create(
        mode: GameMode.passAndPlay,
        names: const ['Slow', 'Fast'],
        preset: _questions(1),
      );
      await vm.load();
      clock.advance(const Duration(seconds: 9));
      vm.answer(wrongIndex(vm));
      next(vm);
      vm.ready();
      clock.advance(const Duration(seconds: 2));
      vm.answer(wrongIndex(vm));
      next(vm);

      final ranking = vm.outcome!.ranking;
      expect(ranking.map((r) => r.score), [0, 0]);
      expect(ranking.map((r) => r.playerName), ['Fast', 'Slow']);
    });
  });

  group('solo result', () {
    test('a solo result belongs to the signed-in player', () async {
      final vm = create(preset: _questions(1));
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      final result = vm.outcome!.results.single;
      expect(result.playerUid, 'uid-1');
      expect(result.matchId, 'match-1');
      expect(result.finishedAt, clock.now);
    });
  });

  group('finish pipeline', () {
    late _Matches matches;
    late _Scores scores;

    setUp(() {
      matches = _Matches(deps.database);
      scores = _Scores(deps.matches);
    });

    /// Plays every question (all correct) until the match is finished.
    Future<GameViewModel> play(GameViewModel vm) async {
      await vm.load();
      while (vm.state != GameState.finished) {
        if (vm.state == GameState.passingPhone) vm.ready();
        vm.answer(correctIndex(vm));
        next(vm);
      }
      return vm;
    }

    test('a solo game saves the match, then submits its score once', () async {
      final vm = await play(create(preset: _questions(3), matches: matches, scores: scores));
      expect(vm.finishPipeline, isNotNull);
      await vm.finishPipeline;

      expect(matches.calls, 1);
      final saved = (await deps.matches.loadMatch('match-1'))!;
      expect(saved.config.mode, GameMode.solo);
      expect(saved.results.single.playerUid, 'uid-1');
      expect(saved.results.single.score, vm.outcome!.results.single.score);
      expect(saved.results.single.answers, hasLength(3));

      expect(scores.submitted, hasLength(1));
      expect(scores.submitted.single, same(vm.outcome!.results.single));
      expect(scores.savedBeforeSubmit, [isTrue]);
      expect(vm.saveFailed, isFalse);
      expect(vm.submitFailed, isFalse);
    });

    test('a completed personal match cancels the streak reminder', () async {
      final notifications = _RecordingNotifications();
      final vm = await play(
        create(
          preset: _questions(1),
          matches: matches,
          scores: scores,
          notifications: notifications,
        ),
      );
      await vm.finishPipeline;

      expect(notifications.cancelled, [NotificationIds.streakReminder]);
    });

    test('a daily game submits its score once', () async {
      final vm = await play(
        create(mode: GameMode.daily, preset: _questions(2), matches: matches, scores: scores),
      );
      await vm.finishPipeline;

      expect(matches.calls, 1);
      expect(scores.submitted, hasLength(1));
    });

    test('a pass-and-play game is saved but never submitted', () async {
      final notifications = _RecordingNotifications();
      final vm = await play(
        create(
          mode: GameMode.passAndPlay,
          names: const ['Sara', 'Omar'],
          preset: _questions(2),
          matches: matches,
          scores: scores,
          notifications: notifications,
        ),
      );
      await vm.finishPipeline;

      final saved = (await deps.matches.loadMatch('match-1'))!;
      expect(saved.results.map((r) => r.playerName), ['Sara', 'Omar']);
      expect(saved.results.every((r) => r.playerUid == null), isTrue);
      expect(scores.submitted, isEmpty);
      expect(notifications.cancelled, isEmpty);
    });

    test('a challenge game and a pack game are saved but not submitted here', () async {
      final challenge = await play(
        create(
          mode: GameMode.challenge,
          challengeId: 'challenge-1',
          preset: _questions(2),
          matches: matches,
          scores: scores,
        ),
      );
      await challenge.finishPipeline;
      expect((await deps.matches.loadMatch('match-1'))!.config.challengeId, 'challenge-1');

      await deps.database.run((db) => db.delete('matches'));
      final pack = await play(
        create(
          mode: GameMode.pack,
          packId: 'pack-1',
          preset: _questions(2),
          matches: matches,
          scores: scores,
        ),
      );
      await pack.finishPipeline;
      expect((await deps.matches.loadMatch('match-1'))!.config.packId, 'pack-1');

      expect(matches.calls, 2);
      expect(scores.submitted, isEmpty);
    });

    test('a player who is not signed in (no uid) is saved but not submitted', () async {
      final vm = await play(
        create(preset: _questions(2), playerUid: null, matches: matches, scores: scores),
      );
      await vm.finishPipeline;

      expect((await deps.matches.loadMatch('match-1'))!.results.single.playerUid, isNull);
      expect(scores.submitted, isEmpty);
    });

    test('ticks and actions after the end do not save or submit again', () async {
      final vm = await play(create(preset: _questions(2), matches: matches, scores: scores));
      final pipeline = vm.finishPipeline;
      await pipeline;

      for (var i = 0; i < 5; i++) {
        clock.advance(const Duration(seconds: 30));
        vm.checkTime();
      }
      vm.answer(0);
      vm.skip();
      vm.ready();
      expect(vm.start(), isFalse);
      await vm.finishPipeline;

      expect(vm.finishPipeline, same(pipeline));
      expect(matches.calls, 1);
      expect(scores.submitted, hasLength(1));
      expect(await deps.database.run((db) => db.query('matches')), hasLength(1));
    });

    test('a failed save still submits the score, without crashing', () async {
      final failing = _Matches(deps.database, fail: true);
      final vm = await play(create(preset: _questions(2), matches: failing, scores: scores));
      var notified = 0;
      vm.addListener(() => notified++);

      await vm.finishPipeline;

      expect(vm.saveFailed, isTrue);
      expect(vm.submitFailed, isFalse);
      expect(scores.submitted, hasLength(1));
      expect(vm.state, GameState.finished);
      expect(vm.outcome, isNotNull);
      expect(notified, 1, reason: 'the screen can show that the match was not saved');
    });

    test('a failed submit leaves the match saved, without crashing', () async {
      final failing = _Scores(deps.matches, fail: true);
      final vm = await play(create(preset: _questions(2), matches: matches, scores: failing));

      await vm.finishPipeline;

      expect(vm.submitFailed, isTrue);
      expect(vm.saveFailed, isFalse);
      expect(failing.submitted, hasLength(1));
      expect(await deps.matches.loadMatch('match-1'), isNotNull);
    });

    test('disposing right after the last answer still saves and submits', () async {
      final vm = create(
        preset: _questions(2),
        matches: matches,
        scores: scores,
        autoDispose: false,
      );
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(correctIndex(vm));
      next(vm); // finished: the screen leaves for Results and disposes the view-model
      vm.dispose();

      await vm.finishPipeline;

      expect(await deps.matches.loadMatch('match-1'), isNotNull);
      expect(scores.submitted, hasLength(1));
    });

    test('after dispose, failures are recorded but listeners are not notified', () async {
      final vm = create(
        preset: _questions(1),
        matches: _Matches(deps.database, fail: true),
        scores: _Scores(deps.matches, fail: true),
        autoDispose: false,
      );
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      vm.dispose();

      // notifyListeners() after dispose would throw here.
      await vm.finishPipeline;

      expect(vm.saveFailed, isTrue);
      expect(vm.submitFailed, isTrue);
    });
  });

  group('finish pipeline: challenge result', () {
    late _Scores scores;
    late _Challenges challenges;

    setUp(() {
      scores = _Scores(deps.matches);
      challenges = _Challenges(deps.matches);
    });

    Future<GameViewModel> play(GameViewModel vm) async {
      await vm.load();
      while (vm.state != GameState.finished) {
        if (vm.state == GameState.passingPhone) vm.ready();
        vm.answer(correctIndex(vm));
        next(vm);
      }
      return vm;
    }

    GameViewModel challenge({
      MatchRepository? matches,
      ChallengeRepository? repository,
      String matchId = 'match-1',
      bool autoDispose = true,
    }) =>
        create(
          mode: GameMode.challenge,
          challengeId: 'challenge-1',
          preset: _questions(2),
          matches: matches,
          scores: scores,
          challenges: repository ?? challenges,
          matchId: matchId,
          autoDispose: autoDispose,
        );

    test('a challenge sends its result once, after saving, and submits no score', () async {
      final vm = await play(challenge());
      await vm.finishPipeline;

      expect(challenges.sent, hasLength(1));
      final (challengeId, result) = challenges.sent.single;
      expect(challengeId, 'challenge-1');
      expect(result, same(vm.outcome!.results.single));
      expect(challenges.savedBeforeSend, [isTrue]);
      expect(scores.submitted, isEmpty);
      expect(vm.challengeSubmitFailed, isFalse);
    });

    test('solo, daily, pack and pass-and-play never send a challenge result', () async {
      final games = [
        create(preset: _questions(1), scores: scores, challenges: challenges, matchId: 'a'),
        create(
          mode: GameMode.daily,
          preset: _questions(1),
          scores: scores,
          challenges: challenges,
          matchId: 'b',
        ),
        create(
          mode: GameMode.pack,
          packId: 'pack-1',
          preset: _questions(1),
          scores: scores,
          challenges: challenges,
          matchId: 'c',
        ),
        // Even with a challenge id: pass-and-play players are guests.
        create(
          mode: GameMode.passAndPlay,
          names: const ['Sara', 'Omar'],
          challengeId: 'challenge-1',
          preset: _questions(1),
          scores: scores,
          challenges: challenges,
          matchId: 'd',
        ),
      ];
      for (final vm in games) {
        await (await play(vm)).finishPipeline;
      }

      expect(challenges.sent, isEmpty);
      expect(await deps.database.run((db) => db.query('matches')), hasLength(4));
    });

    test('ticks and actions after the end do not send it again', () async {
      final vm = await play(challenge());
      await vm.finishPipeline;

      for (var i = 0; i < 5; i++) {
        clock.advance(const Duration(seconds: 30));
        vm.checkTime();
      }
      vm.answer(0);
      vm.skip();
      vm.ready();
      vm.start();
      await vm.finishPipeline;

      expect(challenges.sent, hasLength(1));
    });

    test('a failed send sets the flag, keeps the match saved and does not crash', () async {
      final vm = await play(challenge(repository: _Challenges(deps.matches, fail: true)));
      var notified = 0;
      vm.addListener(() => notified++);

      await vm.finishPipeline;

      expect(vm.challengeSubmitFailed, isTrue);
      expect(vm.saveFailed, isFalse);
      expect(await deps.matches.loadMatch('match-1'), isNotNull);
      expect(vm.state, GameState.finished);
      expect(notified, 1);
    });

    test('a second attempt at the same challenge is refused; that match stays saved',
        () async {
      final shared = FakeChallengeRepository();

      final first = await play(challenge(repository: shared, matchId: 'match-1'));
      await first.finishPipeline;
      final second = await play(challenge(repository: shared, matchId: 'match-2'));
      await second.finishPipeline;

      expect(first.challengeSubmitFailed, isFalse);
      expect(second.challengeSubmitFailed, isTrue);
      expect(second.saveFailed, isFalse);
      expect(await deps.matches.loadMatch('match-2'), isNotNull);
      // Only the first attempt counts.
      expect(shared.results['challenge-1']!.matchId, 'match-1');
    });

    test('a failed save still sends the challenge result', () async {
      final vm = await play(challenge(matches: _Matches(deps.database, fail: true)));
      await vm.finishPipeline;

      expect(vm.saveFailed, isTrue);
      expect(challenges.sent, hasLength(1));
      expect(vm.challengeSubmitFailed, isFalse);
    });

    test('disposing right after the last answer still sends it', () async {
      final vm = challenge(autoDispose: false);
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(correctIndex(vm));
      next(vm);
      vm.dispose();

      await vm.finishPipeline;

      expect(challenges.sent, hasLength(1));
      expect(await deps.matches.loadMatch('match-1'), isNotNull);
    });

    test('after dispose, a failed send is recorded without notifying', () async {
      final vm = challenge(
        repository: _Challenges(deps.matches, fail: true),
        autoDispose: false,
      );
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      vm.answer(correctIndex(vm));
      next(vm);
      vm.dispose();

      // notifyListeners() after dispose would throw here.
      await vm.finishPipeline;

      expect(vm.challengeSubmitFailed, isTrue);
    });
  });

  group('finish status, for the Results screen', () {
    /// Plays a one-question match to its end and disposes the view-model at once,
    /// like the app does. Gives the status that travels with the outcome.
    Future<FinishStatus> finish({
      GameMode mode = GameMode.solo,
      String? challengeId,
      bool saveFails = false,
      bool scoreFails = false,
      bool challengeFails = false,
    }) async {
      final vm = create(
        mode: mode,
        challengeId: challengeId,
        preset: _questions(1),
        matches: _Matches(deps.database, fail: saveFails),
        scores: _Scores(deps.matches, fail: scoreFails),
        challenges: _Challenges(deps.matches, fail: challengeFails),
        autoDispose: false,
      );
      await vm.load();
      vm.answer(correctIndex(vm));
      next(vm);
      final status = vm.outcome!.finishStatus!;
      expect(status.done, isFalse, reason: 'the outcome is ready before the match is saved');
      expect(status.failures, isEmpty);
      vm.dispose();

      await vm.finishPipeline;
      expect(status.done, isTrue);
      // The view-model's own flags say the same.
      expect(vm.saveFailed, status.saveFailed);
      expect(vm.submitFailed, status.submitFailed);
      expect(vm.challengeSubmitFailed, status.challengeSubmitFailed);
      return status;
    }

    test('everything worked: done, no failures', () async {
      expect((await finish()).failures, isEmpty);
      expect(
        (await finish(mode: GameMode.challenge, challengeId: 'challenge-1')).failures,
        isEmpty,
      );
    });

    test('each failure is reported, also after the view-model is disposed', () async {
      expect((await finish(saveFails: true)).failures, [FinishFailure.save]);
      expect((await finish(scoreFails: true)).failures, [FinishFailure.score]);
      expect(
        (await finish(
          mode: GameMode.challenge,
          challengeId: 'challenge-1',
          challengeFails: true,
        ))
            .failures,
        [FinishFailure.challenge],
      );
    });

    test('several failures are reported in the order they happened', () async {
      final status = await finish(saveFails: true, scoreFails: true);
      expect(status.failures, [FinishFailure.save, FinishFailure.score]);
    });

    test('a match read from the database has no status', () async {
      await finish();
      expect((await deps.matches.loadMatch('match-1'))!.finishStatus, isNull);
    });

    test('listeners hear each failure once', () {
      final status = FinishStatus();
      var notified = 0;
      status
        ..addListener(() => notified++)
        ..fail(FinishFailure.save)
        ..fail(FinishFailure.save);
      expect(notified, 1);
      expect(status.failures, [FinishFailure.save]);

      status
        ..complete()
        ..complete();
      expect(notified, 2);
    });
  });
}
