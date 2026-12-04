import '../contracts/contracts.dart';

/// Returns hard-coded categories and questions. Replaced by Part 2's API + cache version.
class FakeTriviaRepository implements TriviaRepository {
  static const categories = [
    Category(id: 9, name: 'General Knowledge'),
    Category(id: 17, name: 'Science & Nature'),
    Category(id: 21, name: 'Sports'),
    Category(id: 22, name: 'Geography'),
    Category(id: 23, name: 'History'),
  ];

  @override
  Future<List<Category>> getCategories() async => categories;

  @override
  Future<List<Question>> getQuestions({
    int? categoryId,
    Difficulty? difficulty,
    required int count,
  }) async {
    return List.generate(
      count,
      (i) => Question(
        id: 'fake-${categoryId ?? 0}-$i',
        categoryId: categoryId ?? 9,
        difficulty: difficulty ?? Difficulty.easy,
        text: 'Fake question ${i + 1}?',
        correctAnswer: 'Right ${i + 1}',
        incorrectAnswers: ['Wrong A${i + 1}', 'Wrong B${i + 1}', 'Wrong C${i + 1}'],
      ),
    );
  }
}
