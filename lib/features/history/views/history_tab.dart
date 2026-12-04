import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/contracts.dart';
import '../../../core/theme/spacing.dart';
import '../view_models/history_view_model.dart';
import 'history_charts.dart';

/// The History & Stats tab of the Arena screen: two charts and the match list.
/// Tapping a match opens its Results & Review screen.
class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HistoryViewModel>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HistoryViewModel>();
    final spacing = context.spacing;

    if (vm.error != null && vm.matches.isEmpty) {
      return _Message(
        icon: Icons.error_outline,
        text: 'Couldn\'t load your history.',
        action: FilledButton.tonal(onPressed: vm.load, child: const Text('Try again')),
      );
    }
    if (!vm.hasLoaded) {
      return vm.isLoading ? const Center(child: CircularProgressIndicator()) : const SizedBox();
    }
    if (!vm.hasPlayer) {
      return const _Message(icon: Icons.person_outline, text: 'Sign in to see your history.');
    }
    if (vm.matches.isEmpty) {
      return const _Message(
        icon: Icons.history,
        text: 'No matches yet. Finish a game and it will show up here.',
      );
    }

    return RefreshIndicator(
      onRefresh: vm.load,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bar = ChartCard(
            title: 'Accuracy by category',
            child: CategoryAccuracyChart(categories: vm.categories),
          );
          final line = ChartCard(
            title: 'Accuracy, last ${vm.trend.length} matches',
            child: AccuracyTrendChart(matches: vm.trend),
          );
          // Tablet / landscape: charts side by side.
          final charts = constraints.maxWidth >= 700
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: bar),
                    SizedBox(width: spacing.sm),
                    Expanded(child: line),
                  ],
                )
              : Column(children: [bar, line]);

          return ListView.builder(
            padding: EdgeInsets.all(spacing.sm),
            itemCount: vm.matches.length + 2,
            itemBuilder: (context, i) {
              if (i == 0) return charts;
              if (i == 1) {
                return Padding(
                  padding: EdgeInsets.fromLTRB(spacing.sm, spacing.md, spacing.sm, spacing.xs),
                  child: Text('Matches', style: Theme.of(context).textTheme.titleMedium),
                );
              }
              final match = vm.matches[i - 2];
              return _MatchTile(match: match, category: vm.categoryName(match.categoryId));
            },
          );
        },
      ),
    );
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.match, required this.category});

  final MatchSummary match;
  final String category;

  static String modeLabel(GameMode mode) => switch (mode) {
        GameMode.solo => 'Solo',
        GameMode.passAndPlay => 'Pass & play',
        GameMode.challenge => 'Challenge',
        GameMode.pack => 'Question pack',
        GameMode.daily => 'Daily',
      };

  static IconData modeIcon(GameMode mode) => switch (mode) {
        GameMode.solo => Icons.person,
        GameMode.passAndPlay => Icons.groups,
        GameMode.challenge => Icons.sports_kabaddi,
        GameMode.pack => Icons.collections_bookmark,
        GameMode.daily => Icons.today,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = DateFormat.yMMMd().add_jm().format(match.finishedAt.toLocal());
    return ListTile(
      key: ValueKey('history-${match.matchId}'),
      leading: CircleAvatar(
        backgroundColor: scheme.secondaryContainer,
        foregroundColor: scheme.onSecondaryContainer,
        child: Icon(modeIcon(match.mode)),
      ),
      title: Text('${modeLabel(match.mode)} · $category', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('$date · ${match.correctCount}/${match.questionCount} correct'),
      trailing: Text(
        '${match.score}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      onTap: () => context.push(Routes.results, extra: match.matchId),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            SizedBox(height: spacing.md),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[SizedBox(height: spacing.md), action!],
          ],
        ),
      ),
    );
  }
}
