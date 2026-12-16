import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/auth_repository.dart';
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

  Future<void> _importByCode(BuildContext context) async {
    var loading = false;
    var code = '';
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: const Text('Import a pack'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const ValueKey('pack-import-code-field'),
                enabled: !loading,
                onChanged: (value) => code = value,
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: '6-character share code',
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: loading ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('import-pack-by-code'),
              onPressed: loading
                  ? null
                  : () async {
                      setState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final pack = await context
                            .read<QuestionPacksViewModel>()
                            .importPack(code);
                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(content: Text('Imported ${pack.title}.')),
                          );
                      } catch (exception) {
                        if (!dialogContext.mounted) return;
                        setState(() {
                          loading = false;
                          error = exception.toString();
                        });
                      }
                    },
              child: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Import'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sharePack(BuildContext context, QuestionPack pack) async {
    final player = context.read<AuthRepository>().currentPlayer;
    if (player == null) {
      _showMessage(context, 'Sign in to share a pack.');
      return;
    }
    try {
      final code = await context.read<QuestionPacksViewModel>().sharePack(
        packId: pack.id,
        ownerUid: player.uid,
        ownerNickname: player.nickname,
      );
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pack shared'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Share this code with the people you want to play:'),
              const SizedBox(height: 12),
              SelectableText(
                code,
                key: const ValueKey('shared-pack-code'),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (context.mounted) _showMessage(context, error.toString());
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
                        onPressed: () => _importByCode(context),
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
                    onShare: (pack) => _sharePack(context, pack),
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
                    onShare: (pack) => _sharePack(context, pack),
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
