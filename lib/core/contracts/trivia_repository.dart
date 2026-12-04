import 'models/category.dart';
import 'models/enums.dart';
import 'models/question.dart';

/// Categories and questions (from the API, or the cache when offline).
/// Owner: Part 2. Used by Parts 1, 3 and 5.
abstract interface class TriviaRepository {
  Future<List<Category>> getCategories();

  /// Returns [count] questions. [categoryId] and [difficulty] `null` mean "any".
  Future<List<Question>> getQuestions({
    int? categoryId,
    Difficulty? difficulty,
    required int count,
  });
}
