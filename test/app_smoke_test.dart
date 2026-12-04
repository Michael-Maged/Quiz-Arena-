import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/app/app_dependencies.dart';
import 'package:quiz_arena/app/providers.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('app starts on the fakes and can navigate between placeholders', (tester) async {
    final deps = AppDependencies(
      database: AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath),
    );

    await tester.pumpWidget(QuizArenaApp(providers: buildProviders(deps)));
    await tester.pumpAndSettle();

    expect(find.text('Home – built by Part 1'), findsOneWidget);

    await tester.tap(find.text('Arena'));
    await tester.pumpAndSettle();

    expect(find.text('Leaderboards & Profile'), findsOneWidget);
    expect(find.textContaining('No scores yet'), findsOneWidget); // Firebase off → empty board
  });
}
