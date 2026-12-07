import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiz_arena/app/router.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/packs/views/pack_editor_screen.dart';
import 'package:quiz_arena/features/packs/views/question_packs_screen.dart';

void main() {
  testWidgets('packs route shows both lists and pack actions', (tester) async {
    final router = buildRouter(initialLocation: Routes.packs);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
    await tester.pumpAndSettle();

    expect(find.byType(QuestionPacksScreen), findsOneWidget);
    expect(find.text('My packs'), findsOneWidget);
    expect(find.text('Imported packs'), findsOneWidget);
    expect(find.text('Space Explorer'), findsOneWidget);
    expect(find.text('12 questions'), findsOneWidget);
    expect(find.text('Ancient Civilizations'), findsOneWidget);
    expect(find.text('15 questions'), findsOneWidget);
    expect(find.text('New pack'), findsOneWidget);
    expect(find.text('Import by code'), findsOneWidget);

    for (final action in ['play', 'edit', 'share']) {
      expect(
        find.byKey(ValueKey('pack-$action-space-explorer')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('pack-$action-ancient-civilizations')),
        findsOneWidget,
      );
    }

    await tester.tap(find.byKey(const ValueKey('pack-play-space-explorer')));
    await tester.pumpAndSettle();
    expect(
      find.text('Playing Space Explorer will be available in a later step.'),
      findsOneWidget,
    );
  });

  testWidgets('New pack opens the pack editor', (tester) async {
    final router = buildRouter(initialLocation: Routes.packs);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New pack'));
    await tester.pumpAndSettle();

    expect(find.byType(PackEditorScreen), findsOneWidget);
    expect(find.text('New pack'), findsOneWidget);
  });
}
