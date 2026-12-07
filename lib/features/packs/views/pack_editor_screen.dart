import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';
import '../question_pack_samples.dart';

class PackEditorScreen extends StatefulWidget {
  const PackEditorScreen({super.key, required this.packId});

  static const wideBreakpoint = 600.0;

  final String packId;

  @override
  State<PackEditorScreen> createState() => _PackEditorScreenState();
}

class _PackEditorScreenState extends State<PackEditorScreen> {
  static const _optionLabels = ['A', 'B', 'C', 'D'];

  late String _selectedPackId;
  late final TextEditingController _questionController;
  late final List<TextEditingController> _optionControllers;
  int? _correctOption;

  @override
  void initState() {
    super.initState();
    _selectedPackId = widget.packId;
    _questionController = TextEditingController();
    _optionControllers = List.generate(4, (_) => TextEditingController());
  }

  @override
  void didUpdateWidget(PackEditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.packId != oldWidget.packId) {
      _selectedPackId = widget.packId;
      _clearQuestion();
    }
  }

  @override
  void dispose() {
    _questionController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _selectPack(String packId) {
    if (packId == _selectedPackId) return;
    setState(() {
      _selectedPackId = packId;
      _clearQuestion();
    });
  }

  void _clearQuestion() {
    _questionController.clear();
    for (final controller in _optionControllers) {
      controller.clear();
    }
    _correctOption = null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_selectedPackId == 'new' ? 'New pack' : 'Edit pack'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < PackEditorScreen.wideBreakpoint) {
            return _questionForm(context);
          }

          final listWidth = constraints.maxWidth >= 900 ? 320.0 : 260.0;
          return Row(
            children: [
              SizedBox(
                key: const ValueKey('pack-list-pane'),
                width: listWidth,
                child: _PackListPane(
                  selectedPackId: _selectedPackId,
                  onSelect: _selectPack,
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                key: const ValueKey('pack-editor-pane'),
                child: _questionForm(context),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _questionForm(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    return ListView(
      key: const ValueKey('pack-question-form'),
      padding: EdgeInsets.all(spacing.md),
      children: [
        Text('Question', style: text.titleLarge),
        SizedBox(height: spacing.sm),
        TextField(
          key: const ValueKey('pack-question-field'),
          controller: _questionController,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Question text',
            alignLabelWithHint: true,
          ),
        ),
        SizedBox(height: spacing.lg),
        Text('Answer options', style: text.titleMedium),
        SizedBox(height: spacing.xs),
        Text('Select the correct answer.', style: text.bodyMedium),
        SizedBox(height: spacing.sm),
        RadioGroup<String>(
          groupValue: _correctOption == null
              ? null
              : _optionLabels[_correctOption!],
          onChanged: (option) {
            setState(() {
              _correctOption = option == null
                  ? null
                  : _optionLabels.indexOf(option);
            });
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < _optionLabels.length; index++) ...[
                _AnswerOption(
                  label: _optionLabels[index],
                  controller: _optionControllers[index],
                  selected: _correctOption == index,
                ),
                if (index < _optionLabels.length - 1)
                  SizedBox(height: spacing.sm),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PackListPane extends StatelessWidget {
  const _PackListPane({required this.selectedPackId, required this.onSelect});

  final String selectedPackId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    return ListView(
      key: const ValueKey('pack-list'),
      padding: EdgeInsets.all(spacing.md),
      children: [
        Text('My packs', style: text.titleMedium),
        SizedBox(height: spacing.xs),
        for (final pack in QuestionPackSamples.myPacks)
          _PackListTile(
            pack: pack,
            selected: pack.id == selectedPackId,
            onTap: () => onSelect(pack.id),
          ),
        SizedBox(height: spacing.md),
        Text('Imported packs', style: text.titleMedium),
        SizedBox(height: spacing.xs),
        for (final pack in QuestionPackSamples.importedPacks)
          _PackListTile(
            pack: pack,
            selected: pack.id == selectedPackId,
            onTap: () => onSelect(pack.id),
          ),
      ],
    );
  }
}

class _PackListTile extends StatelessWidget {
  const _PackListTile({
    required this.pack,
    required this.selected,
    required this.onTap,
  });

  final QuestionPackSummary pack;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    key: ValueKey('pack-editor-select-${pack.id}'),
    selected: selected,
    selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
    leading: const Icon(Icons.inventory_2_outlined),
    title: Text(pack.title),
    subtitle: Text('${pack.questionCount} questions'),
    onTap: onTap,
  );
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    required this.label,
    required this.controller,
    required this.selected,
  });

  final String label;
  final TextEditingController controller;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: selected ? scheme.secondaryContainer : null,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: spacing.md,
          end: spacing.sm,
          top: spacing.xs,
          bottom: spacing.xs,
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: ValueKey('pack-option-$label-field'),
                controller: controller,
                decoration: InputDecoration(labelText: 'Option $label'),
              ),
            ),
            Tooltip(
              message: 'Mark option $label as correct',
              child: Radio<String>(
                key: ValueKey('correct-option-$label'),
                value: label,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
