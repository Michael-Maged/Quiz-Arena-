import 'package:flutter/foundation.dart';

import '../../../core/contracts/contracts.dart';

/// State of the History & Stats tab: the match list and the two charts.
class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel({required this._repository, required this._auth});

  /// Points on the "accuracy over the last matches" line chart.
  static const trendLength = 10;

  final MatchHistoryRepository _repository;
  final AuthRepository _auth;

  bool _isLoading = false;
  bool _hasLoaded = false;
  Object? _error;
  List<MatchSummary> _matches = const [];
  List<CategoryAccuracy> _categories = const [];
  int _request = 0;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  Object? get error => _error;

  /// `false` when nobody is signed in: there is no history to show.
  bool get hasPlayer => _auth.currentPlayer != null;

  /// Newest first.
  List<MatchSummary> get matches => _matches;

  /// Bar chart data, most played category first.
  List<CategoryAccuracy> get categories => _categories;

  /// Line chart data: the last [trendLength] matches, **oldest first** (left to right).
  List<MatchSummary> get trend => _matches.take(trendLength).toList().reversed.toList();

  /// Name of a match's category for the list.
  String categoryName(int? categoryId) {
    for (final c in _categories) {
      if (c.categoryId == categoryId) return c.categoryName;
    }
    return categoryId == null ? 'Mixed' : 'Category $categoryId';
  }

  Future<void> ensureLoaded() => _hasLoaded || _isLoading ? Future.value() : load();

  Future<void> load() async {
    final request = ++_request;
    final player = _auth.currentPlayer;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final (matches, categories) = player == null
          ? (const <MatchSummary>[], const <CategoryAccuracy>[])
          : await (
              _repository.recentMatches(playerUid: player.uid),
              _repository.accuracyByCategory(playerUid: player.uid),
            ).wait;
      if (request != _request) return;
      _matches = matches;
      _categories = categories;
      _hasLoaded = true;
    } catch (e) {
      if (request != _request) return;
      _error = e;
    } finally {
      if (request == _request) {
        _isLoading = false;
        _notify();
      }
    }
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
