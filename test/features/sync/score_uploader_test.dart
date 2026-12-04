import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/sync/pending_score.dart';
import 'package:quiz_arena/features/sync/score_uploader.dart';

PendingScore _score(String matchId, int score, {String weekId = '2026-W49'}) => PendingScore(
      matchId: matchId,
      playerUid: 'u1',
      nickname: 'Tester',
      score: score,
      mode: 'solo',
      weekId: weekId,
      createdAt: DateTime(2026, 12, 4),
    );

void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreScoreUploader uploader;

  Future<Map<String, dynamic>?> global() async => (await firestore
          .collection('leaderboards')
          .doc('global')
          .collection('entries')
          .doc('u1')
          .get())
      .data();

  Future<Map<String, dynamic>?> weekly(String weekId) async => (await firestore
          .collection('leaderboards')
          .doc('weekly_$weekId')
          .collection('entries')
          .doc('u1')
          .get())
      .data();

  setUp(() {
    firestore = FakeFirebaseFirestore();
    uploader = FirestoreScoreUploader(firestore);
  });

  test('a new score is added to the totals and leaves a marker', () async {
    expect(await uploader.upload(_score('m1', 300)), UploadOutcome.counted);

    expect((await global())!['totalScore'], 300);
    expect((await global())!['gamesPlayed'], 1);
    expect((await global())!['nickname'], 'Tester');
    expect((await weekly('2026-W49'))!['bestScore'], 300);
    expect((await firestore.collection('scores').doc('m1').get()).exists, isTrue);
  });

  test('the same match uploaded twice is counted once', () async {
    await uploader.upload(_score('m1', 300));

    expect(await uploader.upload(_score('m1', 300)), UploadOutcome.alreadyCounted);

    expect((await global())!['totalScore'], 300);
    expect((await global())!['gamesPlayed'], 1);
  });

  test('different matches add up in the global total', () async {
    await uploader.upload(_score('m1', 300));
    await uploader.upload(_score('m2', 200));

    expect((await global())!['totalScore'], 500);
    expect((await global())!['gamesPlayed'], 2);
  });

  test('best weekly score: 300 then 200 keeps 300', () async {
    await uploader.upload(_score('m1', 300));
    await uploader.upload(_score('m2', 200));

    expect((await weekly('2026-W49'))!['bestScore'], 300);
  });

  test('best weekly score: 300 then 500 becomes 500', () async {
    await uploader.upload(_score('m1', 300));
    await uploader.upload(_score('m2', 500));

    expect((await weekly('2026-W49'))!['bestScore'], 500);
  });

  test('each week has its own best score', () async {
    await uploader.upload(_score('m1', 300, weekId: '2026-W49'));
    await uploader.upload(_score('m2', 100, weekId: '2026-W50'));

    expect((await weekly('2026-W49'))!['bestScore'], 300);
    expect((await weekly('2026-W50'))!['bestScore'], 100);
  });
}
