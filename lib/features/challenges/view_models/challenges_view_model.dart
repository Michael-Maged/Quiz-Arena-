import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../../../core/contracts/auth_repository.dart';
import '../../../core/contracts/models/category.dart';
import '../../../core/contracts/models/challenge.dart';
import '../../../core/contracts/models/enums.dart';
import '../../../core/contracts/models/player_profile.dart';
import '../../../core/contracts/trivia_repository.dart';
import '../repositories/friend_challenge_repository.dart';

class ChallengesViewModel extends ChangeNotifier {
  ChallengesViewModel({
    required FriendChallengeRepository challenges,
    required TriviaRepository trivia,
    required AuthRepository auth,
  }) : this._(challenges, trivia, auth);

  ChallengesViewModel._(this._challenges, this._trivia, this._auth);

  final FriendChallengeRepository _challenges;
  final TriviaRepository _trivia;
  final AuthRepository _auth;

  List<Category> _categories = const [];
  Category? _selectedCategory;
  Difficulty _difficulty = Difficulty.medium;
  int _questionCount = 10;
  List<PlayerProfile> _matchingPlayers = const [];
  PlayerProfile? _selectedPlayer;
  List<Challenge> _sentChallenges = const [];
  List<Challenge> _receivedChallenges = const [];
  bool _loadingCategories = false;
  bool _searchingPlayers = false;
  bool _sending = false;
  bool _loadingChallenges = false;
  String? _categoryError;
  String? _searchError;
  String? _challengeError;
  int _searchGeneration = 0;
  int _challengeGeneration = 0;
  bool _disposed = false;

  List<Category> get categories => _categories;
  Category? get selectedCategory => _selectedCategory;
  Difficulty get difficulty => _difficulty;
  int get questionCount => _questionCount;
  List<PlayerProfile> get matchingPlayers => _matchingPlayers;
  PlayerProfile? get selectedPlayer => _selectedPlayer;
  List<Challenge> get sentChallenges => _sentChallenges;
  List<Challenge> get receivedChallenges => _receivedChallenges;
  bool get loadingCategories => _loadingCategories;
  bool get searchingPlayers => _searchingPlayers;
  bool get sending => _sending;
  bool get loadingChallenges => _loadingChallenges;
  String? get categoryError => _categoryError;
  String? get searchError => _searchError;
  String? get challengeError => _challengeError;

  Future<void> loadCategories() async {
    _loadingCategories = true;
    _categoryError = null;
    notifyListeners();
    try {
      _categories = await _trivia.getCategories();
      if (_selectedCategory == null && _categories.isNotEmpty) {
        _selectedCategory = _categories.first;
      }
    } catch (error) {
      _categoryError = error.toString();
    } finally {
      if (!_disposed) {
        _loadingCategories = false;
        notifyListeners();
      }
    }
  }

  Future<void> searchPlayers(String query) async {
    final normalizedQuery = query.trim();
    _selectedPlayer = null;
    _matchingPlayers = const [];
    _searchError = null;
    final generation = ++_searchGeneration;
    final currentPlayer = _auth.currentPlayer;
    if (normalizedQuery.length < 2) {
      _searchingPlayers = false;
      notifyListeners();
      return;
    }
    if (currentPlayer == null || currentPlayer.isGuest) {
      _searchingPlayers = false;
      _searchError = 'Sign in with an account to find friends.';
      notifyListeners();
      return;
    }

    _searchingPlayers = true;
    notifyListeners();
    try {
      final players = await _challenges.searchPlayers(
        nicknamePrefix: normalizedQuery,
        excludingUid: currentPlayer.uid,
      );
      if (_disposed || generation != _searchGeneration) return;
      _matchingPlayers = players;
    } catch (error) {
      if (_disposed || generation != _searchGeneration) return;
      _searchError = error.toString();
    } finally {
      if (!_disposed && generation == _searchGeneration) {
        _searchingPlayers = false;
        notifyListeners();
      }
    }
  }

  void selectPlayer(PlayerProfile player) {
    _selectedPlayer = player;
    notifyListeners();
  }

  void selectCategory(Category? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void selectDifficulty(Difficulty difficulty) {
    _difficulty = difficulty;
    notifyListeners();
  }

  void selectQuestionCount(int count) {
    _questionCount = count;
    notifyListeners();
  }

  Future<Challenge> sendChallenge() async {
    final fromPlayer = _auth.currentPlayer;
    final toPlayer = _selectedPlayer;
    final category = _selectedCategory;
    if (fromPlayer == null || fromPlayer.isGuest) {
      throw StateError('Sign in with an account to challenge a friend.');
    }
    if (toPlayer == null) {
      throw StateError('Choose a friend before sending the challenge.');
    }
    if (category == null) {
      throw StateError('Choose a category before sending the challenge.');
    }

    _sending = true;
    notifyListeners();
    try {
      final questions = await _trivia.getQuestions(
        categoryId: category.id,
        difficulty: _difficulty,
        count: _questionCount,
      );
      if (questions.length != _questionCount) {
        throw StateError(
          'Only ${questions.length} matching questions are available. '
          'Choose another category or difficulty.',
        );
      }
      return await _challenges.createChallenge(
        fromPlayer: fromPlayer,
        toPlayer: toPlayer,
        questions: questions,
      );
    } finally {
      if (!_disposed) {
        _sending = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadChallenges() async {
    final player = _auth.currentPlayer;
    final generation = ++_challengeGeneration;
    _challengeError = null;
    if (player == null || player.isGuest) {
      _challengeError = 'Sign in with an account to view friend challenges.';
      _sentChallenges = const [];
      _receivedChallenges = const [];
      _loadingChallenges = false;
      notifyListeners();
      return;
    }

    _loadingChallenges = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _challenges.getSentChallenges(player.uid),
        _challenges.getReceivedChallenges(player.uid),
      ]);
      if (_disposed || generation != _challengeGeneration) return;
      _sentChallenges = results[0];
      _receivedChallenges = results[1];
    } catch (error) {
      if (_disposed || generation != _challengeGeneration) return;
      _challengeError = error.toString();
    } finally {
      if (!_disposed && generation == _challengeGeneration) {
        _loadingChallenges = false;
        notifyListeners();
      }
    }
  }

  Future<Challenge?> getChallenge(String id) => _challenges.getChallenge(id);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
