import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/models/game_config.dart';
import '../../../core/contracts/models/question_pack.dart';
import '../../../core/contracts/models/enums.dart';
import '../../../core/theme/spacing.dart';
import '../logic/question_validator.dart';
import '../view_models/question_packs_view_model.dart';

class QuestionPacksScreen extends StatelessWidget {
  const QuestionPacksScreen({super.key});

  Future<void> _openEditor(BuildContext context, String path) async {
    await context.push(path);
    if (context.mounted) {
      await context.read<QuestionPacksViewModel>().load();
    }
  }

  void _playPack(BuildContext context, QuestionPack pack) {
    final validation = QuestionValidator.validatePackQuestionCount(
      pack.questions.length,
    );
    if (validation != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(validation)));
      return;
    }
    context.push(
      Routes.game,
      extra: GameConfig(
        mode: GameMode.pack,
        questionCount: pack.questions.length,
        presetQuestions: pack.questions,
        packId: pack.id,
      ),
    );
  }

  Future<void> _deletePack(BuildContext context, QuestionPack pack) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete pack?'),
        content: Text('Delete "${pack.title}" and all its questions?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: ValueKey('confirm-delete-pack-${pack.id}'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<QuestionPacksViewModel>().deletePack(pack.id);
  }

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
    final vm = context.watch<QuestionPacksViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('Question Packs')),
      body: vm.loading && vm.packs.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: vm.load,
              child: ListView(
                key: const ValueKey('question-packs-list'),
                padding: EdgeInsets.all(spacing.md),
                children: [
                  if (vm.error != null) ...[
                    _ErrorMessage(message: vm.error!),
                    SizedBox(height: spacing.sm),
                  ],
                  Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.sm,
                    children: [
                      FilledButton.icon(
                        onPressed: () =>
                            _openEditor(context, '${Routes.packEdit}/new'),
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
                    emptyMessage: 'You haven’t created any packs yet.',
                    packs: vm.myPacks,
                    onPlay: (pack) => _playPack(context, pack),
                    onEdit: (pack) =>
                        _openEditor(context, '${Routes.packEdit}/${pack.id}'),
                    onDelete: (pack) => _deletePack(context, pack),
                    onShare: (pack) =>
                        _showComingSoon(context, 'Sharing ${pack.title}'),
                  ),
                  SizedBox(height: spacing.lg),
                  _PackSection(
                    title: 'Imported packs',
                    emptyMessage: 'Packs you import will appear here.',
                    packs: vm.importedPacks,
                    onPlay: (pack) => _playPack(context, pack),
                    onEdit: (pack) =>
                        _openEditor(context, '${Routes.packEdit}/${pack.id}'),
                    onDelete: (pack) => _deletePack(context, pack),
                    onShare: (pack) =>
                        _showComingSoon(context, 'Sharing ${pack.title}'),
                  ),
                ],
              ),
            ),
    );
  }
}

class _PackSection extends StatelessWidget {
  const _PackSection({
    required this.title,
    required this.emptyMessage,
    required this.packs,
    required this.onPlay,
    required this.onEdit,
    required this.onDelete,
    required this.onShare,
  });

  final String title;
  final String emptyMessage;
  final List<QuestionPack> packs;
  final ValueChanged<QuestionPack> onPlay;
  final ValueChanged<QuestionPack> onEdit;
  final ValueChanged<QuestionPack> onDelete;
  final ValueChanged<QuestionPack> onShare;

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
        if (packs.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: spacing.sm),
            child: Text(emptyMessage, style: text.bodyMedium),
          )
        else
          for (final pack in packs) ...[
            _PackCard(
              pack: pack,
              onPlay: () => onPlay(pack),
              onEdit: () => onEdit(pack),
              onDelete: () => onDelete(pack),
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
    required this.onDelete,
    required this.onShare,
  });

  final QuestionPack pack;
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final playError = QuestionValidator.validatePackQuestionCount(
      pack.questions.length,
    );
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
                        '${pack.questions.length} questions',
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (playError != null) ...[
              SizedBox(height: spacing.xs),
              Text(
                playError,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
            SizedBox(height: spacing.sm),
            Wrap(
              spacing: spacing.xs,
              runSpacing: spacing.xs,
              children: [
                TextButton.icon(
                  key: ValueKey('pack-play-${pack.id}'),
                  onPressed: playError == null ? onPlay : null,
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
                TextButton.icon(
                  key: ValueKey('pack-delete-${pack.id}'),
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Text(
    'Could not load question packs: $message',
    style: Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.error),
  );
}
