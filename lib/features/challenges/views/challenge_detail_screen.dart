import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/contracts/auth_repository.dart';
import '../../../core/contracts/models/challenge.dart';
import '../../../core/theme/spacing.dart';
import '../view_models/challenges_view_model.dart';

class ChallengeDetailScreen extends StatefulWidget {
  const ChallengeDetailScreen({
    super.key,
    required this.challengeId,
    this.initialChallenge,
  });

  final String challengeId;
  final Challenge? initialChallenge;

  @override
  State<ChallengeDetailScreen> createState() => _ChallengeDetailScreenState();
}

class _ChallengeDetailScreenState extends State<ChallengeDetailScreen> {
  late Future<Challenge?> _challenge;

  @override
  void initState() {
    super.initState();
    _challenge = _loadChallenge();
  }

  @override
  void didUpdateWidget(ChallengeDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.challengeId != oldWidget.challengeId) {
      _challenge = _loadChallenge();
    }
  }

  Future<Challenge?> _loadChallenge() => widget.initialChallenge != null
      ? Future.value(widget.initialChallenge)
      : context.read<ChallengesViewModel>().getChallenge(widget.challengeId);

  void _showGameplayPending() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Challenge gameplay will be connected in the results stage.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Challenge details')),
      body: FutureBuilder<Challenge?>(
        future: _challenge,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(spacing.md),
                child: Text(
                  'Could not load challenge: ${snapshot.error}',
                  style: text.bodyMedium?.copyWith(color: scheme.error),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final challenge = snapshot.data;
          if (challenge == null) {
            return const Center(child: Text('Challenge not found.'));
          }

          final player = context.read<AuthRepository>().currentPlayer;
          final isSender = player?.uid == challenge.fromUid;
          final isRecipient = player?.uid == challenge.toUid;
          final canPlay =
              (isSender &&
                  challenge.status == ChallengeStatus.waitingForSender &&
                  challenge.fromScore == null) ||
              (isRecipient &&
                  challenge.status == ChallengeStatus.pending &&
                  challenge.toScore == null);
          final otherNickname = isSender
              ? challenge.toNickname
              : challenge.fromNickname;
          final status = switch (challenge.status) {
            ChallengeStatus.waitingForSender =>
              'Waiting for the sender to play',
            ChallengeStatus.pending =>
              isRecipient
                  ? 'Waiting for you to play'
                  : 'Waiting for $otherNickname to play',
            ChallengeStatus.completed => 'Completed',
          };

          return ListView(
            padding: EdgeInsets.all(spacing.md),
            children: [
              Card(
                child: Padding(
                  padding: EdgeInsets.all(spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSender
                            ? 'Challenge with ${challenge.toNickname}'
                            : '${challenge.fromNickname} challenged you',
                        style: text.titleLarge,
                      ),
                      SizedBox(height: spacing.sm),
                      Chip(label: Text(status)),
                      SizedBox(height: spacing.sm),
                      Text('${challenge.questions.length} questions'),
                      if (challenge.status == ChallengeStatus.pending &&
                          isRecipient &&
                          challenge.fromScore != null) ...[
                        SizedBox(height: spacing.sm),
                        Text('Score to beat: ${challenge.fromScore}'),
                      ],
                    ],
                  ),
                ),
              ),
              if (canPlay) ...[
                SizedBox(height: spacing.md),
                FilledButton.icon(
                  key: const ValueKey('play-challenge'),
                  onPressed: _showGameplayPending,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Play challenge'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
