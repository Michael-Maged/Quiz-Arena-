import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/medal_colors.dart';
import '../../../core/theme/spacing.dart';
import '../repositories/leaderboard_repository.dart';
import '../view_models/leaderboard_view_model.dart';

/// The Leaderboard tab of the Arena screen: Global / This week, top 50, own row
/// highlighted (or pinned at the bottom when outside the top 50).
class LeaderboardTab extends StatefulWidget {
  const LeaderboardTab({super.key});

  @override
  State<LeaderboardTab> createState() => _LeaderboardTabState();
}

class _LeaderboardTabState extends State<LeaderboardTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LeaderboardViewModel>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LeaderboardViewModel>();
    final spacing = context.spacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.md, spacing.md, spacing.sm),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [
              SegmentedButton<LeaderboardScope>(
                segments: const [
                  ButtonSegment(
                    value: LeaderboardScope.global,
                    label: Text('Global'),
                    icon: Icon(Icons.public),
                  ),
                  ButtonSegment(
                    value: LeaderboardScope.weekly,
                    label: Text('This week'),
                    icon: Icon(Icons.calendar_today),
                  ),
                ],
                selected: {vm.scope},
                onSelectionChanged: (s) => vm.setScope(s.first),
              ),
              if (vm.pendingCount > 0) _PendingChip(count: vm.pendingCount),
            ],
          ),
        ),
        if (vm.isLoading) const LinearProgressIndicator(),
        Expanded(child: _Body(vm: vm)),
        if (vm.pinnedMe case final me?) ...[
          const Divider(height: 1),
          _EntryTile(row: me, pinned: true),
        ],
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.vm});

  final LeaderboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    if (vm.error != null && vm.rows.isEmpty) {
      return _Message(
        icon: Icons.cloud_off,
        text: 'Couldn\'t load the leaderboard. Check your connection.',
        action: FilledButton.tonal(onPressed: vm.load, child: const Text('Try again')),
      );
    }
    if (vm.rows.isEmpty) {
      if (!vm.hasLoaded) return const SizedBox.shrink();
      return _Message(
        icon: Icons.emoji_events_outlined,
        text: vm.scope == LeaderboardScope.weekly
            ? 'No scores this week yet. Play a solo game to be first!'
            : 'No scores yet. Play a solo game to be first!',
      );
    }
    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView.builder(
        itemCount: vm.rows.length,
        itemBuilder: (context, i) => _EntryTile(row: vm.rows[i]),
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.row, this.pinned = false});

  final LeaderboardRow row;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final medals = context.medals;
    final medal = medals.forRank(row.rank);
    final onAvatar = medal != null ? medals.onMedal : scheme.onSurfaceVariant;

    return Semantics(
      label: '${row.isMe ? 'You, ' : ''}rank ${row.rank}, ${row.entry.nickname}, '
          '${row.entry.score} points',
      excludeSemantics: true,
      child: ListTile(
        key: ValueKey('leaderboard-row-${row.entry.uid}${pinned ? '-pinned' : ''}'),
        tileColor: row.isMe ? scheme.primaryContainer : null,
        textColor: row.isMe ? scheme.onPrimaryContainer : null,
        leading: CircleAvatar(
          backgroundColor: medal ?? scheme.surfaceContainerHighest,
          foregroundColor: onAvatar,
          // The colour must be set here: labelLarge has its own colour, which would
          // win over foregroundColor (light text on a gold medal in the dark theme).
          child: Text('${row.rank}', style: text.labelLarge?.copyWith(color: onAvatar)),
        ),
        title: Text(
          row.isMe ? '${row.entry.nickname} (you)' : row.entry.nickname,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          // Your own row: the theme's bolder title style.
          style: row.isMe
              ? text.titleMedium?.copyWith(color: scheme.onPrimaryContainer)
              : null,
        ),
        trailing: Text(
          '${row.entry.score}',
          style: text.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: row.isMe ? scheme.onPrimaryContainer : null,
          ),
        ),
      ),
    );
  }
}

class _PendingChip extends StatelessWidget {
  const _PendingChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Chip(
        avatar: const Icon(Icons.cloud_upload_outlined, size: 18),
        label: Text(count == 1 ? '1 score waiting to upload' : '$count scores waiting to upload'),
      );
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
