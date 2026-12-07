import 'package:material_ui/material_ui.dart';

/// Gold, silver and bronze for the top three places on the leaderboard.
///
/// The colour scheme has no medal colours, so they live in the theme as an
/// extension, like [Spacing]. Widgets read them with `context.medals`:
///
/// ```dart
/// final medal = context.medals.forRank(row.rank); // null after 3rd place
/// ```
@immutable
class MedalColors extends ThemeExtension<MedalColors> {
  const MedalColors({
    required this.gold,
    required this.silver,
    required this.bronze,
    required this.onMedal,
  });

  /// Bright medals on the light background.
  static const light = MedalColors(
    gold: Color(0xFFFFC107),
    silver: Color(0xFFB0BEC5),
    bronze: Color(0xFFCD7F32),
    onMedal: Color(0xDD000000),
  );

  /// Slightly softer medals, so they don't glare on the dark background.
  static const dark = MedalColors(
    gold: Color(0xFFFFD54F),
    silver: Color(0xFFCFD8DC),
    bronze: Color(0xFFD7A06B),
    onMedal: Color(0xDD000000),
  );

  final Color gold;
  final Color silver;
  final Color bronze;

  /// Text and icons on top of a medal (the rank number).
  final Color onMedal;

  /// The medal for [rank] 1, 2 or 3; `null` for every other rank.
  Color? forRank(int rank) => switch (rank) {
    1 => gold,
    2 => silver,
    3 => bronze,
    _ => null,
  };

  @override
  MedalColors copyWith({
    Color? gold,
    Color? silver,
    Color? bronze,
    Color? onMedal,
  }) => MedalColors(
    gold: gold ?? this.gold,
    silver: silver ?? this.silver,
    bronze: bronze ?? this.bronze,
    onMedal: onMedal ?? this.onMedal,
  );

  @override
  MedalColors lerp(ThemeExtension<MedalColors>? other, double t) {
    if (other is! MedalColors) return this;
    return MedalColors(
      gold: Color.lerp(gold, other.gold, t)!,
      silver: Color.lerp(silver, other.silver, t)!,
      bronze: Color.lerp(bronze, other.bronze, t)!,
      onMedal: Color.lerp(onMedal, other.onMedal, t)!,
    );
  }
}

extension MedalColorsContext on BuildContext {
  /// The [MedalColors] of the current theme (the light ones if the theme has none).
  MedalColors get medals =>
      Theme.of(this).extension<MedalColors>() ?? MedalColors.light;
}
