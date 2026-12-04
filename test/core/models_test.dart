import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';

void main() {
  const question = Question(
    id: 'q1',
    categoryId: 9,
    difficulty: Difficulty.hard,
    text: 'Capital of France?',
    correctAnswer: 'Paris',
    incorrectAnswers: ['Rome', 'Madrid', 'Berlin'],
  );

  test('Question survives toMap/fromMap', () {
    final copy = Question.fromMap(question.toMap());

    expect(copy.id, 'q1');
    expect(copy.difficulty, Difficulty.hard);
    expect(copy.allAnswers, ['Paris', 'Rome', 'Madrid', 'Berlin']);
  });

  test('MatchResult survives toMap/fromMap, including the config and answers', () {
    final result = MatchResult(
      matchId: 'm1',
      config: const GameConfig(
        mode: GameMode.challenge,
        questionCount: 5,
        challengeId: 'c1',
        presetQuestions: [question],
      ),
      playerUid: 'u1',
      playerName: 'Sara',
      score: 315,
      answers: const [
        AnswerRecord(
          questionId: 'q1',
          questionText: 'Capital of France?',
          correctAnswer: 'Paris',
          chosenAnswer: 'Paris',
          isCorrect: true,
          timeTakenMs: 8000,
          points: 315,
        ),
      ],
      finishedAt: DateTime(2026, 12, 4, 18, 30),
    );

    final copy = MatchResult.fromMap(result.toMap());

    expect(copy.config.mode, GameMode.challenge);
    expect(copy.config.challengeId, 'c1');
    expect(copy.config.presetQuestions!.single.text, 'Capital of France?');
    expect(copy.correctCount, 1);
    expect(copy.totalTimeMs, 8000);
    expect(copy.finishedAt, DateTime(2026, 12, 4, 18, 30));
  });

  test('only solo and daily matches count for the leaderboard', () {
    expect(GameMode.solo.countsForLeaderboard, isTrue);
    expect(GameMode.daily.countsForLeaderboard, isTrue);
    expect(GameMode.passAndPlay.countsForLeaderboard, isFalse);
    expect(GameMode.pack.countsForLeaderboard, isFalse);
  });
}
