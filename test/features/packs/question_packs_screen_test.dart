import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiz_arena/app/router.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/features/packs/views/pack_editor_screen.dart';
import 'package:quiz_arena/features/packs/views/question_packs_screen.dart';

import 'pack_widget_test_support.dart';

void main() {
  testWidgets('lists stored packs and enables play for valid packs', (
    tester,
  ) async {
    final support = PackWidgetTestSupport();
    final ownPack = await support.addPack(
      title: 'Space Explorer',
      idPrefix: 'space',
    );
    final imported = await support.addPack(
      title: 'Ancient Civilizations',
      idPrefix: 'history',
      imported: true,
    );
    final router = buildRouter(initialLocation: Routes.packs);
    addTearDown(() => support.dispose(tester, router));

    await support.pumpApp(tester, router);

    expect(find.byType(QuestionPacksScreen), findsOneWidget);
    expect(find.text('My packs'), findsOneWidget);
    expect(find.text('Imported packs'), findsOneWidget);
    expect(find.text('Space Explorer'), findsOneWidget);
    expect(find.text('Ancient Civilizations'), findsOneWidget);
    expect(find.text('5 questions'), findsNWidgets(2));
    expect(find.byKey(ValueKey('pack-play-${ownPack.id}')), findsOneWidget);
    expect(find.byKey(ValueKey('pack-edit-${imported.id}')), findsOneWidget);

    final playButton = tester.widget<TextButton>(
      find.byKey(ValueKey('pack-play-${ownPack.id}')),
    );
    expect(playButton.onPressed, isNotNull);
  });

  testWidgets(
    'a draft can be saved but cannot be played before it has five questions',
    (tester) async {
      final support = PackWidgetTestSupport();
      final router = buildRouter(initialLocation: Routes.packs);
      addTearDown(() => support.dispose(tester, router));

      await support.pumpApp(tester, router);
      await tester.tap(find.text('New pack'));
      await tester.pumpAndSettle();

      expect(find.byType(PackEditorScreen), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('pack-title-field')),
        'My draft',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('save-pack')),
        300,
        scrollable: support.scrollable('pack-question-form'),
      );
      await tester.tap(find.byKey(const ValueKey('save-pack')));
      await tester.pumpAndSettle();

      expect(find.text('My draft'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('A pack needs at least 5 questions.'),
        300,
        scrollable: support.scrollable('question-packs-list'),
      );
      expect(find.text('A pack needs at least 5 questions.'), findsOneWidget);
      final savedPack = (await support.repository.getPacks()).single;
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('pack-play-${savedPack.id}')),
        300,
        scrollable: support.scrollable('question-packs-list'),
      );
      final playButton = tester.widget<TextButton>(
        find.byKey(ValueKey('pack-play-${savedPack.id}')),
      );
      expect(playButton.onPressed, isNull);
    },
  );

  testWidgets('deleting a pack requires confirmation and removes it', (
    tester,
  ) async {
    final support = PackWidgetTestSupport();
    final pack = await support.addPack(
      title: 'Delete this',
      idPrefix: 'delete',
    );
    final router = buildRouter(initialLocation: Routes.packs);
    addTearDown(() => support.dispose(tester, router));

    await support.pumpApp(tester, router);
    await tester.ensureVisible(find.byKey(ValueKey('pack-delete-${pack.id}')));
    await tester.tap(find.byKey(ValueKey('pack-delete-${pack.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Delete pack?'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('confirm-delete-pack-${pack.id}')));
    await tester.pumpAndSettle();

    expect(find.text('Delete this'), findsNothing);
    expect(await support.repository.getPack(pack.id), isNull);
  });

  testWidgets('imports a pack by code into the imported list', (tester) async {
    final support = PackWidgetTestSupport();
    final remotePack = await support.addPack(
      title: 'Shared science',
      idPrefix: 'shared',
    );
    support.sharedPacks.addRemotePack('ABC234', remotePack);
    final router = buildRouter(initialLocation: Routes.packs);
    addTearDown(() => support.dispose(tester, router));

    await support.pumpApp(tester, router);
    await tester.tap(find.text('Import by code'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('pack-import-code-field')),
      'abc234',
    );
    await tester.tap(find.byKey(const ValueKey('import-pack-by-code')));
    await tester.pumpAndSettle();

    expect(find.text('Imported Shared science.'), findsOneWidget);
    expect(find.text('Shared science'), findsNWidgets(2));
    expect((await support.repository.getPacks(imported: true)), hasLength(1));
  });

  testWidgets('sharing a pack shows its six-character code', (tester) async {
    final support = PackWidgetTestSupport();
    final pack = await support.addPack(
      title: 'Share this pack',
      idPrefix: 'share',
    );
    final router = buildRouter(initialLocation: Routes.packs);
    addTearDown(() => support.dispose(tester, router));

    await support.pumpApp(tester, router);
    await tester.ensureVisible(find.byKey(ValueKey('pack-share-${pack.id}')));
    await tester.tap(find.byKey(ValueKey('pack-share-${pack.id}')));
    await tester.pumpAndSettle();

    expect(find.text('Pack shared'), findsOneWidget);
    expect(find.byKey(const ValueKey('shared-pack-code')), findsOneWidget);
    expect(find.text('ABC234'), findsOneWidget);
  });
}
