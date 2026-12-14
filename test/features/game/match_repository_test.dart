import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/database/table_definition.dart';
import 'package:quiz_arena/features/game/data_sources/match_tables.dart';
import 'package:quiz_arena/features/game/models/game_outcome.dart';
import 'package:quiz_arena/features/game/repositories/match_repository.dart';
import 'package:quiz_arena/features/history/repositories/match_history_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Test only: makes inserting an answer whose question text is `BREAK` fail, so a
/// save can be made to fail halfway through, after some rows were written.
const _breakingTrigger = TableDefinition(
  name: 'test_breaking_trigger',
  createStatements: [
    '''
    CREATE TRIGGER IF NOT EXISTS fail_on_break BEFORE INSERT ON match_answers
    WHEN NEW.question_text = 'BREAK'
    BEGIN SELECT RAISE(ABORT, 'broken answer'); END
    ''',
  ],
);

final _startedAt = DateTime.utc(2026, 12, 1, 10);
final _finishedAt = DateTime.utc(2026, 12, 1, 10, 3);

AnswerRecord _answer(
  int i, {
  String? chosen = 'Right',
  bool correct = true,
  int points = 150,
  String? text,
  int? ms,
}) =>
    AnswerRecord(
      questionId: 'q$i',
      questionText: text ?? 'Sample question $i?',
      correctAnswer: 'Right',
      chosenAnswer: chosen,
      isCorrect: correct,
      timeTakenMs: ms ?? 1000 * (i + 1),
      points: points,
    );

/// Three answers: correct (150), skipped (0), time ran out (0).
List<AnswerRecord> _soloAnswers() => [
      _answer(0),
      _answer(1, chosen: null, correct: false, points: 0),
      _answer(2, chosen: null, correct: false, points: 0),
    ];

GameOutcome _outcome({
  String matchId = 'match-1',
  GameConfig config = const GameConfig(
    mode: GameMode.solo,
    questionCount: 3,
    categoryId: 9,
    difficulty: Difficulty.medium,
  ),
  String? playerUid = 'uid-1',
  Map<String, List<AnswerRecord>>? answersByPlayer,
}) {
  final players = answersByPlayer ?? {'Tester': _soloAnswers()};
  return GameOutcome(
    config: config,
    startedAt: _startedAt,
    results: [
      for (final entry in players.entries)
        MatchResult(
          matchId: matchId,
          config: config,
          playerUid: playerUid,
          playerName: entry.key,
          score: entry.value.fold(0, (sum, a) => sum + a.points),
          answers: entry.value,
          finishedAt: _finishedAt,
        ),
    ],
  );
}

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase database;
  late MatchRepository repository;

  Future<List<Map<String, Object?>>> matches() =>
      database.run((db) => db.query('matches'));

  Future<List<Map<String, Object?>>> answers() =>
      database.run((db) => db.query('match_answers', orderBy: 'id'));

  setUp(() {
    database = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(matchTables)
      ..registerTables(_breakingTrigger);
    repository = MatchRepository(database);
  });

  tearDown(() => database.close());

  test('a solo match saves its row and every answer with the right values', () async {
    await repository.saveMatch(_outcome());

    expect(await matches(), [
      {
        'id': 'match-1',
        'player_uid': 'uid-1',
        'mode': 'solo',
        'category_id': 9,
        'difficulty': 'medium',
        'question_count': 3,
        'challenge_id': null,
        'pack_id': null,
        'started_at': _startedAt.millisecondsSinceEpoch,
        'finished_at': _finishedAt.millisecondsSinceEpoch,
      },
    ]);

    final rows = await answers();
    expect(rows, hasLength(3));
    expect(rows.first, {
      'id': rows.first['id'],
      'match_id': 'match-1',
      'player_name': 'Tester',
      'question_order': 0,
      'question_text': 'Sample question 0?',
      'correct_answer': 'Right',
      'chosen_answer': 'Right',
      'is_correct': 1,
      'time_taken_ms': 1000,
      'points': 150,
    });
    expect([for (final r in rows) r['question_order']], [0, 1, 2]);
    // Skipped and time ran out: no chosen answer, not correct, 0 points.
    for (final row in rows.skip(1)) {
      expect(row['chosen_answer'], isNull);
      expect(row['is_correct'], 0);
      expect(row['points'], 0);
    }
  });

  test('challenge and pack ids are saved', () async {
    await repository.saveMatch(
      _outcome(
        config: const GameConfig(
          mode: GameMode.challenge,
          questionCount: 3,
          challengeId: 'challenge-1',
          packId: 'pack-1',
        ),
      ),
    );

    final row = (await matches()).single;
    expect(row['mode'], 'challenge');
    expect(row['challenge_id'], 'challenge-1');
    expect(row['pack_id'], 'pack-1');
    expect(row['category_id'], isNull);
    expect(row['difficulty'], isNull);
  });

  test('pass-and-play: one match row, every player\'s answers, player_uid NULL', () async {
    const config = GameConfig(
      mode: GameMode.passAndPlay,
      questionCount: 2,
      playerNames: ['Sara', 'Omar', 'Lina'],
    );
    await repository.saveMatch(
      _outcome(
        config: config,
        playerUid: null,
        answersByPlayer: {
          'Sara': [_answer(0), _answer(1)],
          'Omar': [_answer(0, chosen: 'Wrong 1', correct: false, points: 0), _answer(1)],
          'Lina': [_answer(0), _answer(1, chosen: null, correct: false, points: 0)],
        },
      ),
    );

    final row = (await matches()).single;
    expect(row['mode'], 'passAndPlay');
    expect(row['player_uid'], isNull);
    expect(row['question_count'], 2);

    final rows = await answers();
    expect(rows, hasLength(6));
    expect(
      [for (final r in rows) '${r['player_name']}:${r['question_order']}'],
      ['Sara:0', 'Sara:1', 'Omar:0', 'Omar:1', 'Lina:0', 'Lina:1'],
    );
    expect(rows.every((r) => r['match_id'] == 'match-1'), isTrue);
  });

  test('pass-and-play never stores a uid, even if a result carries one', () async {
    await repository.saveMatch(
      _outcome(
        config: const GameConfig(mode: GameMode.passAndPlay, questionCount: 3),
        playerUid: 'uid-1',
      ),
    );

    expect((await matches()).single['player_uid'], isNull);
  });

  test('saving the same match twice keeps the first save and adds nothing', () async {
    await repository.saveMatch(_outcome());
    await repository.saveMatch(_outcome());
    // A different outcome with the same id must not replace the first one.
    await repository.saveMatch(
      _outcome(answersByPlayer: {
        'Someone else': [_answer(0, points: 999)],
      }),
    );

    expect(await matches(), hasLength(1));
    final rows = await answers();
    expect(rows, hasLength(3));
    expect(rows.every((r) => r['player_name'] == 'Tester'), isTrue);
    expect((await matches()).single['question_count'], 3);
  });

  test('a failure halfway leaves nothing behind (one transaction)', () async {
    final broken = _outcome(
      answersByPlayer: {
        'Tester': [_answer(0), _answer(1, text: 'BREAK'), _answer(2)],
      },
    );

    await expectLater(repository.saveMatch(broken), throwsA(isA<DatabaseException>()));

    expect(await matches(), isEmpty);
    expect(await answers(), isEmpty);

    // The database still works, and the match can be saved once it is valid.
    await repository.saveMatch(_outcome());
    expect(await matches(), hasLength(1));
    expect(await answers(), hasLength(3));
  });

  test("Part 4's history reads the saved match with its score and correct count", () async {
    await repository.saveMatch(_outcome());

    final history = MatchHistoryRepositoryImpl(database);
    final summary = (await history.recentMatches(playerUid: 'uid-1')).single;

    expect(summary.matchId, 'match-1');
    expect(summary.mode, GameMode.solo);
    expect(summary.categoryId, 9);
    expect(summary.score, 150);
    expect(summary.correctCount, 1);
    expect(summary.questionCount, 3);
    expect(summary.finishedAt, _finishedAt.toLocal());
  });

  group('loadMatch', () {
    /// Every saved field of [actual]'s answers equals [expected]'s, and the
    /// question ids are made up from the position.
    void expectSameAnswers(List<AnswerRecord> actual, List<AnswerRecord> expected) {
      expect(actual, hasLength(expected.length));
      for (var i = 0; i < expected.length; i++) {
        final a = actual[i];
        final e = expected[i];
        expect(a.questionId, 'q$i');
        expect(a.questionText, e.questionText);
        expect(a.correctAnswer, e.correctAnswer);
        expect(a.chosenAnswer, e.chosenAnswer);
        expect(a.isCorrect, e.isCorrect);
        expect(a.timeTakenMs, e.timeTakenMs);
        expect(a.points, e.points);
      }
    }

    test('an unknown id gives null', () async {
      expect(await repository.loadMatch('no-such-match'), isNull);
    });

    test('solo round trip: config, times, score and every answer', () async {
      final saved = _outcome();
      await repository.saveMatch(saved);

      final loaded = (await repository.loadMatch('match-1'))!;

      expect(loaded.matchId, 'match-1');
      expect(loaded.isPassAndPlay, isFalse);
      expect(loaded.startedAt.isAtSameMomentAs(_startedAt), isTrue);
      expect(loaded.finishedAt.isAtSameMomentAs(_finishedAt), isTrue);

      final config = loaded.config;
      expect(config.mode, GameMode.solo);
      expect(config.categoryId, 9);
      expect(config.difficulty, Difficulty.medium);
      expect(config.questionCount, 3);
      expect(config.playerNames, ['Tester']);
      expect(config.challengeId, isNull);
      expect(config.packId, isNull);
      expect(config.presetQuestions, isNull);

      final result = loaded.results.single;
      expect(result.matchId, 'match-1');
      expect(result.playerUid, 'uid-1');
      expect(result.playerName, 'Tester');
      expect(result.score, 150);
      expect(result.correctCount, 1);
      expect(result.totalTimeMs, saved.results.single.totalTimeMs);
      expect(result.finishedAt.isAtSameMomentAs(_finishedAt), isTrue);
      expectSameAnswers(result.answers, saved.results.single.answers);
      // The skipped and the timed-out answers come back without a chosen answer.
      expect([for (final a in result.answers) a.chosenAnswer], ['Right', null, null]);
    });

    test('3-player pass-and-play round trip: order, scores, answers, ranking', () async {
      const config = GameConfig(
        mode: GameMode.passAndPlay,
        questionCount: 2,
        playerNames: ['Sara', 'Omar', 'Lina'],
      );
      final saved = _outcome(
        config: config,
        playerUid: null,
        answersByPlayer: {
          // 300 points.
          'Sara': [_answer(0), _answer(1)],
          // 150 points in 3 s.
          'Omar': [_answer(0, chosen: 'Wrong 1', correct: false, points: 0), _answer(1)],
          // 150 points in 1 s: ahead of Omar on the tie.
          'Lina': [
            _answer(0, ms: 500),
            _answer(1, chosen: null, correct: false, points: 0, ms: 500),
          ],
        },
      );
      await repository.saveMatch(saved);

      final loaded = (await repository.loadMatch('match-1'))!;

      expect(loaded.isPassAndPlay, isTrue);
      expect(loaded.config.mode, GameMode.passAndPlay);
      expect(loaded.config.playerNames, ['Sara', 'Omar', 'Lina']);
      expect([for (final r in loaded.results) r.playerName], ['Sara', 'Omar', 'Lina']);
      expect([for (final r in loaded.results) r.score], [300, 150, 150]);
      expect(loaded.results.every((r) => r.playerUid == null), isTrue);
      expect(loaded.results.every((r) => r.matchId == 'match-1'), isTrue);
      for (var i = 0; i < saved.results.length; i++) {
        expectSameAnswers(loaded.results[i].answers, saved.results[i].answers);
      }

      expect([for (final r in loaded.ranking) r.playerName], ['Sara', 'Lina', 'Omar']);
      expect(
        [for (final r in loaded.ranking) r.playerName],
        [for (final r in saved.ranking) r.playerName],
      );
    });

    test('two players with the same name stay two players', () async {
      // _outcome() keys the players by name, so this outcome is built by hand.
      const config = GameConfig(mode: GameMode.passAndPlay, questionCount: 2);
      MatchResult result(int points) => MatchResult(
            matchId: 'match-1',
            config: config,
            playerUid: null,
            playerName: 'Sam',
            score: points * 2,
            answers: [_answer(0, points: points), _answer(1, points: points)],
            finishedAt: _finishedAt,
          );
      await repository.saveMatch(
        GameOutcome(config: config, startedAt: _startedAt, results: [result(100), result(50)]),
      );

      final loaded = (await repository.loadMatch('match-1'))!;

      expect([for (final r in loaded.results) r.score], [200, 100]);
      expect([for (final r in loaded.results) r.answers.length], [2, 2]);
    });

    test('a challenge match keeps its challengeId, a pack match its packId', () async {
      await repository.saveMatch(
        _outcome(
          matchId: 'challenge-match',
          config: const GameConfig(
            mode: GameMode.challenge,
            questionCount: 3,
            challengeId: 'challenge-1',
          ),
        ),
      );
      await repository.saveMatch(
        _outcome(
          matchId: 'pack-match',
          config: const GameConfig(mode: GameMode.pack, questionCount: 3, packId: 'pack-1'),
        ),
      );

      final challenge = (await repository.loadMatch('challenge-match'))!;
      expect(challenge.config.mode, GameMode.challenge);
      expect(challenge.config.challengeId, 'challenge-1');
      expect(challenge.config.packId, isNull);

      final pack = (await repository.loadMatch('pack-match'))!;
      expect(pack.config.mode, GameMode.pack);
      expect(pack.config.packId, 'pack-1');
      expect(pack.config.challengeId, isNull);
    });

    test('loads only its own match when several are saved', () async {
      await repository.saveMatch(_outcome(matchId: 'a'));
      await repository.saveMatch(
        _outcome(matchId: 'b', answersByPlayer: {'Other': [_answer(0, points: 40)]}),
      );

      final a = (await repository.loadMatch('a'))!;
      final b = (await repository.loadMatch('b'))!;

      expect(a.results.single.answers, hasLength(3));
      expect(b.results.single.playerName, 'Other');
      expect(b.results.single.score, 40);
    });

    test('the answers are read through idx_answers_match, without a sort', () async {
      final plan = await database.run(
        (db) => db.rawQuery('EXPLAIN QUERY PLAN ${MatchRepository.answersQuery}', ['x']),
      );
      final details = [for (final row in plan) row['detail']! as String].join('\n');

      expect(details, contains('idx_answers_match'));
      expect(details, isNot(contains('TEMP B-TREE')));
    });
  });
}
