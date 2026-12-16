import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiz_arena/app/router.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/packs/views/pack_editor_screen.dart';
import 'package:quiz_arena/features/packs/view_models/pack_editor_view_model.dart';
import 'package:provider/provider.dart';

import 'pack_widget_test_support.dart';

const _phone = Size(390, 844);
const _tablet = Size(1100, 800);

Future<void> _pumpEditor(
  WidgetTester tester,
  PackWidgetTestSupport support, {
  required String packId,
  Size size = _phone,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = buildRouter(initialLocation: '${Routes.packEdit}/$packId');
  addTearDown(() => support.dispose(tester, router));
  await support.pumpApp(tester, router, theme: theme);
}

void main() {
  testWidgets('loads an existing pack and shows four answer fields', (
    tester,
  ) async {
    final support = PackWidgetTestSupport();
    final pack = await support.addPack(
      title: 'Space Explorer',
      idPrefix: 'space',
    );
    await _pumpEditor(tester, support, packId: pack.id);

    expect(find.byType(PackEditorScreen), findsOneWidget);
    expect(find.text('Edit pack'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('pack-title-field')))
          .controller
          ?.text,
      'Space Explorer',
    );
    final vm = Provider.of<PackEditorViewModel>(
      tester.element(find.byType(PackEditorScreen)),
      listen: false,
    );
    expect(vm.questions, pack.questions);
    for (final option in ['A', 'B', 'C', 'D']) {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('pack-option-$option-field')),
        300,
        scrollable: support.scrollable('pack-question-form'),
      );
      expect(find.byKey(ValueKey('pack-option-$option-field')), findsOneWidget);
      expect(find.byKey(ValueKey('correct-option-$option')), findsOneWidget);
    }
  });

  testWidgets('adds and saves a question in a new local pack', (tester) async {
    final support = PackWidgetTestSupport();
    final router = buildRouter(initialLocation: Routes.packs);
    addTearDown(() => support.dispose(tester, router));
    await support.pumpApp(tester, router);

    await tester.tap(find.text('New pack'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('pack-title-field')),
      'Planets',
    );
    await tester.enterText(
      find.byKey(const ValueKey('pack-question-field')),
      'Which planet is known as the Red Planet?',
    );
    for (final entry in {
      'A': 'Venus',
      'B': 'Mars',
      'C': 'Earth',
      'D': 'Jupiter',
    }.entries) {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('pack-option-${entry.key}-field')),
        300,
        scrollable: support.scrollable('pack-question-form'),
      );
      await tester.enterText(
        find.byKey(ValueKey('pack-option-${entry.key}-field')),
        entry.value,
      );
    }
    await tester.tap(find.byKey(const ValueKey('correct-option-B')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('save-pack-question')),
      300,
      scrollable: support.scrollable('pack-question-form'),
    );
    await tester.tap(find.byKey(const ValueKey('save-pack-question')));
    await tester.pumpAndSettle();
    final editorVm = Provider.of<PackEditorViewModel>(
      tester.element(find.byType(PackEditorScreen)),
      listen: false,
    );
    expect(editorVm.questions, hasLength(1));
    expect(
      editorVm.questions.single.text,
      'Which planet is known as the Red Planet?',
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('save-pack')),
      300,
      scrollable: support.scrollable('pack-question-form'),
    );
    await tester.tap(find.byKey(const ValueKey('save-pack')));
    await tester.pumpAndSettle();

    final savedPack = (await support.repository.getPacks()).single;
    expect(savedPack.title, 'Planets');
    expect(savedPack.questions, hasLength(1));
    expect(savedPack.questions.single.correctAnswer, 'Mars');
    expect(savedPack.questions.single.incorrectAnswers, [
      'Venus',
      'Earth',
      'Jupiter',
    ]);
    expect(find.byType(PackEditorScreen), findsNothing);
  });

  testWidgets('shows validation errors and blocks adding an invalid question', (
    tester,
  ) async {
    final support = PackWidgetTestSupport();
    await _pumpEditor(tester, support, packId: PackEditorViewModel.newPackId);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('save-pack-question')),
      300,
      scrollable: support.scrollable('pack-question-form'),
    );
    await tester.tap(find.byKey(const ValueKey('save-pack-question')));
    await tester.pumpAndSettle();

    expect(find.text('Write the question.'), findsOneWidget);
    expect(find.text('Option A is empty.'), findsOneWidget);
    expect(find.text('Choose the correct answer.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('save-pack-question')),
          )
          .onPressed,
      isNull,
    );
    final vm = Provider.of<PackEditorViewModel>(
      tester.element(find.byType(PackEditorScreen)),
      listen: false,
    );
    expect(vm.questions, isEmpty);
  });

  testWidgets('tablet dark layout shows the live pack list beside the editor', (
    tester,
  ) async {
    final support = PackWidgetTestSupport();
    final pack = await support.addPack(title: 'History', idPrefix: 'history');
    await _pumpEditor(
      tester,
      support,
      packId: pack.id,
      size: _tablet,
      theme: AppTheme.dark,
    );

    final listPane = find.byKey(const ValueKey('pack-list-pane'));
    final editorPane = find.byKey(const ValueKey('pack-editor-pane'));
    expect(listPane, findsOneWidget);
    expect(editorPane, findsOneWidget);
    expect(
      tester.getTopLeft(listPane).dx,
      lessThan(tester.getTopLeft(editorPane).dx),
    );
    expect(find.text('History'), findsWidgets);
    expect(
      find.byKey(ValueKey('pack-editor-select-${pack.id}')),
      findsOneWidget,
    );
  });

  testWidgets(
    'rotation keeps the unsaved title, question, options and answer',
    (tester) async {
      final support = PackWidgetTestSupport();
      await _pumpEditor(tester, support, packId: PackEditorViewModel.newPackId);

      await tester.enterText(
        find.byKey(const ValueKey('pack-title-field')),
        'Rotation pack',
      );
      await tester.enterText(
        find.byKey(const ValueKey('pack-question-field')),
        'Question before rotation?',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('pack-option-B-field')),
        300,
        scrollable: support.scrollable('pack-question-form'),
      );
      await tester.enterText(
        find.byKey(const ValueKey('pack-option-B-field')),
        'Correct option',
      );
      await tester.tap(find.byKey(const ValueKey('correct-option-B')));
      await tester.pumpAndSettle();

      tester.view.physicalSize = _tablet;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pack-list-pane')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('pack-title-field')))
            .controller
            ?.text,
        'Rotation pack',
      );
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('pack-question-field')),
            )
            .controller
            ?.text,
        'Question before rotation?',
      );
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'B',
      );

      tester.view.physicalSize = _phone;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pack-list-pane')), findsNothing);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('pack-option-B-field')),
            )
            .controller
            ?.text,
        'Correct option',
      );
    },
  );
}
