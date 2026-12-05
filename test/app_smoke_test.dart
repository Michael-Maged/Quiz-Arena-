import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/app/app_dependencies.dart';
import 'package:quiz_arena/app/providers.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('app starts on the fakes and can go from Home to the Arena', (tester) async {
    final deps = AppDependencies(
      database: AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath),
    );

    await tester.pumpWidget(QuizArenaApp(providers: buildProviders(deps)));
    await tester.pumpAndSettle();

    // Splash → Home, because the fake player is signed in.
    expect(find.text('Hi, Tester!'), findsOneWidget);

    await tester.tap(find.byTooltip('Leaderboards'));
    await tester.pumpAndSettle();

    expect(find.text('Leaderboards & Profile'), findsOneWidget);
    expect(find.textContaining('No scores yet'), findsOneWidget); // Firebase off → empty board
  });
}
