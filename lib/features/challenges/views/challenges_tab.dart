import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/models/challenge.dart';
import '../../../core/theme/spacing.dart';
import '../logic/challenge_result.dart';
import '../view_models/challenges_view_model.dart';

enum _ChallengeList { received, sent }

class ChallengesTab extends StatefulWidget {
  const ChallengesTab({super.key});

  @override
  State<ChallengesTab> createState() => _ChallengesTabState();
}

class _ChallengesTabState extends State<ChallengesTab> {
  _ChallengeList _selectedList = _ChallengeList.received;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ChallengesViewModel>().loadChallenges();
    });
  }

  void _openChallenge(Challenge challenge) {
    context.push('${Routes.challenge}/${challenge.id}');
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final vm = context.watch<ChallengesViewModel>();
    final challenges = _selectedList == _ChallengeList.received
        ? vm.receivedChallenges
        : vm.sentChallenges;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(spacing.md, spacing.md, spacing.md, 0),
          child: FilledButton.icon(
            key: const ValueKey('new-challenge'),
            onPressed: () => context.push(Routes.challengeNew),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Challenge a friend'),
          ),
        ),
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
          child: RefreshIndicator(
            onRefresh: vm.loadChallenges,
            child: ListView(
              key: const ValueKey('challenges-list'),
              padding: EdgeInsets.fromLTRB(
                spacing.md,
                0,
                spacing.md,
                spacing.md,
              ),
              children: [
                if (vm.challengeError != null)
                  _ChallengeMessage(message: vm.challengeError!, isError: true)
                else if (vm.loadingChallenges && challenges.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (challenges.isEmpty)
                  _ChallengeMessage(
                    message: _selectedList == _ChallengeList.received
                        ? 'No received challenges yet.'
                        : 'You have not sent any challenges yet.',
                  )
                else
                  for (final challenge in challenges)
                    _ChallengeCard(
                      challenge: challenge,
                      isReceived: _selectedList == _ChallengeList.received,
                      onOpen: () => _openChallenge(challenge),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.isReceived,
    required this.onOpen,
  });

  final Challenge challenge;
  final bool isReceived;
  final VoidCallback onOpen;

  String get _status {
    if (challenge.status == ChallengeStatus.completed) {
      return 'Challenge completed';
    }
    if (isReceived) {
      return challenge.fromScore == null
          ? 'Waiting for the sender’s score'
          : 'Score to beat: ${challenge.fromScore}';
    }
    return switch (challenge.status) {
      ChallengeStatus.waitingForSender => 'Waiting for your first attempt',
      ChallengeStatus.pending => 'Waiting for ${challenge.toNickname} to play',
      ChallengeStatus.completed => 'Challenge completed',
    };
  }

  bool get _canPlay =>
      isReceived &&
      challenge.status == ChallengeStatus.pending &&
      challenge.toScore == null;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final otherNickname = isReceived
        ? challenge.fromNickname
        : challenge.toNickname;
    final playerScore = isReceived ? challenge.toScore : challenge.fromScore;
    final otherScore = isReceived ? challenge.fromScore : challenge.toScore;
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
                  child: Text(otherNickname.characters.first),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Text(
                    isReceived
                        ? '$otherNickname challenged you'
                        : 'Challenge with $otherNickname',
                    style: text.titleMedium,
                  ),
                ),
                Icon(
                  isReceived
                      ? Icons.sports_kabaddi_outlined
                      : Icons.hourglass_top,
                  color: scheme.primary,
                ),
              ],
            ),
            SizedBox(height: spacing.sm),
            Text('${challenge.questions.length} questions'),
            SizedBox(height: spacing.xs),
            Text(_status, style: text.bodyMedium),
            if (challenge.status == ChallengeStatus.completed) ...[
              SizedBox(height: spacing.xs),
              Text(
                'You: ${playerScore ?? '-'}  |  '
                '$otherNickname: ${otherScore ?? '-'}',
              ),
              Text(
                challengeWinnerLabel(
                  challenge,
                  isReceived ? challenge.toUid : challenge.fromUid,
                ),
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
            SizedBox(height: spacing.sm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: Icon(_canPlay ? Icons.play_arrow : Icons.open_in_new),
                label: Text(_canPlay ? 'Play' : 'View'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChallengeMessage extends StatelessWidget {
  const _ChallengeMessage({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36),
    child: Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: isError
            ? TextStyle(color: Theme.of(context).colorScheme.error)
            : null,
      ),
    ),
  );
}
