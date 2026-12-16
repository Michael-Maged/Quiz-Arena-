import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/models/question.dart';
import '../../../core/contracts/models/question_pack.dart';
import '../../../core/theme/spacing.dart';
import '../logic/question_validator.dart';
import '../view_models/pack_editor_view_model.dart';
import '../view_models/question_packs_view_model.dart';

class PackEditorScreen extends StatefulWidget {
  const PackEditorScreen({super.key, required this.packId});

  static const wideBreakpoint = 600.0;

  final String packId;

  @override
  State<PackEditorScreen> createState() => _PackEditorScreenState();
}

class _PackEditorScreenState extends State<PackEditorScreen> {
  static const _optionLabels = ['A', 'B', 'C', 'D'];

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _questionController;
  late final List<TextEditingController> _optionControllers;
  int? _correctOption;
  int? _editingQuestionIndex;
  QuestionFormValidation? _validation;
  bool _titleSaveAttempted = false;
  bool _loadedFromRepository = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _questionController = TextEditingController();
    _optionControllers = List.generate(4, (_) => TextEditingController());
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPack());
  }

  Future<void> _loadPack() async {
    final vm = context.read<PackEditorViewModel>();
    await vm.load();
    if (!mounted || vm.pack == null || _loadedFromRepository) return;
    final pack = vm.pack!;
    setState(() {
      _titleController.text = pack.title;
      _descriptionController.text = pack.description ?? '';
      _loadedFromRepository = true;
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _questionController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _validateDraft() {
    if (!_titleSaveAttempted && _validation == null) return;
    setState(() {
      _validation = QuestionValidator.validateQuestion(
        questionText: _questionController.text,
        options: [for (final controller in _optionControllers) controller.text],
        correctOption: _correctOption,
      );
    });
  }

  void _addOrUpdateQuestion(PackEditorViewModel vm) {
    final validation = QuestionValidator.validateQuestion(
      questionText: _questionController.text,
      options: [for (final controller in _optionControllers) controller.text],
      correctOption: _correctOption,
    );
    setState(() => _validation = validation);
    if (!validation.isValid) return;
    if (_editingQuestionIndex == null && vm.questions.length >= 50) return;

    final options = [
      for (final controller in _optionControllers) controller.text.trim(),
    ];
    final correct = _correctOption!;
    final editingQuestion = _editingQuestionIndex == null
        ? null
        : vm.questions[_editingQuestionIndex!];
    final question = Question(
      id: editingQuestion?.id ?? const Uuid().v4(),
      text: _questionController.text.trim(),
      correctAnswer: options[correct],
      incorrectAnswers: [
        for (var index = 0; index < options.length; index++)
          if (index != correct) options[index],
      ],
    );

    final editingIndex = _editingQuestionIndex;
    if (editingIndex == null) {
      vm.addQuestion(question);
    } else {
      vm.updateQuestion(editingIndex, question);
    }
    _clearQuestionForm();
  }

  void _editQuestion(int index, Question question) {
    setState(() {
      _editingQuestionIndex = index;
      _questionController.text = question.text;
      final options = question.allAnswers;
      for (var option = 0; option < _optionControllers.length; option++) {
        _optionControllers[option].text = options[option];
      }
      _correctOption = 0;
      _validation = null;
    });
  }

  void _clearQuestionForm() {
    setState(() {
      _editingQuestionIndex = null;
      _questionController.clear();
      for (final controller in _optionControllers) {
        controller.clear();
      }
      _correctOption = null;
      _validation = null;
    });
  }

  Future<void> _savePack(PackEditorViewModel vm) async {
    setState(() => _titleSaveAttempted = true);
    if (_titleController.text.trim().isEmpty) return;
    final hasQuestionDraft =
        _questionController.text.trim().isNotEmpty ||
        _optionControllers.any(
          (controller) => controller.text.trim().isNotEmpty,
        ) ||
        _correctOption != null;
    if (hasQuestionDraft) {
      final validation = QuestionValidator.validateQuestion(
        questionText: _questionController.text,
        options: [for (final controller in _optionControllers) controller.text],
        correctOption: _correctOption,
      );
      setState(() => _validation = validation);
      if (!validation.isValid) return;
      _addOrUpdateQuestion(vm);
    }
    try {
      await vm.save(
        title: _titleController.text,
        description: _descriptionController.text,
      );
      if (mounted) context.pop(true);
    } catch (_) {
      // The view-model exposes the failure for the form to display.
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PackEditorViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(vm.isNew ? 'New pack' : 'Edit pack')),
      body: vm.loading
          ? const Center(child: CircularProgressIndicator())
          : vm.error != null && !vm.isNew
          ? _LoadError(message: vm.error!)
          : LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < PackEditorScreen.wideBreakpoint) {
                  return _packForm(context, vm);
                }
                final listWidth = constraints.maxWidth >= 900 ? 320.0 : 260.0;
                return Row(
                  children: [
                    SizedBox(
                      key: const ValueKey('pack-list-pane'),
                      width: listWidth,
                      child: const _PackListPane(),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      key: const ValueKey('pack-editor-pane'),
                      child: _packForm(context, vm),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _packForm(BuildContext context, PackEditorViewModel vm) {
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final titleError =
        _titleSaveAttempted && _titleController.text.trim().isEmpty
        ? 'Enter a pack title.'
        : null;
    final packCountError = QuestionValidator.validatePackQuestionCount(
      vm.questions.length,
    );

    return ListView(
      key: const ValueKey('pack-question-form'),
      padding: EdgeInsets.all(spacing.md),
      children: [
        Text('Pack details', style: text.titleLarge),
        SizedBox(height: spacing.sm),
        TextField(
          key: const ValueKey('pack-title-field'),
          controller: _titleController,
          decoration: InputDecoration(
            labelText: 'Pack title',
            errorText: titleError,
          ),
          textCapitalization: TextCapitalization.sentences,
        ),
        SizedBox(height: spacing.sm),
        TextField(
          key: const ValueKey('pack-description-field'),
          controller: _descriptionController,
          decoration: const InputDecoration(
            labelText: 'Description (optional)',
          ),
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
        ),
        SizedBox(height: spacing.lg),
        Text('Questions (${vm.questions.length}/50)', style: text.titleMedium),
        SizedBox(height: spacing.xs),
        Text(
          packCountError ?? 'This pack is ready to play.',
          style: text.bodySmall?.copyWith(
            color: packCountError == null ? scheme.primary : scheme.error,
          ),
        ),
        SizedBox(height: spacing.sm),
        if (vm.questions.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: spacing.sm),
            child: Text('Add at least 5 questions to play this pack.'),
          )
        else
          for (var index = 0; index < vm.questions.length; index++)
            _SavedQuestionTile(
              index: index,
              question: vm.questions[index],
              onEdit: () => _editQuestion(index, vm.questions[index]),
              onDelete: () => _deleteQuestion(vm, index),
              onMoveUp: index == 0
                  ? null
                  : () => _moveQuestion(vm, index, index - 1),
              onMoveDown: index == vm.questions.length - 1
                  ? null
                  : () => _moveQuestion(vm, index, index + 1),
            ),
        SizedBox(height: spacing.lg),
        Text(
          _editingQuestionIndex == null ? 'Add a question' : 'Edit question',
          style: text.titleMedium,
        ),
        SizedBox(height: spacing.sm),
        TextField(
          key: const ValueKey('pack-question-field'),
          controller: _questionController,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Question text',
            alignLabelWithHint: true,
            errorText: _validation?.questionError,
          ),
          onChanged: (_) => _validateDraft(),
          textCapitalization: TextCapitalization.sentences,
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
            _validateDraft();
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < _optionLabels.length; index++) ...[
                _AnswerOption(
                  label: _optionLabels[index],
                  controller: _optionControllers[index],
                  selected: _correctOption == index,
                  errorText: _validation?.optionErrors[index],
                  onChanged: (_) => _validateDraft(),
                ),
                if (index < _optionLabels.length - 1)
                  SizedBox(height: spacing.sm),
              ],
            ],
          ),
        ),
        if (_validation?.correctOptionError case final error?)
          Padding(
            padding: EdgeInsets.only(top: spacing.xs),
            child: Text(
              error,
              style: text.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
        SizedBox(height: spacing.md),
        Wrap(
          spacing: spacing.sm,
          runSpacing: spacing.sm,
          children: [
            FilledButton.icon(
              key: const ValueKey('save-pack-question'),
              onPressed:
                  vm.questions.length >= 50 && _editingQuestionIndex == null ||
                      _validation?.isValid == false
                  ? null
                  : () => _addOrUpdateQuestion(vm),
              icon: Icon(
                _editingQuestionIndex == null ? Icons.add : Icons.save_outlined,
              ),
              label: Text(
                _editingQuestionIndex == null
                    ? 'Add question'
                    : 'Update question',
              ),
            ),
            if (_editingQuestionIndex != null)
              TextButton(
                onPressed: _clearQuestionForm,
                child: const Text('Cancel edit'),
              ),
          ],
        ),
        SizedBox(height: spacing.lg),
        if (vm.error != null) ...[
          Text(
            'Could not save this pack: ${vm.error}',
            style: text.bodyMedium?.copyWith(color: scheme.error),
          ),
          SizedBox(height: spacing.sm),
        ],
        FilledButton.icon(
          key: const ValueKey('save-pack'),
          onPressed: vm.saving ? null : () => _savePack(vm),
          icon: vm.saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(vm.saving ? 'Saving...' : 'Save pack'),
        ),
      ],
    );
  }

  void _deleteQuestion(PackEditorViewModel vm, int index) {
    final editingIndex = _editingQuestionIndex;
    vm.removeQuestion(index);
    if (editingIndex == index) {
      _clearQuestionForm();
    } else if (editingIndex != null && editingIndex > index) {
      setState(() => _editingQuestionIndex = editingIndex - 1);
    }
  }

  void _moveQuestion(PackEditorViewModel vm, int from, int to) {
    final editingIndex = _editingQuestionIndex;
    vm.moveQuestion(from, to);
    if (editingIndex == null) return;
    if (editingIndex == from) {
      setState(() => _editingQuestionIndex = to);
    } else if (from < to && editingIndex > from && editingIndex <= to) {
      setState(() => _editingQuestionIndex = editingIndex - 1);
    } else if (from > to && editingIndex >= to && editingIndex < from) {
      setState(() => _editingQuestionIndex = editingIndex + 1);
    }
  }
}

class _PackListPane extends StatelessWidget {
  const _PackListPane();

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final vm = context.watch<QuestionPacksViewModel>();
    return ListView(
      key: const ValueKey('pack-list'),
      padding: EdgeInsets.all(spacing.md),
      children: [
        Text('My packs', style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: spacing.xs),
        if (vm.myPacks.isEmpty)
          const Text('No packs yet.')
        else
          for (final pack in vm.myPacks)
            _PackListTile(pack: pack, onTap: () => _open(context, pack)),
        SizedBox(height: spacing.md),
        Text('Imported packs', style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: spacing.xs),
        if (vm.importedPacks.isEmpty)
          const Text('No imported packs.')
        else
          for (final pack in vm.importedPacks)
            _PackListTile(pack: pack, onTap: () => _open(context, pack)),
      ],
    );
  }

  void _open(BuildContext context, QuestionPack pack) {
    context.go('${Routes.packEdit}/${pack.id}');
  }
}

class _PackListTile extends StatelessWidget {
  const _PackListTile({required this.pack, required this.onTap});

  final QuestionPack pack;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    key: ValueKey('pack-editor-select-${pack.id}'),
    leading: const Icon(Icons.inventory_2_outlined),
    title: Text(pack.title),
    subtitle: Text('${pack.questions.length} questions'),
    onTap: onTap,
  );
}

class _SavedQuestionTile extends StatelessWidget {
  const _SavedQuestionTile({
    required this.index,
    required this.question,
    required this.onEdit,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final int index;
  final Question question;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(spacing.sm),
        child: Row(
          children: [
            Expanded(
              child: ListTile(
                key: ValueKey('pack-question-${question.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text('${index + 1}. ${question.text}'),
                subtitle: Text('Correct answer: ${question.correctAnswer}'),
                onTap: onEdit,
              ),
            ),
            IconButton(
              key: ValueKey('move-pack-question-up-${question.id}'),
              tooltip: 'Move question up',
              onPressed: onMoveUp,
              icon: const Icon(Icons.arrow_upward),
            ),
            IconButton(
              key: ValueKey('move-pack-question-down-${question.id}'),
              tooltip: 'Move question down',
              onPressed: onMoveDown,
              icon: const Icon(Icons.arrow_downward),
            ),
            IconButton(
              key: ValueKey('delete-pack-question-${question.id}'),
              tooltip: 'Delete question',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    required this.label,
    required this.controller,
    required this.selected,
    required this.errorText,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final bool selected;
  final String? errorText;
  final ValueChanged<String> onChanged;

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
                decoration: InputDecoration(
                  labelText: 'Option $label',
                  errorText: errorText,
                ),
                onChanged: onChanged,
                textCapitalization: TextCapitalization.sentences,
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

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.all(context.spacing.md),
      child: Text(
        'Could not load this pack: $message',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}
