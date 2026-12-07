import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/spacing.dart';

class QuestionPacksScreen extends StatelessWidget {
  const QuestionPacksScreen({super.key});

  static const _myPacks = [
    _QuestionPack(
      id: 'space-explorer',
      title: 'Space Explorer',
      questionCount: 12,
    ),
    _QuestionPack(
      id: 'world-capitals',
      title: 'World Capitals',
      questionCount: 8,
    ),
  ];

  static const _importedPacks = [
    _QuestionPack(
      id: 'ancient-civilizations',
      title: 'Ancient Civilizations',
      questionCount: 15,
    ),
    _QuestionPack(id: 'science-mix', title: 'Science Mix', questionCount: 10),
  ];

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$feature will be available in a later step.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Scaffold(
      appBar: AppBar(title: const Text('Question Packs')),
      body: ListView(
        padding: EdgeInsets.all(spacing.md),
        children: [
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [
              FilledButton.icon(
                onPressed: () => _showComingSoon(context, 'Creating packs'),
                icon: const Icon(Icons.add),
                label: const Text('New pack'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    _showComingSoon(context, 'Importing packs by code'),
                icon: const Icon(Icons.download_outlined),
                label: const Text('Import by code'),
              ),
            ],
          ),
          SizedBox(height: spacing.lg),
          _PackSection(
            title: 'My packs',
            packs: _myPacks,
            onPlay: (pack) => _showComingSoon(context, 'Playing ${pack.title}'),
            onEdit: (pack) => context.push('${Routes.packEdit}/${pack.id}'),
            onShare: (pack) =>
                _showComingSoon(context, 'Sharing ${pack.title}'),
          ),
          SizedBox(height: spacing.lg),
          _PackSection(
            title: 'Imported packs',
            packs: _importedPacks,
            onPlay: (pack) => _showComingSoon(context, 'Playing ${pack.title}'),
            onEdit: (pack) => context.push('${Routes.packEdit}/${pack.id}'),
            onShare: (pack) =>
                _showComingSoon(context, 'Sharing ${pack.title}'),
          ),
        ],
      ),
    );
  }
}

class _QuestionPack {
  const _QuestionPack({
    required this.id,
    required this.title,
    required this.questionCount,
  });

  final String id;
  final String title;
  final int questionCount;
}

class _PackSection extends StatelessWidget {
  const _PackSection({
    required this.title,
    required this.packs,
    required this.onPlay,
    required this.onEdit,
    required this.onShare,
  });

  final String title;
  final List<_QuestionPack> packs;
  final ValueChanged<_QuestionPack> onPlay;
  final ValueChanged<_QuestionPack> onEdit;
  final ValueChanged<_QuestionPack> onShare;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: spacing.sm),
          child: Text(title, style: text.titleLarge),
        ),
        for (final pack in packs) ...[
          _PackCard(
            pack: pack,
            onPlay: () => onPlay(pack),
            onEdit: () => onEdit(pack),
            onShare: () => onShare(pack),
          ),
          if (pack != packs.last) SizedBox(height: spacing.sm),
        ],
      ],
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.pack,
    required this.onPlay,
    required this.onEdit,
    required this.onShare,
  });

  final _QuestionPack pack;
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onShare;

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
                  backgroundColor: scheme.tertiaryContainer,
                  foregroundColor: scheme.onTertiaryContainer,
                  child: const Icon(Icons.inventory_2_outlined),
                ),
                SizedBox(width: spacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(pack.title, style: text.titleMedium),
                      SizedBox(height: spacing.xs),
                      Text(
                        '${pack.questionCount} questions',
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              children: [
                TextButton.icon(
                  key: ValueKey('pack-play-${pack.id}'),
                  onPressed: onPlay,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Play'),
                ),
                TextButton.icon(
                  key: ValueKey('pack-edit-${pack.id}'),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  key: ValueKey('pack-share-${pack.id}'),
                  onPressed: onShare,
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
