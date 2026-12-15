// foundation has its own Category annotation; ours is the quiz category model.
import 'package:flutter/foundation.dart' hide Category;

import '../../../core/contracts/contracts.dart';
import '../repositories/offline_categories.dart';
import 'setup_voice_command.dart';

/// The mic's answer: [message] to show and say, [start] = start the game now.
typedef VoiceReply = ({String message, bool start});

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

/// One pass-and-play player on Setup.
///
/// [id] never changes while the player is listed, so the screen can key the name
/// field on it: removing player 2 doesn't move player 3's text into player 2's field.
@immutable
class PlayerEntry {
  const PlayerEntry({required this.id, required this.name});

  final int id;
  final String name;

  PlayerEntry copyWith({String? name}) => PlayerEntry(id: id, name: name ?? this.name);
}

/// State of the Game Setup screen. Owner: Part 2.
///
/// Everything the player picks or types lives here, not in the widgets, so rotating
/// the device (which swaps the phone and tablet layouts) loses nothing.
class SetupViewModel extends ChangeNotifier {
  SetupViewModel({required this._trivia, required this._auth});

  static const minQuestions = 5;
  static const maxQuestions = 50;
  static const defaultQuestions = 10;
  static const minPlayers = 2;
  static const maxPlayers = 4;

  final TriviaRepository _trivia;
  final AuthRepository _auth;

  GameMode _mode = GameMode.solo;
  List<Category> _categories = const [];
  bool _loadingCategories = false;
  String? _categoriesError;
  int? _categoryId;
  DifficultyOption _difficulty = DifficultyOption.any;
  int _questionCount = defaultQuestions;
  List<PlayerEntry> _players = const [
    PlayerEntry(id: 0, name: 'Player 1'),
    PlayerEntry(id: 1, name: 'Player 2'),
  ];
  int _nextPlayerId = 2;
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

  /// Saved questions per category id while offline, `null` while online.
  Map<int, int>? _offlineCounts;

  /// `true` when the categories came from the saved ones (no internet).
  bool get offline => _offlineCounts != null;

  /// "History (32 offline)" while offline, just "History" while online.
  String categoryLabel(Category category) {
    final count = _offlineCounts?[category.id];
    return count == null ? category.name : '${category.name} ($count offline)';
  }

  /// "Any category (120 offline)" while offline: every saved question listed.
  String get anyCategoryLabel {
    final counts = _offlineCounts;
    if (counts == null) return 'Any category';
    final total = _categories.fold(0, (sum, c) => sum + (counts[c.id] ?? 0));
    return 'Any category ($total offline)';
  }

  /// Loads the categories once. Call again with [force] to load them again:
  /// Setup does it each time it opens, so the list follows the connection
  /// (every category online, only the saved ones offline).
  Future<void> loadCategories({bool force = false}) async {
    if (_loadingCategories || (_categories.isNotEmpty && !force)) return;
    _loadingCategories = true;
    _categoriesError = null;
    _notify();
    try {
      _categories = await _trivia.getCategories();
      // Only the real repository knows about offline; fakes simply count as online.
      _offlineCounts = switch (_trivia) {
        final OfflineCategories offline => offline.offlineQuestionCounts,
        _ => null,
      };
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

  /// The pass-and-play players, in turn order.
  List<PlayerEntry> get players => _players;

  bool get canAddPlayer => _players.length < maxPlayers;
  bool get canRemovePlayer => _players.length > minPlayers;

  /// Adds a player named "Player N" (up to [maxPlayers]), with the first N not
  /// already taken, so the new name is never a repeat.
  void addPlayer() {
    if (!canAddPlayer) return;
    final taken = {for (final p in _players) _normalize(p.name)};
    var n = 1;
    while (taken.contains('player $n')) {
      n++;
    }
    _players = [..._players, PlayerEntry(id: _nextPlayerId++, name: 'Player $n')];
    _notify();
  }

  /// Removes the player with [id] (down to [minPlayers]).
  void removePlayer(int id) {
    if (!canRemovePlayer) return;
    _players = [
      for (final p in _players)
        if (p.id != id) p,
    ];
    _notify();
  }

  void setPlayerName(int id, String name) {
    _players = [
      for (final p in _players) p.id == id ? p.copyWith(name: name) : p,
    ];
    _notify();
  }

  /// "Sara" and "sara " are the same name.
  static String _normalize(String name) => name.trim().toLowerCase();

  /// The error to show under player [id]'s name field, or `null`.
  ///
  /// A repeated name is reported on the later field only, so the first one stays clean.
  String? playerNameError(int id) {
    final index = _players.indexWhere((p) => p.id == id);
    if (index < 0) return null;
    final name = _normalize(_players[index].name);
    if (name.isEmpty) return 'Enter a name';
    for (var i = 0; i < index; i++) {
      if (_normalize(_players[i].name) == name) return 'Each player needs a different name';
    }
    return null;
  }

  bool get _playersValid =>
      _players.length >= minPlayers &&
      _players.length <= maxPlayers &&
      _players.every((p) => playerNameError(p.id) == null);

  /// "Start" stays disabled until this is `true`.
  bool get canStart => questionCountError == null && (!isPassAndPlay || _playersValid);

  /// The game to start, or `null` while something is invalid.
  GameConfig? buildConfig() {
    if (!canStart) return null;
    return GameConfig(
      mode: _mode,
      categoryId: _categoryId,
      difficulty: _difficulty.difficulty,
      questionCount: _questionCount,
      playerNames: isPassAndPlay
          ? [for (final p in _players) p.name.trim()]
          : [_auth.currentPlayer?.nickname ?? 'Player'],
    );
  }

  /// Applies a voice command ("twenty questions", "hard", "start", ...).
  ///
  /// Returns what to show and say back, and whether to start the game now; or
  /// `null` when [spoken] is not a Setup command (the mic then tries Part 1's
  /// commands, like "open leaderboard").
  VoiceReply? applyVoiceCommand(String spoken) {
    final command = SetupVoiceCommand.parse(spoken);
    if (command.isEmpty) return null;

    final count = command.count;
    if (count != null && (count < minQuestions || count > maxQuestions)) {
      return (message: 'Say a number from $minQuestions to $maxQuestions', start: false);
    }

    final done = <String>[];
    if (command.mode case final mode?) {
      setMode(mode);
      done.add(mode == GameMode.passAndPlay ? 'Pass and play' : 'Solo');
    }
    if (command.difficulty case final difficulty?) {
      setDifficulty(difficulty);
      done.add(difficulty == DifficultyOption.any ? 'Any difficulty' : difficulty.label);
    }
    if (count != null) {
      setQuestionCount(count);
      done.add('$count questions');
    }
    if (command.start) {
      // Same rule as the Start button: only when everything is valid.
      if (!canStart) {
        return (message: [...done, "Can't start yet: check the players' names"].join('. '),
            start: false);
      }
      done.add('Starting');
    }
    return (message: done.join(', '), start: command.start);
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
