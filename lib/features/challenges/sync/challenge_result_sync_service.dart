import 'dart:async';

import '../../../core/contracts/challenge_repository.dart';
import '../../../core/contracts/models/enums.dart';
import '../../../core/contracts/models/match_result.dart';
import 'pending_challenge_result.dart';
import 'pending_challenge_results_store.dart';

/// Persists challenge attempts before sending them and retries queued results
/// when the app starts, resumes, or regains connectivity.
class ChallengeResultSyncService implements ChallengeRepository {
  ChallengeResultSyncService({required this.store, required this.uploader});

  final PendingChallengeResultsStore store;
  final ChallengeRepository? uploader;

  Future<void>? _running;
  bool _runAgain = false;

  @override
  Future<void> submitChallengeResult(
    String challengeId,
    MatchResult result,
  ) async {
    if (result.config.mode != GameMode.challenge ||
        result.config.challengeId != challengeId) {
      throw ArgumentError('The result does not belong to this challenge.');
    }
    final playerUid = result.playerUid;
    if (playerUid == null || playerUid.trim().isEmpty) {
      throw StateError('Sign in with an account to submit a challenge result.');
    }
    final questions = result.config.presetQuestions;
    if (questions == null ||
        questions.length != result.config.questionCount ||
        result.answers.length != questions.length) {
      throw StateError('Only a completed challenge attempt can be queued.');
    }
    for (var index = 0; index < questions.length; index++) {
      if (result.answers[index].questionId != questions[index].id) {
        throw StateError(
          'The challenge result does not match its question sequence.',
        );
      }
    }
    if (result.score < 0 || result.score > 30000 || result.totalTimeMs < 0) {
      throw ArgumentError(
        'Challenge scores and times are outside valid limits.',
      );
    }

    await store.add(
      PendingChallengeResult(
        challengeId: challengeId,
        playerUid: playerUid,
        result: result,
      ),
    );
    unawaited(syncNow());
  }

  Future<void> syncNow() {
    final running = _running;
    if (running != null) {
      _runAgain = true;
      return running;
    }
    final run = _syncUntilDone();
    _running = run;
    return run;
  }

  Future<void> _syncUntilDone() async {
    try {
      var failed = false;
      do {
        _runAgain = false;
        failed = await _syncOnce();
      } while (_runAgain && !failed);
    } finally {
      _running = null;
    }
  }

  Future<bool> _syncOnce() async {
    final uploader = this.uploader;
    if (uploader == null) return false;

    for (final pending in await store.oldestFirst()) {
      try {
        await uploader.submitChallengeResult(
          pending.challengeId,
          pending.result,
        );
        await store.remove(pending.challengeId, pending.playerUid);
      } catch (error) {
        await store.markFailed(
          pending.challengeId,
          pending.playerUid,
          error.toString(),
        );
        return true;
      }
    }
    return false;
  }
}
