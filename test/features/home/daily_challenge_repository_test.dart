import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/features/home/repositories/daily_challenge_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Counts calls, and can run [beforeReturning] to simulate another player.
class _CountingTrivia extends FakeTriviaRepository {
  int calls = 0;
  Future<void> Function()? beforeReturning;

  @override
  Future<List<Question>> getQuestions({
    int? categoryId,
    Difficulty? difficulty,
    required int count,
  }) async {
    calls++;
    await beforeReturning?.call();
    return super.getQuestions(count: count);
  }
}

final _today = DateTime(2026, 12, 5, 9);

Map<String, Object?> _theirQuestion(int i) => Question(
      id: 'theirs-$i',
      text: 'Their question $i?',
      correctAnswer: 'Yes',
      incorrectAnswers: const ['No', 'Maybe', 'Never'],
    ).toMap();

void main() {
  late FakeFirebaseFirestore firestore;
  late _CountingTrivia trivia;
  late SharedPreferences prefs;
  late DailyChallengeRepository repository;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    trivia = _CountingTrivia();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repository = DailyChallengeRepository(
      trivia: trivia,
      firestore: firestore,
      preferences: prefs,
    );
  });

  test('the day key is the local date', () {
    expect(DailyChallengeRepository.dayKey(_today), '2026-12-05');
  });

  test('the first player of the day creates the challenge', () async {
    final questions = await repository.questionsFor(_today);

    expect(questions, hasLength(DailyChallengeRepository.questionCount));
    final doc = await firestore.doc('daily/2026-12-05').get();
    expect(doc.exists, isTrue);
    expect(doc.data()!['questions'], hasLength(10));
  });

  test('an existing challenge is read, not created again', () async {
    await firestore.doc('daily/2026-12-05').set({
      'questions': [for (var i = 0; i < 10; i++) _theirQuestion(i)],
    });

    final questions = await repository.questionsFor(_today);

    expect(questions.first.id, 'theirs-0');
    expect(trivia.calls, 0);
  });

  test('if another player creates it first, their questions are used', () async {
    // Another player writes the document while we are fetching our questions.
    trivia.beforeReturning = () => firestore.doc('daily/2026-12-05').set({
          'questions': [for (var i = 0; i < 10; i++) _theirQuestion(i)],
        });

    final questions = await repository.questionsFor(_today);

    expect(questions.first.id, 'theirs-0');
    final stored = (await firestore.doc('daily/2026-12-05').get()).data()!;
    expect((stored['questions'] as List).first['id'], 'theirs-0');
  });

  test('a second call the same day reuses the loaded questions', () async {
    final first = await repository.questionsFor(_today);
    final second = await repository.questionsFor(_today.add(const Duration(hours: 5)));

    expect(identical(first, second), isTrue);
    expect(trivia.calls, 1);
  });

  test('without Firebase the questions come straight from the trivia repository', () async {
    final local = DailyChallengeRepository(trivia: trivia);

    expect(await local.questionsFor(_today), hasLength(10));
  });

  group('one attempt per day', () {
    test('not played before marking', () {
      expect(repository.hasPlayed(_today), isFalse);
    });

    test('played after marking, the same day only', () async {
      await repository.markPlayed(_today);

      expect(repository.hasPlayed(_today.add(const Duration(hours: 3))), isTrue);
      expect(repository.hasPlayed(DateTime(2026, 12, 6)), isFalse);
    });
  });
}
