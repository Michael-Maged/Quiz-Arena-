import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiz_arena/app/router.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/challenges/views/challenge_detail_screen.dart';
import 'package:quiz_arena/features/challenges/views/new_challenge_screen.dart';

void main() {
  testWidgets('new challenge form sends a selected fake challenge to details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = buildRouter(initialLocation: Routes.challengeNew);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NewChallengeScreen), findsOneWidget);
    expect(find.text('Search by nickname'), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Difficulty'), findsOneWidget);
    expect(find.text('Number of questions'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('challenge-friend-search')),
      'may',
    );
    await tester.pumpAndSettle();
    expect(find.text('Maya'), findsOneWidget);
    expect(find.text('Omar'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('challenge-friend-Maya')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('challenge-category')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('challenge-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hard'));
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('send-challenge')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('send-challenge')));
    await tester.pumpAndSettle();

    expect(find.byType(ChallengeDetailScreen), findsOneWidget);
    expect(find.text('Challenge with Maya'), findsOneWidget);
    expect(find.text('Ready for your first attempt'), findsOneWidget);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
  });

  testWidgets('challenge detail shows a completed score and result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = buildRouter(
      initialLocation: '${Routes.challenge}/completed-demo',
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ChallengeDetailScreen), findsOneWidget);
    expect(find.text('Final score'), findsOneWidget);
    expect(find.text('You: 7'), findsOneWidget);
    expect(find.text('Adam: 5'), findsOneWidget);
    expect(find.text('You won'), findsOneWidget);
    expect(find.text('Play challenge'), findsNothing);
  });
}
