import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/contracts/contracts.dart';
import '../auth_exception.dart';

/// State of the splash, login, register and forgot-password screens. Owner: Part 1.
///
/// The screens call one method per button and read [isLoading] and [error]. Each
/// action returns `true` when it worked, so the screen knows when to navigate.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required this._repository,
    this.sessionTimeout = const Duration(seconds: 5),
  });

  /// How long the splash waits for Firebase to report the saved session.
  final Duration sessionTimeout;

  final AuthRepository _repository;

  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  bool get isLoading => _isLoading;

  /// The last error, ready to show, or `null`.
  String? get error => _error;

  PlayerProfile? get currentPlayer => _repository.currentPlayer;

  /// For the splash screen: waits until the signed-in player (or nobody) is known.
  /// Returns `true` when someone is signed in. Gives up after [sessionTimeout].
  Future<bool> restoreSession() async {
    try {
      final player = await _repository.authChanges().first.timeout(sessionTimeout);
      return player != null;
    } catch (_) {
      return false; // no answer in time → let the player sign in again
    }
  }

  Future<bool> signIn({required String email, required String password}) =>
      _run(() => _repository.signIn(email: email, password: password));

  Future<bool> register({
    required String email,
    required String password,
    required String nickname,
  }) =>
      _run(() => _repository.register(email: email, password: password, nickname: nickname));

  Future<bool> signInAsGuest() => _run(_repository.signInAsGuest);

  Future<bool> sendPasswordReset(String email) =>
      _run(() => _repository.sendPasswordReset(email));

  Future<bool> signOut() => _run(_repository.signOut);

  /// Called when a screen opens, so it doesn't show an error from another screen.
  void clearError() {
    if (_error == null) return;
    _error = null;
    _notify();
  }

  /// Runs one action at a time: shows loading, then success or the error message.
  Future<bool> _run(Future<Object?> Function() action) async {
    if (_isLoading) return false; // ignore a second tap while busy
    _isLoading = true;
    _error = null;
    _notify();
    try {
      await action();
      return true;
    } catch (e) {
      _error = AuthException.from(e).message;
      return false;
    } finally {
      _isLoading = false;
      _notify();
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
