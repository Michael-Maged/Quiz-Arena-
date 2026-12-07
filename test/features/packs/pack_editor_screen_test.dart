import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiz_arena/app/router.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/packs/views/pack_editor_screen.dart';

void main() {
  testWidgets('pack editor shows a question and four answer fields', (
    tester,
  ) async {
    final router = buildRouter(
      initialLocation: '${Routes.packEdit}/space-explorer',
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
    await tester.pumpAndSettle();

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
    final router = buildRouter(
      initialLocation: '${Routes.packEdit}/space-explorer',
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('correct-option-C')));
    await tester.pumpAndSettle();

    final radioGroup = tester.widget<RadioGroup<String>>(
      find.byType(RadioGroup<String>),
    );
    expect(radioGroup.groupValue, 'C');
  });
}
