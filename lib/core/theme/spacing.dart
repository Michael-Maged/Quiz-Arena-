import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Spacing values that come from the theme, so widgets never use magic numbers.
///
/// ```dart
/// Padding(padding: EdgeInsets.all(context.spacing.md), child: ...)
/// ```
@immutable
class Spacing extends ThemeExtension<Spacing> {
  const Spacing({
    this.xs = 4,
    this.sm = 8,
    this.md = 16,
    this.lg = 24,
    this.xl = 32,
  });

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;

  @override
  Spacing copyWith({double? xs, double? sm, double? md, double? lg, double? xl}) => Spacing(
        xs: xs ?? this.xs,
        sm: sm ?? this.sm,
        md: md ?? this.md,
        lg: lg ?? this.lg,
        xl: xl ?? this.xl,
      );

  @override
  Spacing lerp(ThemeExtension<Spacing>? other, double t) {
    if (other is! Spacing) return this;
    return Spacing(
      xs: lerpDouble(xs, other.xs, t)!,
      sm: lerpDouble(sm, other.sm, t)!,
      md: lerpDouble(md, other.md, t)!,
      lg: lerpDouble(lg, other.lg, t)!,
      xl: lerpDouble(xl, other.xl, t)!,
    );
  }
}

extension SpacingContext on BuildContext {
  /// The [Spacing] of the current theme.
  Spacing get spacing => Theme.of(this).extension<Spacing>() ?? const Spacing();
}
