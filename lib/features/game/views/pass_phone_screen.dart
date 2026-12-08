import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';

/// Between two players in pass-and-play: "Pass the phone to Sara", then "Ready".
///
/// Shown by the Question screen instead of the question, so the next player can't
/// see it early. Owner: Part 3.
class PassPhoneView extends StatelessWidget {
  const PassPhoneView({
    super.key,
    required this.playerName,
    required this.playerNumber,
    required this.playerCount,
    required this.onReady,
  });

  final String playerName;

  /// 1-based, for "Player 2 of 3".
  final int playerNumber;
  final int playerCount;
  final VoidCallback onReady;

  /// The widest the content gets on a tablet.
  static const maxContentWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final spacing = context.spacing;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(spacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: spacing.xl + spacing.md,
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                child: Icon(Icons.phone_android, size: spacing.xl + spacing.sm),
              ),
              SizedBox(height: spacing.lg),
              Text(
                'Player $playerNumber of $playerCount',
                style: text.labelLarge?.copyWith(color: scheme.primary),
              ),
              SizedBox(height: spacing.sm),
              Text(
                'Pass the phone to $playerName',
                key: const ValueKey('pass-phone-title'),
                style: text.headlineMedium,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: spacing.sm),
              Text(
                'Same questions, your own score, streak and lifelines. '
                'The timer starts when you tap Ready.',
                style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: spacing.lg),
              FilledButton.icon(
                key: const ValueKey('pass-phone-ready'),
                onPressed: onReady,
                icon: const Icon(Icons.play_arrow),
                label: Text("I'm $playerName, ready"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
