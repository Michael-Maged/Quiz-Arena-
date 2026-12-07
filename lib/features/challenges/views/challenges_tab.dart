import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';

enum _ChallengeList { received, sent }

class ChallengesTab extends StatefulWidget {
  const ChallengesTab({super.key});

  @override
  State<ChallengesTab> createState() => _ChallengesTabState();
}

class _ChallengesTabState extends State<ChallengesTab> {
  _ChallengeList _selectedList = _ChallengeList.received;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.all(spacing.md),
          child: SegmentedButton<_ChallengeList>(
            segments: const [
              ButtonSegment(
                value: _ChallengeList.received,
                label: Text('Received'),
                icon: Icon(Icons.inbox_outlined),
              ),
              ButtonSegment(
                value: _ChallengeList.sent,
                label: Text('Sent'),
                icon: Icon(Icons.outbox_outlined),
              ),
            ],
            selected: {_selectedList},
            onSelectionChanged: (selection) {
              setState(() => _selectedList = selection.first);
            },
          ),
        ),
        Expanded(
          child: _selectedList == _ChallengeList.received
              ? _ReceivedChallenges(spacing: spacing)
              : _SentChallenges(spacing: spacing),
        ),
      ],
    );
  }
}

class _ReceivedChallenges extends StatelessWidget {
  const _ReceivedChallenges({required this.spacing});

  final Spacing spacing;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(spacing.md, 0, spacing.md, spacing.md),
    children: const [
      _ReceivedChallengeCard(
        nickname: 'Maya',
        category: 'Science',
        questionCount: 10,
        scoreToBeat: 8,
      ),
      _ReceivedChallengeCard(
        nickname: 'Omar',
        category: 'History',
        questionCount: 10,
        scoreToBeat: 6,
      ),
    ],
  );
}

class _ReceivedChallengeCard extends StatelessWidget {
  const _ReceivedChallengeCard({
    required this.nickname,
    required this.category,
    required this.questionCount,
    required this.scoreToBeat,
  });

  final String nickname;
  final String category;
  final int questionCount;
  final int scoreToBeat;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.secondaryContainer,
                  foregroundColor: scheme.onSecondaryContainer,
                  child: Text(nickname.characters.first),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Text(
                    '$nickname challenged you',
                    style: text.titleMedium,
                  ),
                ),
                const Icon(Icons.sports_kabaddi_outlined),
              ],
            ),
            SizedBox(height: spacing.sm),
            Text(
              '$category  ·  $questionCount questions',
              style: text.bodyMedium,
            ),
            SizedBox(height: spacing.xs),
            Text('Score to beat: $scoreToBeat', style: text.bodyMedium),
            SizedBox(height: spacing.md),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Challenge gameplay is not connected yet.'),
                  ),
                ),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Play'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SentChallenges extends StatelessWidget {
  const _SentChallenges({required this.spacing});

  final Spacing spacing;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(spacing.md, 0, spacing.md, spacing.md),
    children: const [
      _SentChallengeCard(
        nickname: 'Lina',
        category: 'Geography',
        status: 'Waiting for Lina to play',
      ),
      _SentChallengeCard(
        nickname: 'Adam',
        category: 'General Knowledge',
        youScore: 7,
        friendScore: 5,
      ),
    ],
  );
}

class _SentChallengeCard extends StatelessWidget {
  const _SentChallengeCard({
    required this.nickname,
    required this.category,
    this.status,
    this.youScore,
    this.friendScore,
  });

  final String nickname;
  final String category;
  final String? status;
  final int? youScore;
  final int? friendScore;

  String get _resultLabel {
    final yourScore = youScore;
    final theirScore = friendScore;
    if (yourScore == null || theirScore == null) return status ?? 'In progress';
    if (yourScore > theirScore) return 'You won';
    if (yourScore == theirScore) return 'Draw';
    return '$nickname won';
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final completed = youScore != null && friendScore != null;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.md),
        child: Row(
          children: [
            Icon(
              completed ? Icons.emoji_events_outlined : Icons.hourglass_top,
              color: Theme.of(context).colorScheme.primary,
            ),
            SizedBox(width: spacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Challenge with $nickname', style: text.titleMedium),
                  SizedBox(height: spacing.xs),
                  Text(category, style: text.bodyMedium),
                  SizedBox(height: spacing.xs),
                  Text(
                    completed
                        ? 'You: $youScore  ·  $nickname: $friendScore  ·  $_resultLabel'
                        : _resultLabel,
                    style: completed ? text.bodyMedium : text.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
