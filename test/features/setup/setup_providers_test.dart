import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/app_dependencies.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/features/setup/data_sources/trivia_tables.dart';
import 'package:quiz_arena/features/setup/repositories/trivia_repository_impl.dart';
import 'package:quiz_arena/features/setup/setup_providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('the app gets the real repository and Part 2 tables', (tester) async {
    final deps = AppDependencies(
      database: AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath),
    );
    late TriviaRepository trivia;

    await tester.pumpWidget(
      MultiProvider(
        providers: setupProviders(deps),
        child: Builder(builder: (context) {
          trivia = context.read<TriviaRepository>();
          return const SizedBox();
        }),
      ),
    );

    expect(trivia, isA<TriviaRepositoryImpl>(), reason: 'the fake is gone');
    expect(deps.database.tables, contains(triviaTables));
  });
}
