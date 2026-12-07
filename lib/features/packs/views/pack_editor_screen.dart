import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';

class PackEditorScreen extends StatefulWidget {
  const PackEditorScreen({super.key, required this.packId});

  final String packId;

  @override
  State<PackEditorScreen> createState() => _PackEditorScreenState();
}

class _PackEditorScreenState extends State<PackEditorScreen> {
  static const _optionLabels = ['A', 'B', 'C', 'D'];

  int? _correctOption;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final isNewPack = widget.packId == 'new';

    return Scaffold(
      appBar: AppBar(title: Text(isNewPack ? 'New pack' : 'Edit pack')),
      body: ListView(
        padding: EdgeInsets.all(spacing.md),
        children: [
          Text('Question', style: text.titleLarge),
          SizedBox(height: spacing.sm),
          TextField(
            key: const ValueKey('pack-question-field'),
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
                    selected: _correctOption == index,
                  ),
                  if (index < _optionLabels.length - 1)
                    SizedBox(height: spacing.sm),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({required this.label, required this.selected});

  final String label;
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
