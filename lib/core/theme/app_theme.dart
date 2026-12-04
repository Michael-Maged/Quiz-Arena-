import 'package:material_ui/material_ui.dart';

import 'spacing.dart';

/// Light and dark Material 3 themes. Owner: Part 1 (this is the starting version).
///
/// Rule for the whole team: widgets take colours, text styles and spacing **only**
/// from `Theme.of(context)` and `context.spacing`, never `Colors.x` or `TextStyle(...)`.
abstract final class AppTheme {
  static const _seed = Color(0xFFE8710A); // Quiz Arena orange

  static ThemeData get light => _build(Brightness.light);

  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: const [Spacing()],
    );
  }
}
