import 'package:material_ui/material_ui.dart';

import '../../../../core/contracts/contracts.dart';
import '../../../../core/theme/spacing.dart';
import '../../logic/scoring.dart';

/// The countdown: a bar that empties in 20 s and the seconds left.
///
/// It only **shows** the time. The time itself is worked out by `GameViewModel` from the
/// question's deadline, so rotating the screen never resets it.
class GameTimerBar extends StatelessWidget {
  const GameTimerBar({super.key, required this.secondsLeft, required this.fraction});

  final int secondsLeft;

  /// 1.0 when the question appears, 0.0 when the time is up.
  final double fraction;

  /// From this many seconds the bar turns to the error colour.
  static const hurrySeconds = 5;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final hurry = secondsLeft <= hurrySeconds;
    final color = hurry ? scheme.error : scheme.primary;
    return Semantics(
      label: '$secondsLeft seconds left',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(Icons.timer_outlined, color: color),
          SizedBox(width: context.spacing.sm),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(context.spacing.xs),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: context.spacing.sm,
                color: color,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ),
          SizedBox(width: context.spacing.sm),
          Text(
            '$secondsLeft s',
            key: const ValueKey('time-left'),
            style: text.titleMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// The current score and streak (with its multiplier), and whose turn it is in
/// pass-and-play.
class ScoreStreakRow extends StatelessWidget {
  const ScoreStreakRow({
    super.key,
    required this.score,
    required this.streak,
    this.playerName,
  });

  final int score;
  final int streak;

  /// Shown only in pass-and-play.
  final String? playerName;

  @override
  Widget build(BuildContext context) {
    final multiplier = Scoring.multiplier(streak);
    final bonus = multiplier > 1 ? '  ×${_format(multiplier)}' : '';
    return Wrap(
      spacing: context.spacing.sm,
      runSpacing: context.spacing.sm,
      children: [
        if (playerName != null)
          Chip(
            key: const ValueKey('player-turn'),
            avatar: const Icon(Icons.person_outline),
            label: Text("$playerName's turn"),
          ),
        Chip(
          key: const ValueKey('score'),
          avatar: const Icon(Icons.star_outline),
          label: Text('Score $score'),
        ),
        Chip(
          key: const ValueKey('streak'),
          avatar: const Icon(Icons.local_fire_department_outlined),
          label: Text('Streak $streak$bonus'),
        ),
      ],
    );
  }

  static String _format(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();
}

/// The question text, its difficulty and, once answered, how it went.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.question,
    this.feedback,
  });

  final Question question;

  /// "+315 points", "Wrong answer", "Time's up!"; `null` while the question is open.
  final String? feedback;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final spacing = context.spacing;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _difficultyLabel(question.difficulty),
              style: text.labelLarge?.copyWith(color: scheme.primary),
            ),
            SizedBox(height: spacing.sm),
            Text(question.text, key: const ValueKey('question-text'), style: text.headlineSmall),
            if (feedback != null) ...[
              SizedBox(height: spacing.sm),
              Text(
                feedback!,
                key: const ValueKey('answer-feedback'),
                style: text.titleMedium?.copyWith(color: scheme.secondary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _difficultyLabel(Difficulty d) => switch (d) {
        Difficulty.easy => 'Easy',
        Difficulty.medium => 'Medium',
        Difficulty.hard => 'Hard',
      };
}

/// The 50/50 and Skip buttons. A used lifeline is greyed out for the rest of the match.
class LifelineBar extends StatelessWidget {
  const LifelineBar({
    super.key,
    required this.onFiftyFifty,
    required this.onSkip,
  });

  /// `null` when 50/50 can't be used (already used, or the question is answered).
  final VoidCallback? onFiftyFifty;

  /// `null` when Skip can't be used.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('lifeline-fifty-fifty'),
            onPressed: onFiftyFifty,
            icon: const Icon(Icons.exposure_outlined),
            label: const Text('50/50'),
          ),
        ),
        SizedBox(width: context.spacing.sm),
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('lifeline-skip'),
            onPressed: onSkip,
            icon: const Icon(Icons.skip_next_outlined),
            label: const Text('Skip'),
          ),
        ),
      ],
    );
  }
}
