import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/theme/answer_colors.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';

void main() {
  test('both themes carry their own answer colours', () {
    expect(AppTheme.light.extension<AnswerColors>(), AnswerColors.light);
    expect(AppTheme.dark.extension<AnswerColors>(), AnswerColors.dark);
  });

  test('correct and wrong are different colours, with readable text', () {
    for (final colors in [AnswerColors.light, AnswerColors.dark]) {
      expect(colors.correct, isNot(colors.wrong));
      expect(colors.onCorrect, isNot(colors.correct));
      expect(colors.onWrong, isNot(colors.wrong));
    }
  });

  test('lerp goes from one set to the other', () {
    expect(AnswerColors.light.lerp(AnswerColors.dark, 0).correct, AnswerColors.light.correct);
    expect(AnswerColors.light.lerp(AnswerColors.dark, 1).wrong, AnswerColors.dark.wrong);
  });
}
