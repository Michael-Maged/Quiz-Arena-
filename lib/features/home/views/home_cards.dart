import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';
import '../streak.dart';
import '../view_models/home_view_model.dart';

/// The day streak card on Home.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.streak});

  final DayStreak streak;

  String get _hint {
    if (streak.atRisk) return 'Play a match today to keep it going';
    if (streak.playedToday) return 'You played today. See you tomorrow!';
    return 'Finish a match to start a streak';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      color: streak.atRisk ? scheme.errorContainer : scheme.secondaryContainer,
      child: Padding(
        padding: EdgeInsets.all(context.spacing.md),
        child: Row(
          children: [
            Icon(
              Icons.local_fire_department,
              size: 40,
              color: streak.atRisk ? scheme.onErrorContainer : scheme.onSecondaryContainer,
            ),
            SizedBox(width: context.spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${streak.days}-day streak',
                    style: text.titleLarge,
                    key: const Key('streak-days'),
                  ),
                  Text(_hint, style: text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The daily challenge card on Home: play button, "done" state, loading and error.
class DailyChallengeCard extends StatelessWidget {
  const DailyChallengeCard({
    super.key,
    required this.played,
    required this.loading,
    required this.error,
    required this.onPlay,
  });

  final bool played;
  final bool loading;
  final String? error;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final error = this.error;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: EdgeInsets.all(context.spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.today, color: scheme.onPrimaryContainer),
                SizedBox(width: context.spacing.sm),
                Expanded(child: Text('Daily challenge', style: text.titleLarge)),
              ],
            ),
            SizedBox(height: context.spacing.xs),
            Text('10 questions, the same for every player today', style: text.bodyMedium),
            if (error != null) ...[
              SizedBox(height: context.spacing.sm),
              Text(error, style: text.bodySmall?.copyWith(color: scheme.error)),
            ],
            SizedBox(height: context.spacing.md),
            if (played)
              Row(
                children: [
                  Icon(Icons.check_circle, color: scheme.primary),
                  SizedBox(width: context.spacing.sm),
                  Expanded(
                    child: Text('Done for today. Come back tomorrow!', style: text.labelLarge),
                  ),
                ],
              )
            else
              FilledButton.icon(
                onPressed: loading ? null : onPlay,
                icon: loading
                    ? SizedBox.square(
                        dimension: context.spacing.md,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow),
                label: const Text("Play today's challenge"),
              ),
          ],
        ),
      ),
    );
  }
}

/// One game mode button. Locked modes show a lock and stay tappable, so the
/// screen can explain why ("Create an account to ...").
class ModeCard extends StatelessWidget {
  const ModeCard({super.key, required this.mode, required this.locked, required this.onTap});

  final HomeMode mode;
  final bool locked;
  final VoidCallback onTap;

  static IconData iconOf(HomeMode mode) => switch (mode) {
        HomeMode.solo => Icons.person,
        HomeMode.passAndPlay => Icons.groups,
        HomeMode.challenge => Icons.sports_kabaddi,
        HomeMode.pack => Icons.inventory_2_outlined,
      };

  static String descriptionOf(HomeMode mode) => switch (mode) {
        HomeMode.solo => 'Pick a category and beat your best score',
        HomeMode.passAndPlay => '2–4 players take turns on one phone',
        HomeMode.challenge => 'Send a friend the same questions to beat',
        HomeMode.pack => 'Play or create your own question packs',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(
          horizontal: context.spacing.md,
          vertical: context.spacing.xs,
        ),
        leading: CircleAvatar(
          backgroundColor: locked ? scheme.surfaceContainerHighest : scheme.tertiaryContainer,
          foregroundColor: locked ? scheme.outline : scheme.onTertiaryContainer,
          child: Icon(iconOf(mode)),
        ),
        title: Text(mode.label),
        subtitle: Text(descriptionOf(mode)),
        trailing: Icon(locked ? Icons.lock_outline : Icons.chevron_right),
      ),
    );
  }
}

/// Shown to guests: what an account adds, with a button to create one.
class GuestBanner extends StatelessWidget {
  const GuestBanner({super.key, required this.onCreateAccount});

  final VoidCallback onCreateAccount;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(context.spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You are playing as a guest', style: text.titleMedium),
            SizedBox(height: context.spacing.xs),
            Text(
              'Create an account to challenge friends and join the leaderboards.',
              style: text.bodyMedium,
            ),
            SizedBox(height: context.spacing.sm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: onCreateAccount, child: const Text('Create account')),
            ),
          ],
        ),
      ),
    );
  }
}
