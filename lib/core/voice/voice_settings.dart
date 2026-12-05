import 'package:shared_preferences/shared_preferences.dart';

/// The player's voice settings, saved in `shared_preferences`. Owner: Part 1.
///
/// Changed in the Profile tab; read by the voice service (reading questions aloud
/// and voice commands).
class VoiceSettings {
  /// Without [preferences] (as in widget tests) the settings work but aren't saved.
  VoiceSettings({this._preferences});

  static const enabledKey = 'voice_enabled';
  static const rateKey = 'voice_rate';

  /// Speech rate limits for `flutter_tts` on Android: 0.5 is normal speed.
  static const minRate = 0.25;
  static const maxRate = 1.0;
  static const defaultRate = 0.5;

  final SharedPreferences? _preferences;

  bool? _enabledInMemory;
  double? _rateInMemory;

  /// Whether questions are read aloud and the mic button is shown. On by default.
  bool get enabled => _enabledInMemory ?? _preferences?.getBool(enabledKey) ?? true;

  /// Always between [minRate] and [maxRate].
  double get rate {
    final saved = _rateInMemory ?? _preferences?.getDouble(rateKey) ?? defaultRate;
    return saved.clamp(minRate, maxRate);
  }

  Future<void> setEnabled(bool value) async {
    _enabledInMemory = value;
    await _preferences?.setBool(enabledKey, value);
  }

  Future<void> setRate(double value) async {
    final rate = value.clamp(minRate, maxRate);
    _rateInMemory = rate;
    await _preferences?.setDouble(rateKey, rate);
  }
}
