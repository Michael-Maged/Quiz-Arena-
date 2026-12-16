import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/models/category.dart';
import '../../../core/contracts/models/enums.dart';
import '../../../core/theme/spacing.dart';
import '../view_models/challenges_view_model.dart';

class NewChallengeScreen extends StatefulWidget {
  const NewChallengeScreen({super.key});

  @override
  State<NewChallengeScreen> createState() => _NewChallengeScreenState();
}

class _NewChallengeScreenState extends State<NewChallengeScreen> {
  String _nicknameQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ChallengesViewModel>().loadCategories();
    });
  }

  Future<void> _sendChallenge(ChallengesViewModel viewModel) async {
    try {
      final challenge = await viewModel.sendChallenge();
      if (!mounted) return;
      context.push('${Routes.challenge}/${challenge.id}');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final vm = context.watch<ChallengesViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('New challenge')),
      body: ListView(
        padding: EdgeInsets.all(spacing.md),
        children: [
          Text('Choose a friend', style: text.titleLarge),
          SizedBox(height: spacing.sm),
          TextField(
            key: const ValueKey('challenge-friend-search'),
            textCapitalization: TextCapitalization.none,
            decoration: const InputDecoration(
              labelText: 'Search by nickname',
              helperText: 'Enter at least 2 characters.',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (query) {
              setState(() => _nicknameQuery = query);
              vm.searchPlayers(query);
            },
          ),
          SizedBox(height: spacing.sm),
          if (vm.searchingPlayers)
            const Center(child: CircularProgressIndicator())
          else if (vm.searchError != null)
            Text(
              vm.searchError!,
              style: text.bodyMedium?.copyWith(color: scheme.error),
            )
          else if (vm.matchingPlayers.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: spacing.sm),
              child: Text(
                _nicknameQuery.trim().length < 2
                    ? 'Enter at least 2 characters to search.'
                    : 'No players match that nickname.',
              ),
            )
          else
            for (final player in vm.matchingPlayers)
              Padding(
                padding: EdgeInsets.only(bottom: spacing.xs),
                child: Card(
                  color: player.uid == vm.selectedPlayer?.uid
                      ? scheme.secondaryContainer
                      : null,
                  child: ListTile(
                    key: ValueKey('challenge-friend-${player.uid}'),
                    onTap: () => vm.selectPlayer(player),
                    leading: CircleAvatar(
                      backgroundColor: scheme.tertiaryContainer,
                      foregroundColor: scheme.onTertiaryContainer,
                      child: Text(player.nickname.characters.first),
                    ),
                    title: Text(player.nickname),
                    trailing: player.uid == vm.selectedPlayer?.uid
                        ? const Icon(Icons.check_circle)
                        : const Icon(Icons.chevron_right),
                  ),
                ),
              ),
          SizedBox(height: spacing.md),
          Text('Challenge settings', style: text.titleLarge),
          SizedBox(height: spacing.sm),
          if (vm.loadingCategories)
            const Center(child: CircularProgressIndicator())
          else if (vm.categoryError != null)
            Text(
              vm.categoryError!,
              style: text.bodyMedium?.copyWith(color: scheme.error),
            )
          else if (vm.categories.isEmpty)
            const Text('No categories are available right now.')
          else
            DropdownButtonFormField<Category>(
              key: const ValueKey('challenge-category'),
              initialValue: vm.selectedCategory,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final category in vm.categories)
                  DropdownMenuItem(value: category, child: Text(category.name)),
              ],
              onChanged: vm.selectCategory,
            ),
          SizedBox(height: spacing.lg),
          Text('Difficulty', style: text.titleMedium),
          SizedBox(height: spacing.sm),
          SegmentedButton<Difficulty>(
            segments: [
              for (final difficulty in Difficulty.values)
                ButtonSegment(
                  value: difficulty,
                  label: Text(_label(difficulty)),
                ),
            ],
            selected: {vm.difficulty},
            onSelectionChanged: (selection) =>
                vm.selectDifficulty(selection.first),
          ),
          SizedBox(height: spacing.lg),
          Text('Number of questions', style: text.titleMedium),
          SizedBox(height: spacing.sm),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 5, label: Text('5')),
              ButtonSegment(value: 10, label: Text('10')),
              ButtonSegment(value: 15, label: Text('15')),
            ],
            selected: {vm.questionCount},
            onSelectionChanged: (selection) =>
                vm.selectQuestionCount(selection.first),
          ),
          SizedBox(height: spacing.lg),
          FilledButton.icon(
            key: const ValueKey('send-challenge'),
            onPressed:
                vm.selectedPlayer == null ||
                    vm.selectedCategory == null ||
                    vm.sending
                ? null
                : () => _sendChallenge(vm),
            icon: vm.sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: const Text('Send challenge'),
          ),
        ],
      ),
    );
  }

  static String _label(Difficulty difficulty) =>
      '${difficulty.name[0].toUpperCase()}${difficulty.name.substring(1)}';
}
