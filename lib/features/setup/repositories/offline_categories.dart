/// What Setup needs to know about offline play. Owner: Part 2.
///
/// `TriviaRepositoryImpl` implements it. It is not in the shared
/// `TriviaRepository` contract, so the other parts and the fakes don't change:
/// Setup simply checks `trivia is OfflineCategories`.
abstract interface class OfflineCategories {
  /// After `getCategories()`: the number of saved questions per category id when
  /// the list came from the cache (offline), or `null` when it came from the API.
  Map<int, int>? get offlineQuestionCounts;
}
