import 'package:flutter/foundation.dart';

import '../../../core/contracts/contracts.dart';
import '../../../core/voice/voice_settings.dart';
import '../../auth/auth_exception.dart';
import '../repositories/profile_repository.dart';

/// State of the Profile & Settings tab: nickname, avatar, voice settings and
/// logout. The theme switch uses `ThemeViewModel` directly. Owner: Part 1.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required this._auth,
    required this._profile,
    required this._voice,
  });

  /// The avatars a player can pick (the view shows one icon for each).
  static const avatars = ['person', 'rocket', 'pets', 'star', 'bolt', 'psychology'];

  final AuthRepository _auth;
  final ProfileRepository _profile;
  final VoiceSettings _voice;

  String _avatar = avatars.first;
  String? _error;
  bool _signingOut = false;
  bool _disposed = false;

  PlayerProfile? get player => _auth.currentPlayer;
  String get avatar => _avatar;
  bool get voiceEnabled => _voice.enabled;
  double get speechRate => _voice.rate;
  bool get signingOut => _signingOut;
  String? get error => _error;

  /// Loads the saved avatar. Called when the tab opens.
  Future<void> load() async {
    final player = this.player;
    if (player == null) return;
    final saved = await _profile.avatar(player.uid);
    _avatar = avatars.contains(saved) ? saved! : avatars.first;
    _notify();
  }

  Future<void> setAvatar(String avatar) async {
    final player = this.player;
    if (player == null || !avatars.contains(avatar) || avatar == _avatar) return;
    _avatar = avatar;
    _notify();
    await _profile.setAvatar(player, avatar);
  }

  Future<void> setVoiceEnabled(bool value) async {
    await _voice.setEnabled(value);
    _notify();
  }

  /// Called while the slider moves, so the value updates at once.
  Future<void> setSpeechRate(double value) async {
    await _voice.setRate(value);
    _notify();
  }

  /// Returns `true` when the player is signed out (the view then opens Login).
  Future<bool> signOut() async {
    if (_signingOut) return false;
    _signingOut = true;
    _error = null;
    _notify();
    try {
      await _auth.signOut();
      return true;
    } catch (e) {
      _error = AuthException.from(e).message;
      return false;
    } finally {
      _signingOut = false;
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
