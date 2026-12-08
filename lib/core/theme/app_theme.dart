import 'package:material_ui/material_ui.dart';

import 'answer_colors.dart';
import 'medal_colors.dart';
import 'spacing.dart';

/// Light and dark Material 3 themes. Owner: Part 1.
///
/// Rule for the whole team: widgets take colours, text styles and spacing **only**
/// from `Theme.of(context)` and `context.spacing`, never `Colors.x` or `TextStyle(...)`.
/// See `README.md` in this folder.
abstract final class AppTheme {
  static const _seed = Color(0xFFE8710A); // Quiz Arena orange

  /// Corner radius shared by cards, buttons and text fields.
  static const _radius = 16.0;

  static ThemeData get light => _build(Brightness.light);

  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    final text = _textTheme(brightness, scheme);
    const spacing = Spacing();
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius));
    final buttonPadding = EdgeInsets.symmetric(horizontal: spacing.lg, vertical: spacing.md);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [
        spacing,
        brightness == Brightness.dark ? MedalColors.dark : MedalColors.light,
        brightness == Brightness.dark ? AnswerColors.dark : AnswerColors.light,
      ],
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 1,
        shape: shape,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLow,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: shape,
          padding: buttonPadding,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: shape,
          padding: buttonPadding,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: text.labelLarge),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radius),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radius),
          borderSide: BorderSide(color: scheme.error),
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: spacing.md, vertical: spacing.md),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius / 2)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    );
  }

  /// The Material 3 type scale, coloured for [brightness], with bolder headings
  /// so scores and titles stand out.
  static TextTheme _textTheme(Brightness brightness, ColorScheme scheme) {
    final base = Typography.material2021(platform: TargetPlatform.android);
    final colored = brightness == Brightness.dark ? base.white : base.black;
    return colored
        .copyWith(
          displayLarge: colored.displayLarge?.copyWith(fontWeight: FontWeight.w800),
          displayMedium: colored.displayMedium?.copyWith(fontWeight: FontWeight.w800),
          displaySmall: colored.displaySmall?.copyWith(fontWeight: FontWeight.w700),
          headlineLarge: colored.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
          headlineMedium: colored.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
          headlineSmall: colored.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
          titleLarge: colored.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          titleMedium: colored.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          labelLarge: colored.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  }
}
