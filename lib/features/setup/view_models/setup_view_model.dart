import 'package:flutter/foundation.dart';

import '../../../core/contracts/contracts.dart';

/// The difficulty choices on Setup. [any] means "don't filter by difficulty".
enum DifficultyOption {
  any('Any', null),
  easy('Easy', Difficulty.easy),
  medium('Medium', Difficulty.medium),
  hard('Hard', Difficulty.hard);

  const DifficultyOption(this.label, this.difficulty);

  final String label;

  /// The value passed to [GameConfig.difficulty]; `null` for [any].
  final Difficulty? difficulty;
}

/// State of the Game Setup screen. Owner: Part 2.
///
/// Everything the player picks or types lives here, not in the widgets, so rotating
/// the device (which swaps the phone and tablet layouts) loses nothing.
class SetupViewModel extends ChangeNotifier {
  SetupViewModel({required TriviaRepository trivia, required AuthRepository auth})
      : _trivia = trivia,
        _auth = auth;

  static const minQuestions = 5;
  static const maxQuestions = 50;
  static const defaultQuestions = 10;

  final TriviaRepository _trivia;
  final AuthRepository _auth;

  GameMode _mode = GameMode.solo;
  List<Category> _categories = const [];
  bool _loadingCategories = false;
  String? _categoriesError;
  int? _categoryId;
  DifficultyOption _difficulty = DifficultyOption.any;
  int _questionCount = defaultQuestions;
  bool _disposed = false;

  /// [GameMode.solo] or [GameMode.passAndPlay].
  GameMode get mode => _mode;
  bool get isPassAndPlay => _mode == GameMode.passAndPlay;

  List<Category> get categories => _categories;
  bool get loadingCategories => _loadingCategories;

  /// Why the categories couldn't load, or `null`.
  String? get categoriesError => _categoriesError;

  /// The picked category, or `null` for "Any category".
  int? get categoryId => _categoryId;

  DifficultyOption get difficulty => _difficulty;
  int get questionCount => _questionCount;

  /// Called by the screen before its first build, with the mode from the route
  /// (`?mode=solo|pass`). Doesn't notify: nothing is listening yet.
  void open(GameMode mode) {
    _mode = mode == GameMode.passAndPlay ? GameMode.passAndPlay : GameMode.solo;
  }

  void setMode(GameMode mode) {
    final next = mode == GameMode.passAndPlay ? GameMode.passAndPlay : GameMode.solo;
    if (next == _mode) return;
    _mode = next;
    _notify();
  }

  /// Loads the categories once. Call again (`force`) to retry after an error.
  Future<void> loadCategories({bool force = false}) async {
    if (_loadingCategories || (_categories.isNotEmpty && !force)) return;
    _loadingCategories = true;
    _categoriesError = null;
    _notify();
    try {
      _categories = await _trivia.getCategories();
      // The saved choice may no longer exist (for example offline with less cached).
      if (_categoryId != null && !_categories.any((c) => c.id == _categoryId)) {
        _categoryId = null;
      }
    } catch (_) {
      _categoriesError = "Couldn't load the categories. Check your connection and try again";
    } finally {
      _loadingCategories = false;
      _notify();
    }
  }

  /// `null` picks "Any category".
  void selectCategory(int? id) {
    if (id == _categoryId) return;
    _categoryId = id;
    _notify();
  }

  void setDifficulty(DifficultyOption option) {
    if (option == _difficulty) return;
    _difficulty = option;
    _notify();
  }

  /// Kept between [minQuestions] and [maxQuestions].
  void setQuestionCount(int count) {
    final clamped = count.clamp(minQuestions, maxQuestions);
    if (clamped == _questionCount) return;
    _questionCount = clamped;
    _notify();
  }

  /// The slider already keeps it in range; this checks it again.
  String? get questionCountError =>
      _questionCount < minQuestions || _questionCount > maxQuestions
          ? 'Choose between $minQuestions and $maxQuestions questions'
          : null;

  bool get canStart => questionCountError == null;

  /// The game to start, or `null` while something is invalid.
  GameConfig? buildConfig() {
    if (!canStart) return null;
    return GameConfig(
      mode: _mode,
      categoryId: _categoryId,
      difficulty: _difficulty.difficulty,
      questionCount: _questionCount,
      playerNames: [_auth.currentPlayer?.nickname ?? 'Player'],
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
