import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/features/setup/repositories/offline_categories.dart';

/// A trivia repository that acts like `TriviaRepositoryImpl` offline: only the
/// categories with saved questions, and their counts. Set [offlineQuestionCounts]
/// to `null` to act online again.
class FakeOfflineTrivia extends FakeTriviaRepository implements OfflineCategories {
  static const science = Category(id: 17, name: 'Science & Nature');
  static const history = Category(id: 23, name: 'History');

  @override
  Map<int, int>? offlineQuestionCounts = {17: 32, 23: 10};

  @override
  Future<List<Category>> getCategories() async {
    return offlineQuestionCounts == null
        ? FakeTriviaRepository.categories
        : const [science, history];
  }
}
