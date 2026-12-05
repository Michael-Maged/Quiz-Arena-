import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// The player's theme choice: light, dark or system. Owner: Part 1.
///
/// The choice is saved in `shared_preferences`. `main()` loads the preferences
/// **before** `runApp`, so the constructor can read the saved choice synchronously
/// and the very first frame already uses the right theme (no light → dark flash).
class ThemeViewModel extends ChangeNotifier {
  /// Without [preferences] (as in widget tests) the choice works but isn't saved.
  ThemeViewModel({SharedPreferences? preferences})
      : _preferences = preferences,
        _mode = _read(preferences);

  /// Key of the saved choice in `shared_preferences`.
  static const prefsKey = 'theme_mode';

  final SharedPreferences? _preferences;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  /// Changes the theme right away, then saves the choice for the next launch.
  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    await _preferences?.setString(prefsKey, mode.name);
  }

  /// The saved choice, or [ThemeMode.system] when nothing (or something unknown) is saved.
  static ThemeMode _read(SharedPreferences? preferences) {
    final saved = preferences?.getString(prefsKey);
    return ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
  }
}
