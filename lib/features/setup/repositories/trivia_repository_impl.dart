import 'package:sqflite_sqlcipher/sqlite_api.dart';

import '../../../core/contracts/contracts.dart';
import '../../../core/network/api_exception.dart';
import '../data_sources/opentdb_api.dart';
import '../data_sources/question_cache.dart';
import '../models/question_dto.dart';
import 'offline_categories.dart';

/// The real [TriviaRepository]: the API when online, the cache when offline.
/// Owner: Part 2. Replaces `FakeTriviaRepository` in `setup_providers.dart`.
///
/// - **Online**: get from the API → save in the cache → return.
/// - **Offline, or the API fails**: take from the cache, with the no-repeat rule.
///   Offline, Setup lists only categories with saved questions and reads
///   [offlineQuestionCounts] to show "(32 offline)".
///
/// The screens only see `Category` and `Question`: they never know which one
/// was used.
class TriviaRepositoryImpl implements TriviaRepository, OfflineCategories {
  TriviaRepositoryImpl({required this._api, required this._cache});

  final OpenTdbApi _api;
  final QuestionCache _cache;

  Map<int, int>? _offlineCounts;

  @override
  Map<int, int>? get offlineQuestionCounts => _offlineCounts;

  @override
  Future<List<Category>> getCategories() async {
    try {
      final categories = [
        for (final dto in await _api.fetchCategories()) dto.toCategory(),
      ];
      await _saveSafely(() => _cache.saveCategories(categories));
      _offlineCounts = null; // online
      return categories;
    } on ApiException {
      // Offline (or the API failed): only the saved categories that have saved
      // questions, because a game can't start in the others.
      final counts = await _cache.questionCounts();
      final playable = [
        for (final category in await _cache.categories())
          if ((counts[category.id] ?? 0) > 0) category,
      ];
      if (playable.isEmpty) rethrow; // nothing saved yet: let Setup show the error
      _offlineCounts = counts;
      return playable;
    }
  }

  @override
  Future<List<Question>> getQuestions({
    int? categoryId,
    Difficulty? difficulty,
    required int count,
  }) async {
    try {
      final dtos = await _api.fetchQuestions(
        amount: count,
        categoryId: categoryId,
        difficulty: difficulty,
      );
      final questions = await _toQuestions(dtos, categoryId);
      await _saveSafely(() => _cache.saveQuestions(questions));
      return questions;
    } on NotEnoughQuestionsException {
      // The API answered: this choice really has too few questions. Playing a few
      // cached ones instead would hide that, so Setup shows the message.
      rethrow;
    } on ApiException {
      // No internet, timeout, rate limit, server error → saved questions.
      final cached = await _cache.takeQuestions(
        categoryId: categoryId,
        difficulty: difficulty,
        count: count,
      );
      if (cached.isEmpty) rethrow; // nothing saved for this choice
      return cached; // can be fewer than count if fewer are saved
    }
  }

  /// DTO → [Question]. The API only sends the category's **name**, so for
  /// "any category" the id is found among the saved categories.
  /// An unknown name gives `null`: the question is still played, only not saved.
  Future<List<Question>> _toQuestions(List<QuestionDto> dtos, int? categoryId) async {
    final idByName = categoryId == null ? await _categoryIdsByName() : const <String, int>{};
    return [
      for (final dto in dtos) dto.toQuestion(categoryId: categoryId ?? idByName[dto.category]),
    ];
  }

  Future<Map<String, int>> _categoryIdsByName() async {
    try {
      return {for (final c in await _cache.categories()) c.name: c.id};
    } on DatabaseException {
      return const {};
    }
  }

  /// Saving to the cache must never break online play: if the database fails,
  /// the player still gets the questions (they just aren't saved this time).
  Future<void> _saveSafely(Future<void> Function() save) async {
    try {
      await save();
    } on DatabaseException {
      // Ignored on purpose, see above.
    }
  }
}
