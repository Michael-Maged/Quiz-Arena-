import 'package:flutter/foundation.dart';

import '../../../core/contracts/contracts.dart';
import '../../sync/sync_service.dart';
import '../../sync/week_id.dart';
import '../repositories/leaderboard_repository.dart';

/// One row on screen.
class LeaderboardRow {
  const LeaderboardRow({required this.rank, required this.entry, required this.isMe});

  final int rank;
  final LeaderboardEntry entry;

  /// The signed-in player's own row: highlighted.
  final bool isMe;
}

/// State of the Leaderboard tab.
///
/// Lives above the tab (in the providers), so the Global / This week choice and the
/// loaded rows survive rotation and switching tabs.
class LeaderboardViewModel extends ChangeNotifier {
  LeaderboardViewModel({
    required this._repository,
    required this._auth,
    this._sync,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _lastPending = _sync?.pendingCount ?? 0;
    _sync?.addListener(_onSyncChanged);
  }

  static const topCount = 50;

  final LeaderboardRepository _repository;
  final AuthRepository _auth;
  final SyncService? _sync;
  final DateTime Function() _clock;

  LeaderboardScope _scope = LeaderboardScope.global;
  bool _isLoading = false;
  bool _hasLoaded = false;
  Object? _error;
  List<LeaderboardRow> _rows = const [];
  LeaderboardRow? _pinnedMe;
  int _lastPending = 0;
  int _request = 0;
  bool _disposed = false;

  LeaderboardScope get scope => _scope;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;

  /// The last load failed (shown with a "Try again" button).
  Object? get error => _error;

  /// The top players, best first.
  List<LeaderboardRow> get rows => _rows;

  /// The player's own row when they are **not** in [rows] (pinned at the bottom).
  LeaderboardRow? get pinnedMe => _pinnedMe;

  /// Scores on this device still waiting to be uploaded.
  int get pendingCount => _sync?.pendingCount ?? 0;

  /// The ISO week shown on the weekly board, e.g. `2026-W49`.
  String get weekId => isoWeekId(_clock());

  /// Loads the first time only (call from the tab's `initState`).
  Future<void> ensureLoaded() => _hasLoaded || _isLoading ? Future.value() : load();

  Future<void> setScope(LeaderboardScope scope) async {
    if (scope == _scope) return;
    _scope = scope;
    _rows = const [];
    _pinnedMe = null;
    await load();
  }

  Future<void> load() async {
    final request = ++_request;
    final scope = _scope;
    final weekId = this.weekId;
    final me = _auth.currentPlayer;
    _isLoading = true;
    _error = null;
    _notify();

    try {
      final top = await _repository.top(scope: scope, weekId: weekId, limit: topCount);
      final rows = [
        for (var i = 0; i < top.length; i++)
          LeaderboardRow(rank: i + 1, entry: top[i], isMe: top[i].uid == me?.uid),
      ];

      LeaderboardRow? pinned;
      if (me != null && !me.isGuest && !rows.any((r) => r.isMe)) {
        final mine = await _repository.rankOf(scope: scope, weekId: weekId, uid: me.uid);
        if (mine != null) pinned = LeaderboardRow(rank: mine.rank, entry: mine.entry, isMe: true);
      }

      if (request != _request) return; // a newer load (e.g. the other scope) won
      _rows = rows;
      _pinnedMe = pinned;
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

  void _onSyncChanged() {
    final pending = pendingCount;
    // Scores were just uploaded: show the new totals.
    final uploaded = pending < _lastPending;
    _lastPending = pending;
    _notify();
    if (uploaded && _hasLoaded) load();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sync?.removeListener(_onSyncChanged);
    super.dispose();
  }
}
