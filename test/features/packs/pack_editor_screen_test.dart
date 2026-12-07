import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiz_arena/app/router.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/packs/views/pack_editor_screen.dart';

const _phone = Size(390, 844);
const _tablet = Size(1100, 800);

Future<void> _pumpEditor(
  WidgetTester tester, {
  Size size = _phone,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = buildRouter(
    initialLocation: '${Routes.packEdit}/space-explorer',
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(theme: theme ?? AppTheme.light, routerConfig: router),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('pack editor shows a question and four answer fields', (
    tester,
  ) async {
    await _pumpEditor(tester);

    expect(find.byType(PackEditorScreen), findsOneWidget);
    expect(find.text('Edit pack'), findsOneWidget);
    expect(find.byKey(const ValueKey('pack-question-field')), findsOneWidget);
    for (final option in ['A', 'B', 'C', 'D']) {
      expect(find.byKey(ValueKey('pack-option-$option-field')), findsOneWidget);
      expect(find.byKey(ValueKey('correct-option-$option')), findsOneWidget);
    }
  });

  testWidgets('choosing an option marks it as the single correct answer', (
    tester,
  ) async {
    await _pumpEditor(tester);

    await tester.tap(find.byKey(const ValueKey('correct-option-C')));
    await tester.pumpAndSettle();

    final radioGroup = tester.widget<RadioGroup<String>>(
      find.byType(RadioGroup<String>),
    );
    expect(radioGroup.groupValue, 'C');
  });

  testWidgets('tablet shows the pack list left of the editor', (tester) async {
    await _pumpEditor(tester, size: _tablet, theme: AppTheme.dark);

    final listPane = find.byKey(const ValueKey('pack-list-pane'));
    final editorPane = find.byKey(const ValueKey('pack-editor-pane'));
    expect(listPane, findsOneWidget);
    expect(editorPane, findsOneWidget);
    expect(
      tester.getTopLeft(listPane).dx,
      lessThan(tester.getTopLeft(editorPane).dx),
    );
    expect(find.text('My packs'), findsOneWidget);
    expect(find.text('Imported packs'), findsOneWidget);
  });

  testWidgets('rotation keeps question, options, and correct answer', (
    tester,
  ) async {
    await _pumpEditor(tester);

    await tester.enterText(
      find.byKey(const ValueKey('pack-question-field')),
      'Which planet is known as the Red Planet?',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('pack-option-B-field')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('pack-option-B-field')),
      'Mars',
    );
    await tester.tap(find.byKey(const ValueKey('correct-option-B')));
    await tester.pumpAndSettle();

    tester.view.physicalSize = _tablet;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pack-list-pane')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('pack-question-field')))
          .controller
          ?.text,
      'Which planet is known as the Red Planet?',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('pack-option-B-field')))
          .controller
          ?.text,
      'Mars',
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
          .widget<TextField>(find.byKey(const ValueKey('pack-question-field')))
          .controller
          ?.text,
      'Which planet is known as the Red Planet?',
    );
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'B',
    );
  });
}
