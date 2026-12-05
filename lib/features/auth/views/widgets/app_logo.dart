import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/spacing.dart';

/// The Quiz Arena logo: a quiz icon in a coloured circle with the app name under it.
/// Used by the splash screen and the auth screens. Colours come from the theme.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.iconSize = 72, this.showName = true});

  final double iconSize;

  /// Hide the name where the screen already shows it.
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Quiz Arena logo',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
            child: Padding(
              padding: EdgeInsets.all(context.spacing.lg),
              child: Icon(Icons.quiz_rounded, size: iconSize, color: scheme.onPrimary),
            ),
          ),
          if (showName) ...[
            SizedBox(height: context.spacing.md),
            Text(
              'Quiz Arena',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: scheme.primary,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
