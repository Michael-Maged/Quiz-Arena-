/// The building blocks of the Game Setup screen, shared by the phone and the
/// tablet layouts. They only show the view-model and call it: they keep no state.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/contracts.dart';
import '../../../core/theme/spacing.dart';
import '../view_models/setup_view_model.dart';

/// A section heading ("Category", "Difficulty", ...).
class SetupSectionTitle extends StatelessWidget {
  const SetupSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: context.spacing.sm),
      child: Row(
        children: [
          Expanded(child: Text(title, style: text.titleMedium)),
          ?trailing,
        ],
      ),
    );
  }
}

/// Solo or pass-and-play.
class ModePicker extends StatelessWidget {
  const ModePicker({super.key, required this.vm});

  final SetupViewModel vm;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<GameMode>(
      key: const ValueKey('setup-mode'),
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: GameMode.solo,
          icon: Icon(Icons.person_outline),
          label: Text('Solo'),
        ),
        ButtonSegment(
          value: GameMode.passAndPlay,
          icon: Icon(Icons.groups_outlined),
          label: Text('Pass & play'),
        ),
      ],
      selected: {vm.mode},
      onSelectionChanged: (selection) => vm.setMode(selection.first),
    );
  }
}

/// The "Category" heading. Offline, an "Offline" badge says why only some
/// categories are listed (the ones with saved questions).
class CategoryTitle extends StatelessWidget {
  const CategoryTitle({super.key, required this.vm});

  final SetupViewModel vm;

  @override
  Widget build(BuildContext context) {
    return SetupSectionTitle(
      'Category',
      trailing: vm.offline
          ? Tooltip(
              message: 'No internet: only categories with saved questions',
              child: Chip(
                key: const ValueKey('setup-offline'),
                avatar: const Icon(Icons.cloud_off),
                label: const Text('Offline'),
                visualDensity: VisualDensity.compact,
              ),
            )
          : null,
    );
  }
}

/// Shows a spinner while the categories load the first time, an error with
/// "Try again" when they can't load, and [child] otherwise.
class CategoriesStatus extends StatelessWidget {
  const CategoriesStatus({super.key, required this.vm, required this.child});

  final SetupViewModel vm;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final theme = Theme.of(context);
    if (vm.categories.isEmpty && vm.loadingCategories) {
      return Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    if (vm.categories.isEmpty && vm.categoriesError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            vm.categoriesError!,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
          ),
          SizedBox(height: spacing.sm),
          OutlinedButton.icon(
            onPressed: () => vm.loadCategories(force: true),
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      );
    }
    return child;
  }
}

/// Phone: the categories as chips that wrap onto several lines.
class CategoryChips extends StatelessWidget {
  const CategoryChips({super.key, required this.vm});

  final SetupViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      children: [
        ChoiceChip(
          key: const ValueKey('setup-category-any'),
          avatar: const Icon(Icons.shuffle),
          label: Text(vm.anyCategoryLabel),
          selected: vm.categoryId == null,
          onSelected: (_) => vm.selectCategory(null),
        ),
        for (final category in vm.categories)
          ChoiceChip(
            key: ValueKey('setup-category-${category.id}'),
            label: Text(vm.categoryLabel(category)),
            selected: vm.categoryId == category.id,
            onSelected: (_) => vm.selectCategory(category.id),
          ),
      ],
    );
  }
}

/// Tablet / landscape: the categories as a grid of cards that fills the left side.
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({super.key, required this.vm});

  /// A card is at most this wide; the grid fits as many columns as it can.
  static const tileMaxWidth = 220.0;
  static const tileAspectRatio = 1.4;

  final SetupViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return GridView.extent(
      key: const ValueKey('setup-category-grid'),
      maxCrossAxisExtent: tileMaxWidth,
      childAspectRatio: tileAspectRatio,
      mainAxisSpacing: spacing.sm,
      crossAxisSpacing: spacing.sm,
      children: [
        CategoryCard(
          key: const ValueKey('setup-category-any'),
          name: vm.anyCategoryLabel,
          icon: Icons.shuffle,
          selected: vm.categoryId == null,
          onTap: () => vm.selectCategory(null),
        ),
        for (final category in vm.categories)
          CategoryCard(
            key: ValueKey('setup-category-${category.id}'),
            name: vm.categoryLabel(category),
            icon: Icons.category_outlined,
            selected: vm.categoryId == category.id,
            onTap: () => vm.selectCategory(category.id),
          ),
      ],
    );
  }
}

/// One category in [CategoryGrid]. Selected: filled with the secondary container
/// colour and a check mark.
class CategoryCard extends StatelessWidget {
  const CategoryCard({
    super.key,
    required this.name,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = context.spacing;
    final foreground = selected ? colors.onSecondaryContainer : colors.onSurface;
    return Card(
      clipBehavior: Clip.antiAlias,
      color: selected ? colors.secondaryContainer : null,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          selected: selected,
          button: true,
          child: Padding(
            padding: EdgeInsets.all(spacing.sm),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? Icons.check_circle : icon,
                  color: selected ? colors.onSecondaryContainer : colors.primary,
                ),
                SizedBox(height: spacing.sm),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Any / easy / medium / hard.
class DifficultyPicker extends StatelessWidget {
  const DifficultyPicker({super.key, required this.vm});

  final SetupViewModel vm;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<DifficultyOption>(
      key: const ValueKey('setup-difficulty'),
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: [
        for (final option in DifficultyOption.values)
          ButtonSegment(value: option, label: Text(option.label)),
      ],
      selected: {vm.difficulty},
      onSelectionChanged: (selection) => vm.setDifficulty(selection.first),
    );
  }
}

/// A slider from 5 to 50, with the number shown next to the title.
class QuestionCountSlider extends StatelessWidget {
  const QuestionCountSlider({super.key, required this.vm});

  final SetupViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = vm.questionCountError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SetupSectionTitle(
          'Number of questions',
          trailing: Text(
            '${vm.questionCount}',
            key: const ValueKey('setup-count-value'),
            style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary),
          ),
        ),
        Slider(
          key: const ValueKey('setup-count-slider'),
          value: vm.questionCount.toDouble(),
          min: SetupViewModel.minQuestions.toDouble(),
          max: SetupViewModel.maxQuestions.toDouble(),
          divisions: SetupViewModel.maxQuestions - SetupViewModel.minQuestions,
          label: '${vm.questionCount}',
          onChanged: (value) => vm.setQuestionCount(value.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${SetupViewModel.minQuestions}', style: theme.textTheme.labelSmall),
            Text('${SetupViewModel.maxQuestions}', style: theme.textTheme.labelSmall),
          ],
        ),
        if (error != null)
          Text(
            error,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
          ),
      ],
    );
  }
}

/// Pass-and-play: one name field per player, "Remove" down to 2, "Add player" up to 4.
///
/// Each field is keyed on the player's id and starts from the name in the
/// view-model, so a field rebuilt after rotation shows what was typed.
class PlayersSection extends StatelessWidget {
  const PlayersSection({super.key, required this.vm});

  final SetupViewModel vm;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SetupSectionTitle(
          'Players',
          trailing: Text(
            '${vm.players.length} of ${SetupViewModel.maxPlayers}',
            style: text.labelLarge,
          ),
        ),
        Text('Take turns on this device. Each player needs a different name.',
            style: text.bodySmall),
        SizedBox(height: spacing.md),
        for (final (index, player) in vm.players.indexed)
          Padding(
            padding: EdgeInsets.only(bottom: spacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('setup-player-${player.id}'),
                    initialValue: player.name,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Player ${index + 1}',
                      prefixIcon: const Icon(Icons.person_outline),
                      errorText: vm.playerNameError(player.id),
                    ),
                    onChanged: (name) => vm.setPlayerName(player.id, name),
                  ),
                ),
                SizedBox(width: spacing.xs),
                IconButton(
                  key: ValueKey('setup-remove-player-${player.id}'),
                  tooltip: 'Remove player',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: vm.canRemovePlayer ? () => vm.removePlayer(player.id) : null,
                ),
              ],
            ),
          ),
        TextButton.icon(
          key: const ValueKey('setup-add-player'),
          onPressed: vm.canAddPlayer ? vm.addPlayer : null,
          icon: const Icon(Icons.person_add_alt),
          label: const Text('Add player'),
        ),
      ],
    );
  }
}

/// "Start", disabled until every choice is valid.
class StartButton extends StatelessWidget {
  const StartButton({super.key, required this.vm, required this.onStart});

  final SetupViewModel vm;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: const ValueKey('setup-start'),
        onPressed: vm.canStart ? onStart : null,
        icon: const Icon(Icons.play_arrow),
        label: const Text('Start'),
      ),
    );
  }
}
