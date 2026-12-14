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
}) =>
    AnswerRecord(
      questionId: 'q$i',
      questionText: text ?? 'Sample question $i?',
      correctAnswer: 'Right',
      chosenAnswer: chosen,
      isCorrect: correct,
      timeTakenMs: 1000 * (i + 1),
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
}
