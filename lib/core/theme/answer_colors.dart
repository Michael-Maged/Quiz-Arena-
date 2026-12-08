import 'package:material_ui/material_ui.dart';

/// The colours of a correct and a wrong answer on the Question screen. Owner: Part 3.
///
/// The colour scheme has an error colour but no "success" green, so both live in the
/// theme as an extension, like [MedalColors]. Widgets read them with
/// `context.answerColors`:
///
/// ```dart
/// final colors = context.answerColors;
/// Card(color: colors.correct, child: Text('Paris', style: TextStyle(color: colors.onCorrect)));
/// ```
@immutable
class AnswerColors extends ThemeExtension<AnswerColors> {
  const AnswerColors({
    required this.correct,
    required this.onCorrect,
    required this.wrong,
    required this.onWrong,
  });

  /// Soft green and red containers with dark text on the light background.
  static const light = AnswerColors(
    correct: Color(0xFFC8F0CF),
    onCorrect: Color(0xFF0B3D17),
    wrong: Color(0xFFFFDAD6),
    onWrong: Color(0xFF410002),
  );

  /// Deep green and red containers with light text on the dark background.
  static const dark = AnswerColors(
    correct: Color(0xFF1E5631),
    onCorrect: Color(0xFFC8F0CF),
    wrong: Color(0xFF93000A),
    onWrong: Color(0xFFFFDAD6),
  );

  /// Background of the correct option once the question is answered.
  final Color correct;

  /// Text and icons on [correct].
  final Color onCorrect;

  /// Background of the option the player picked when it was wrong.
  final Color wrong;

  /// Text and icons on [wrong].
  final Color onWrong;

  @override
  AnswerColors copyWith({
    Color? correct,
    Color? onCorrect,
    Color? wrong,
    Color? onWrong,
  }) => AnswerColors(
    correct: correct ?? this.correct,
    onCorrect: onCorrect ?? this.onCorrect,
    wrong: wrong ?? this.wrong,
    onWrong: onWrong ?? this.onWrong,
  );

  @override
  AnswerColors lerp(ThemeExtension<AnswerColors>? other, double t) {
    if (other is! AnswerColors) return this;
    return AnswerColors(
      correct: Color.lerp(correct, other.correct, t)!,
      onCorrect: Color.lerp(onCorrect, other.onCorrect, t)!,
      wrong: Color.lerp(wrong, other.wrong, t)!,
      onWrong: Color.lerp(onWrong, other.onWrong, t)!,
    );
  }
}

extension AnswerColorsContext on BuildContext {
  /// The [AnswerColors] of the current theme (the light ones if the theme has none).
  AnswerColors get answerColors =>
      Theme.of(this).extension<AnswerColors>() ?? AnswerColors.light;
}
