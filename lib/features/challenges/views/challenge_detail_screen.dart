import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/models/challenge.dart';
import '../../../core/theme/spacing.dart';

@immutable
class ChallengePreview {
  const ChallengePreview({
    required this.friendNickname,
    required this.category,
    required this.difficulty,
    required this.questionCount,
    required this.status,
    this.isReceived = false,
    this.scoreToBeat,
    this.yourScore,
    this.friendScore,
  });

  final String friendNickname;
  final String category;
  final String difficulty;
  final int questionCount;
  final ChallengeStatus status;
  final bool isReceived;
  final int? scoreToBeat;
  final int? yourScore;
  final int? friendScore;

  String get statusLabel => switch (status) {
    ChallengeStatus.waitingForSender => 'Ready for your first attempt',
    ChallengeStatus.pending =>
      isReceived ? 'Waiting for you to play' : 'Waiting for your friend',
    ChallengeStatus.completed => 'Completed',
  };

  String get resultLabel {
    final your = yourScore;
    final friend = friendScore;
    if (your == null || friend == null) return 'Result unavailable';
    if (your > friend) return 'You won';
    if (your == friend) return 'Draw';
    return '$friendNickname won';
  }

  bool get canPlay =>
      status == ChallengeStatus.waitingForSender ||
      (status == ChallengeStatus.pending && isReceived);
}

class ChallengeDetailScreen extends StatelessWidget {
  const ChallengeDetailScreen({
    super.key,
    required this.challengeId,
    this.preview,
  });

  final String challengeId;
  final ChallengePreview? preview;

  static ChallengePreview _sampleFor(String id) {
    if (id == 'completed-demo') {
      return const ChallengePreview(
        friendNickname: 'Adam',
        category: 'General Knowledge',
        difficulty: 'Medium',
        questionCount: 10,
        status: ChallengeStatus.completed,
        yourScore: 7,
        friendScore: 5,
      );
    }

    return const ChallengePreview(
      friendNickname: 'Maya',
      category: 'Science',
      difficulty: 'Medium',
      questionCount: 10,
      status: ChallengeStatus.pending,
      isReceived: true,
      scoreToBeat: 8,
    );
  }

  @override
  Widget build(BuildContext context) {
    final details = preview ?? _sampleFor(challengeId);
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Challenge details')),
      body: ListView(
        padding: EdgeInsets.all(spacing.md),
        children: [
          Card(
            child: Padding(
              padding: EdgeInsets.all(spacing.md),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: scheme.tertiaryContainer,
                        foregroundColor: scheme.onTertiaryContainer,
                        child: Text(details.friendNickname.characters.first),
                      ),
                      SizedBox(width: spacing.sm),
                      Expanded(
                        child: Text(
                          details.isReceived
                              ? '${details.friendNickname} challenged you'
                              : 'Challenge with ${details.friendNickname}',
                          style: text.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: spacing.sm),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Chip(label: Text(details.statusLabel)),
                  ),
                  SizedBox(height: spacing.md),
                  const Divider(),
                  SizedBox(height: spacing.sm),
                  _DetailRow(
                    icon: Icons.category_outlined,
                    label: 'Category',
                    value: details.category,
                  ),
                  SizedBox(height: spacing.sm),
                  _DetailRow(
                    icon: Icons.tune,
                    label: 'Difficulty',
                    value: details.difficulty,
                  ),
                  SizedBox(height: spacing.sm),
                  _DetailRow(
                    icon: Icons.quiz_outlined,
                    label: 'Questions',
                    value: '${details.questionCount}',
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: spacing.md),
          if (details.status == ChallengeStatus.completed)
            Card(
              child: Padding(
                padding: EdgeInsets.all(spacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Final score', style: text.titleMedium),
                    SizedBox(height: spacing.sm),
                    Text('You: ${details.yourScore ?? 0}'),
                    Text(
                      '${details.friendNickname}: ${details.friendScore ?? 0}',
                    ),
                    SizedBox(height: spacing.sm),
                    Text(details.resultLabel, style: text.titleLarge),
                  ],
                ),
              ),
            )
          else if (details.scoreToBeat case final score?)
            Card(
              child: Padding(
                padding: EdgeInsets.all(spacing.md),
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, color: scheme.primary),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: Text(
                        'Score to beat: $score',
                        style: text.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: EdgeInsets.all(spacing.md),
                child: Text(
                  'Your challenge is waiting for ${details.friendNickname}.',
                  style: text.bodyMedium,
                ),
              ),
            ),
          if (details.canPlay) ...[
            SizedBox(height: spacing.md),
            FilledButton.icon(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Challenge gameplay is not connected yet.'),
                ),
              ),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Play challenge'),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: scheme.primary),
        SizedBox(width: spacing.sm),
        Text('$label:', style: text.bodyMedium),
        SizedBox(width: spacing.xs),
        Expanded(child: Text(value, style: text.bodyMedium)),
      ],
    );
  }
}
