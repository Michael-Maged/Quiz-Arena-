import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/contracts.dart';
import '../../../core/theme/answer_colors.dart';
import '../../../core/theme/medal_colors.dart';
import '../../../core/theme/spacing.dart';
import '../../game/models/finish_status.dart';
import '../../game/models/game_outcome.dart';
import '../../game/repositories/match_repository.dart';
import '../view_models/results_view_model.dart';

/// The `/results` page: one [ResultsViewModel] per finished match, created above the
/// screen's layout switch so rotating keeps the reviewed player.
///
/// The `extra` of the route is either the [outcome] of the game that just ended, or
/// the [matchId] of a saved match (from the history list), read with [MatchRepository].
class ResultsPage extends StatelessWidget {
  const ResultsPage({super.key, this.outcome, this.matchId});

  final GameOutcome? outcome;

  /// Ignored when there is an [outcome].
  final String? matchId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ResultsViewModel>(
      create: (context) {
        final id = matchId;
        if (outcome != null || id == null) return ResultsViewModel(outcome: outcome);
        return ResultsViewModel.saved(
          matchId: id,
          matches: context.read<MatchRepository>(),
        )..load();
      },
      child: const ResultsScreen(),
    );
  }
}

/// Screen 5, Results & Review: final score, correct answers out of total, total time,
/// and every question with the player's answer, the correct one and the time taken.
/// In pass-and-play, a ranking of the players. Owner: Part 3.
///
/// - **Phone (narrower than [wideBreakpoint])**: one scrolling column.
/// - **Tablet / landscape**: summary and ranking on the left, the review on the right.
///
/// "Play again" and "Home" stay at the bottom on every layout.
///
/// If the match that was just played could not be saved or sent, a [SnackBar] says so
/// (one per failure, one after the other), also when that happens after the screen
/// opened. The result stays usable.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  static const wideBreakpoint = 600.0;

  /// What the player is told about a [failure].
  static String failureMessage(FinishFailure failure) => switch (failure) {
        FinishFailure.save => 'This match could not be saved on this device.',
        FinishFailure.score => 'Your score could not be sent to the leaderboard.',
        FinishFailure.challenge => 'Your challenge result could not be sent.',
      };

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  /// `null` for a match read from the database: it has nothing left to save or send.
  FinishStatus? _finishStatus;

  /// How many failures were already shown, so each one is shown once.
  int _shownFailures = 0;

  @override
  void initState() {
    super.initState();
    _finishStatus = context.read<ResultsViewModel>().outcome?.finishStatus;
    _finishStatus?.addListener(_showFailures);
    // What failed before this screen opened. A SnackBar needs the Scaffold first.
    WidgetsBinding.instance.addPostFrameCallback((_) => _showFailures());
  }

  @override
  void dispose() {
    _finishStatus?.removeListener(_showFailures);
    super.dispose();
  }

  void _showFailures() {
    final failures = _finishStatus?.failures ?? const <FinishFailure>[];
    if (!mounted || failures.length == _shownFailures) return;
    final messenger = ScaffoldMessenger.of(context);
    // Messages left from the Question screen ("Sorry, say A…") would hold these back.
    if (_shownFailures == 0) messenger.clearSnackBars();
    for (final failure in failures.skip(_shownFailures)) {
      messenger.showSnackBar(SnackBar(content: Text(ResultsScreen.failureMessage(failure))));
    }
    _shownFailures = failures.length;
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ResultsViewModel>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Home',
          icon: const Icon(Icons.home_outlined),
          onPressed: () => context.go(Routes.home),
        ),
        title: const Text('Results'),
      ),
      body: SafeArea(
        child: switch (vm.status) {
          ResultsStatus.ready => _Results(vm: vm),
          ResultsStatus.loading => const Center(
              child: CircularProgressIndicator(semanticsLabel: 'Loading the match'),
            ),
          ResultsStatus.empty => _Message(
              icon: Icons.quiz_outlined,
              text: 'There is no result to show yet. '
                  'Finish a match to see your score and answers here.',
              action: 'Home',
              onAction: () => context.go(Routes.home),
            ),
          ResultsStatus.notFound => _Message(
              icon: Icons.search_off,
              text: 'Match not found. It is not saved on this device.',
              action: 'Home',
              onAction: () => context.go(Routes.home),
            ),
          ResultsStatus.failed => _Message(
              icon: Icons.error_outline,
              text: 'Could not load this match.',
              action: 'Try again',
              onAction: vm.load,
            ),
        },
      ),
      bottomNavigationBar: vm.hasResult ? _Actions(vm: vm) : null,
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.vm});

  final ResultsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final result = vm.selected!;
    final summary = [
      _SummaryCard(result: result, accuracy: vm.accuracy),
      if (vm.isPassAndPlay) ...[
        SizedBox(height: spacing.md),
        _RankingCard(vm: vm),
      ],
    ];
    final review = [
      _ReviewHeader(result: result, showName: vm.isPassAndPlay),
      SizedBox(height: spacing.sm),
      for (var i = 0; i < result.answers.length; i++) ...[
        if (i > 0) SizedBox(height: spacing.sm),
        _ReviewTile(number: i + 1, answer: result.answers[i]),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < ResultsScreen.wideBreakpoint) {
          return ListView(
            key: const ValueKey('results-single-column'),
            padding: EdgeInsets.all(spacing.md),
            children: [...summary, SizedBox(height: spacing.lg), ...review],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 2,
              child: ListView(
                key: const ValueKey('results-summary-pane'),
                padding: EdgeInsets.all(spacing.lg),
                children: summary,
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              flex: 3,
              child: ListView(
                key: const ValueKey('results-review-pane'),
                padding: EdgeInsets.all(spacing.lg),
                children: review,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Final score, correct out of total, accuracy and total time.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.result, required this.accuracy});

  final MatchResult result;
  final double accuracy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final spacing = context.spacing;
    final total = result.answers.length;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          children: [
            Text(
              result.playerName,
              style: text.titleMedium?.copyWith(color: scheme.onPrimaryContainer),
            ),
            SizedBox(height: spacing.xs),
            Text(
              '${result.score}',
              key: const ValueKey('final-score'),
              style: text.displayMedium?.copyWith(color: scheme.onPrimaryContainer),
            ),
            Text('points', style: text.labelLarge?.copyWith(color: scheme.onPrimaryContainer)),
            SizedBox(height: spacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(spacing.xs),
              child: LinearProgressIndicator(
                value: accuracy,
                minHeight: spacing.sm,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            SizedBox(height: spacing.md),
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    icon: Icons.check_circle_outline,
                    value: '${result.correctCount} / $total',
                    label: 'correct',
                  ),
                ),
                Expanded(
                  child: _Stat(
                    icon: Icons.percent,
                    value: '${(accuracy * 100).round()}%',
                    label: 'accuracy',
                  ),
                ),
                Expanded(
                  child: _Stat(
                    icon: Icons.timer_outlined,
                    value: formatDuration(result.totalTimeMs),
                    label: 'total time',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Icon(icon, color: scheme.onPrimaryContainer),
        SizedBox(height: context.spacing.xs),
        Text(value, style: text.titleMedium?.copyWith(color: scheme.onPrimaryContainer)),
        Text(label, style: text.bodySmall?.copyWith(color: scheme.onPrimaryContainer)),
      ],
    );
  }
}

/// Pass-and-play: every player, best first, with gold / silver / bronze from the theme.
/// Tapping a player shows their answers in the review.
class _RankingCard extends StatelessWidget {
  const _RankingCard({required this.vm});

  final ResultsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final medals = context.medals;
    final ranking = vm.ranking;
    return Card(
      key: const ValueKey('results-ranking'),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: context.spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.spacing.md),
              child: Text('Ranking', style: text.titleMedium),
            ),
            for (var i = 0; i < ranking.length; i++)
              ListTile(
                key: ValueKey('ranking-${ranking[i].playerName}'),
                selected: i == vm.selectedRank,
                selectedTileColor: scheme.secondaryContainer,
                leading: CircleAvatar(
                  backgroundColor: medals.forRank(i + 1) ?? scheme.surfaceContainerHighest,
                  foregroundColor:
                      medals.forRank(i + 1) == null ? scheme.onSurface : medals.onMedal,
                  child: Text('${i + 1}'),
                ),
                title: Text(ranking[i].playerName),
                subtitle: Text(
                  '${ranking[i].correctCount} / ${ranking[i].answers.length} correct\n'
                  '${formatDuration(ranking[i].totalTimeMs)}',
                ),
                trailing: Text('${ranking[i].score}', style: text.titleMedium),
                onTap: () => vm.select(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  const _ReviewHeader({required this.result, required this.showName});

  final MatchResult result;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Text(
      showName ? 'Review: ${result.playerName}' : 'Review',
      key: const ValueKey('review-title'),
      style: text.titleLarge,
    );
  }
}

/// One question in the review: the player's answer, the correct one, time and points.
class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.number, required this.answer});

  final int number;
  final AnswerRecord answer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors = context.answerColors;
    final spacing = context.spacing;
    final outcome = AnswerOutcome.of(answer);

    final (Color badge, Color onBadge, IconData icon) = switch (outcome) {
      AnswerOutcome.correct => (colors.correct, colors.onCorrect, Icons.check),
      AnswerOutcome.wrong => (colors.wrong, colors.onWrong, Icons.close),
      AnswerOutcome.skipped => (scheme.surfaceContainerHighest, scheme.onSurface, Icons.skip_next),
      AnswerOutcome.timedOut => (colors.wrong, colors.onWrong, Icons.timer_off_outlined),
    };
    final yourAnswer = switch (outcome) {
      AnswerOutcome.skipped => 'Skipped',
      AnswerOutcome.timedOut => 'Time ran out',
      _ => answer.chosenAnswer!,
    };

    return Card(
      key: ValueKey('review-$number'),
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: badge,
              foregroundColor: onBadge,
              child: Icon(icon),
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Question $number', style: text.labelMedium?.copyWith(color: scheme.primary)),
                  SizedBox(height: spacing.xs),
                  Text(answer.questionText, style: text.titleMedium),
                  SizedBox(height: spacing.sm),
                  Text('Your answer: $yourAnswer', style: text.bodyMedium),
                  if (outcome != AnswerOutcome.correct)
                    Text(
                      'Correct answer: ${answer.correctAnswer}',
                      style: text.bodyMedium?.copyWith(color: scheme.primary),
                    ),
                ],
              ),
            ),
            SizedBox(width: spacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('+${answer.points}', style: text.titleMedium),
                Text(formatDuration(answer.timeTakenMs), style: text.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Play again" and "Home" at the bottom of the screen.
class _Actions extends StatelessWidget {
  const _Actions({required this.vm});

  final ResultsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(spacing.md, spacing.sm, spacing.md, spacing.md),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => context.go(Routes.home),
                icon: const Icon(Icons.home_outlined),
                label: const Text('Home'),
              ),
            ),
            if (vm.canPlayAgain) ...[
              SizedBox(width: spacing.md),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () =>
                      context.pushReplacement(Routes.game, extra: vm.outcome!.config),
                  icon: const Icon(Icons.replay),
                  label: const Text('Play again'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown instead of a result: an icon, what happened, and one button.
class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: spacing.xl, color: Theme.of(context).colorScheme.primary),
            SizedBox(height: spacing.md),
            Text(text, textAlign: TextAlign.center),
            SizedBox(height: spacing.md),
            FilledButton.tonal(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    );
  }
}
