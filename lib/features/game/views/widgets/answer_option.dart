import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/answer_colors.dart';
import '../../../../core/theme/spacing.dart';

/// How one answer option looks right now.
enum AnswerOptionState {
  /// Can be tapped.
  idle,

  /// The correct answer, shown after the question is answered (green).
  correct,

  /// The player's wrong pick (red).
  wrong,

  /// Any other option after the question is answered.
  faded,

  /// Removed by 50/50. Keeps its place, so the other options don't move.
  hidden,
}

/// One answer button: the letter (A–D), the answer and, once answered, a ✓ or ✗.
///
/// Built once and used by both layouts: the phone's single column and the 2×2 grid on
/// tablets and in landscape. With [fill] it fills the grid cell it is given.
/// The colours come from the theme (`colorScheme` and [AnswerColors]).
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.letter,
    required this.text,
    required this.state,
    this.onTap,
    this.fill = false,
  });

  final String letter;
  final String text;
  final AnswerOptionState state;

  /// `null` makes the option read-only (after answering, or while not playing).
  final VoidCallback? onTap;

  /// Fill the space given by the parent (grid cell) instead of hugging the text.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final styles = Theme.of(context).textTheme;
    final answers = context.answerColors;
    final spacing = context.spacing;

    final (Color background, Color foreground, IconData? icon) = switch (state) {
      AnswerOptionState.correct => (answers.correct, answers.onCorrect, Icons.check_circle),
      AnswerOptionState.wrong => (answers.wrong, answers.onWrong, Icons.cancel),
      _ => (scheme.surfaceContainerHigh, scheme.onSurface, null),
    };

    // The letter badge: theme colours before answering, inverted colours after.
    final revealed = state == AnswerOptionState.correct || state == AnswerOptionState.wrong;
    final badge = revealed ? foreground : scheme.primaryContainer;
    final onBadge = revealed ? background : scheme.onPrimaryContainer;

    final content = Padding(
      padding: EdgeInsets.all(spacing.md),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: badge,
            child: Text(letter, style: styles.titleMedium?.copyWith(color: onBadge)),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            child: Text(
              text,
              style: styles.titleMedium?.copyWith(color: foreground),
              maxLines: fill ? 4 : null,
              overflow: fill ? TextOverflow.ellipsis : null,
            ),
          ),
          if (icon != null) ...[
            SizedBox(width: spacing.sm),
            Icon(icon, color: foreground),
          ],
        ],
      ),
    );

    Widget option = Card(
      color: background,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: fill ? Center(child: content) : content,
      ),
    );

    option = Semantics(
      button: true,
      enabled: onTap != null,
      label: 'Option $letter: $text${switch (state) {
        AnswerOptionState.correct => ', correct answer',
        AnswerOptionState.wrong => ', wrong',
        _ => '',
      }}',
      excludeSemantics: true,
      child: option,
    );

    return switch (state) {
      AnswerOptionState.hidden => IgnorePointer(
          child: ExcludeSemantics(child: Opacity(opacity: 0, child: option)),
        ),
      AnswerOptionState.faded => Opacity(opacity: 0.5, child: option),
      _ => option,
    };
  }
}
