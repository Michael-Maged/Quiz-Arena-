import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/features/sync/pending_score.dart';
import 'package:quiz_arena/features/sync/pending_scores_store.dart';
import 'package:quiz_arena/features/sync/pending_scores_tables.dart';
import 'package:quiz_arena/features/sync/score_submitter_impl.dart';
import 'package:quiz_arena/features/sync/score_uploader.dart';
import 'package:quiz_arena/features/sync/sync_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Uploader that answers from a script and records what it was sent.
class _ScriptedUploader implements ScoreUploader {
  final uploaded = <String>[];
  final failFor = <String>{};
  final alreadyCountedFor = <String>{};
  Completer<void>? gate;

  @override
  Future<UploadOutcome> upload(PendingScore score) async {
    await gate?.future;
    if (failFor.contains(score.matchId)) throw Exception('no internet');
    uploaded.add(score.matchId);
    return alreadyCountedFor.contains(score.matchId)
        ? UploadOutcome.alreadyCounted
        : UploadOutcome.counted;
  }
}

PendingScore _pending(String matchId, {int minute = 0}) => PendingScore(
      matchId: matchId,
      playerUid: 'fake-uid',
      nickname: 'Tester',
      score: 100,
      mode: 'solo',
      weekId: '2026-W49',
      createdAt: DateTime(2026, 12, 4, 10, minute),
    );

MatchResult _result(String matchId, {GameMode mode = GameMode.solo, String? uid = 'fake-uid'}) =>
    MatchResult(
      matchId: matchId,
      config: GameConfig(mode: mode, questionCount: 5),
      playerUid: uid,
      playerName: 'Tester',
      score: 450,
      answers: const [],
      finishedAt: DateTime(2026, 12, 4, 21),
    );

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase appDb;
  late PendingScoresStore store;
  late _ScriptedUploader uploader;
  late SyncService sync;

  setUp(() {
    appDb = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(pendingScoresTables);
    store = PendingScoresStore(appDb);
    uploader = _ScriptedUploader();
    sync = SyncService(store: store, uploader: uploader);
  });

  tearDown(() async {
    sync.dispose();
    await appDb.close();
  });

  group('SyncService', () {
    test('success deletes the row', () async {
      await sync.enqueue(_pending('m1'));

      final report = await sync.syncNow();

      expect(report.counted, 1);
      expect(await store.count(), 0);
      expect(sync.pendingCount, 0);
    });

    test('uploads the oldest score first', () async {
      await sync.enqueue(_pending('newer', minute: 30));
      await sync.enqueue(_pending('older', minute: 5));

      await sync.syncNow();

      expect(uploader.uploaded, ['older', 'newer']);
    });

    test('failure keeps the row, counts the attempt and stops', () async {
      await sync.enqueue(_pending('m1', minute: 1));
      await sync.enqueue(_pending('m2', minute: 2));
      uploader.failFor.add('m1');

      final report = await sync.syncNow();

      expect(report.failed, 1);
      expect(uploader.uploaded, isEmpty, reason: 'stops after the first failure');
      final rows = await store.oldestFirst();
      expect(rows.map((r) => r.matchId), ['m1', 'm2']);
      expect(rows.first.attempts, 1);
      expect(rows.first.lastError, contains('no internet'));
      expect(sync.pendingCount, 2);
    });

    test('a failed score is uploaded on the next sync', () async {
      await sync.enqueue(_pending('m1'));
      uploader.failFor.add('m1');
      await sync.syncNow();

      uploader.failFor.clear();
      await sync.syncNow();

      expect(await store.count(), 0);
    });

    test('"already counted" deletes the row without counting it', () async {
      await sync.enqueue(_pending('m1'));
      uploader.alreadyCountedFor.add('m1');

      final report = await sync.syncNow();

      expect(report.counted, 0);
      expect(report.alreadyCounted, 1);
      expect(await store.count(), 0);
    });

    test('only one sync runs at a time, and a score queued meanwhile is not forgotten', () async {
      await sync.enqueue(_pending('m1', minute: 1));
      uploader.gate = Completer<void>();

      final first = sync.syncNow();
      final second = sync.syncNow();
      expect(identical(first, second), isTrue);
      expect(sync.isSyncing, isTrue);

      await sync.enqueue(_pending('m2', minute: 2));
      sync.syncNow(); // asks for one more run
      uploader.gate!.complete();
      await first;

      expect(uploader.uploaded, ['m1', 'm2']);
      expect(sync.isSyncing, isFalse);
      expect(await store.count(), 0);
    });

    test('without an uploader (Firebase not configured) scores just wait', () async {
      final offline = SyncService(store: store);
      await offline.enqueue(_pending('m1'));

      await offline.syncNow();

      expect(await store.count(), 1);
      offline.dispose();
    });

    test('end to end with Firestore: a retried upload is counted once', () async {
      final firestore = FakeFirebaseFirestore();
      final real = SyncService(store: store, uploader: FirestoreScoreUploader(firestore));
      await real.enqueue(_pending('m1'));
      await real.syncNow();

      // The "OK" was lost: the same score is queued and sent again.
      await real.enqueue(_pending('m1'));
      final report = await real.syncNow();

      expect(report.alreadyCounted, 1);
      final entry = await firestore
          .collection('leaderboards')
          .doc('global')
          .collection('entries')
          .doc('fake-uid')
          .get();
      expect(entry.data()!['totalScore'], 100);
      expect(entry.data()!['gamesPlayed'], 1);
      real.dispose();
    });
  });

  group('ScoreSubmitterImpl', () {
    late FakeAuthRepository auth;
    late ScoreSubmitterImpl submitter;

    setUp(() {
      auth = FakeAuthRepository();
      // No uploader: the score stays in the queue so the test can look at it.
      submitter = ScoreSubmitterImpl(sync: SyncService(store: store), auth: auth);
    });

    test('submitting the same match twice queues one row', () async {
      await submitter.submit(_result('m1'));
      await submitter.submit(_result('m1'));

      expect(await store.count(), 1);
    });

    test('queues the score with the week the match was played', () async {
      await submitter.submit(_result('m1'));

      final row = (await store.oldestFirst()).single;
      expect(row.score, 450);
      expect(row.weekId, '2026-W49');
      expect(row.mode, 'solo');
      expect(row.nickname, 'Tester');
    });

    test('daily matches count, other modes are not queued', () async {
      await submitter.submit(_result('daily', mode: GameMode.daily));
      await submitter.submit(_result('pass', mode: GameMode.passAndPlay));
      await submitter.submit(_result('challenge', mode: GameMode.challenge));
      await submitter.submit(_result('pack', mode: GameMode.pack));

      expect((await store.oldestFirst()).map((r) => r.matchId), ['daily']);
    });

    test('matches without a player are not queued', () async {
      await submitter.submit(_result('m1', uid: null));

      expect(await store.count(), 0);
    });

    test('guests are not queued', () async {
      await auth.signOut();
      final guest = await auth.signInAsGuest();

      await submitter.submit(_result('m1', uid: guest.uid));

      expect(await store.count(), 0);
    });
  });
}
