import 'package:flutter/foundation.dart';

import 'pending_score.dart';
import 'pending_scores_store.dart';
import 'score_uploader.dart';

/// What one [SyncService.syncNow] run did.
class SyncReport {
  const SyncReport({this.counted = 0, this.alreadyCounted = 0, this.failed = 0});

  final int counted;
  final int alreadyCounted;
  final int failed;
}

/// Uploads the `pending_scores` queue, oldest first.
///
/// - success or "already counted" → the row is deleted;
/// - failure → `attempts + 1`, the error is saved, the row stays, and the run stops
///   (the next trigger tries again).
///
/// Only one run happens at a time. A call during a run asks for one more run
/// afterwards, so a score queued in the middle of a sync is not forgotten.
///
/// [pendingCount] and [isSyncing] drive the "2 scores waiting to upload" chip.
class SyncService extends ChangeNotifier {
  SyncService({required this._store, this._uploader});

  final PendingScoresStore _store;

  /// `null` while Firebase is not configured: scores just wait in the queue.
  final ScoreUploader? _uploader;

  Future<SyncReport>? _running;
  bool _runAgain = false;
  int _pendingCount = 0;
  bool _disposed = false;

  int get pendingCount => _pendingCount;

  bool get isSyncing => _running != null;

  /// Adds a score to the queue. Returns `false` if it was already queued.
  Future<bool> enqueue(PendingScore score) async {
    final added = await _store.add(score);
    await refreshCount();
    return added;
  }

  /// Re-reads how many scores are waiting.
  Future<void> refreshCount() async {
    final count = await _store.count();
    if (count != _pendingCount) {
      _pendingCount = count;
      _notify();
    }
  }

  /// Uploads everything waiting. Safe to call from anywhere, any number of times.
  Future<SyncReport> syncNow() {
    final running = _running;
    if (running != null) {
      _runAgain = true;
      return running;
    }
    final run = _runUntilDone();
    _running = run;
    _notify();
    return run;
  }

  Future<SyncReport> _runUntilDone() async {
    var counted = 0, already = 0, failed = 0;
    try {
      do {
        _runAgain = false;
        final report = await _runOnce();
        counted += report.counted;
        already += report.alreadyCounted;
        failed += report.failed;
        // After a failure, wait for the next trigger instead of retrying right away.
      } while (_runAgain && failed == 0);
      return SyncReport(counted: counted, alreadyCounted: already, failed: failed);
    } finally {
      _running = null;
      await refreshCount();
      _notify();
    }
  }

  Future<SyncReport> _runOnce() async {
    final uploader = _uploader;
    if (uploader == null) return const SyncReport();

    var counted = 0, already = 0;
    for (final score in await _store.oldestFirst()) {
      try {
        final outcome = await uploader.upload(score);
        await _store.remove(score.matchId);
        if (outcome == UploadOutcome.counted) {
          counted++;
        } else {
          already++;
        }
      } catch (error) {
        await _store.markFailed(score.matchId, error.toString());
        return SyncReport(counted: counted, alreadyCounted: already, failed: 1);
      }
    }
    return SyncReport(counted: counted, alreadyCounted: already);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
