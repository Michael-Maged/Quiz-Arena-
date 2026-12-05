import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/app.dart';
import 'package:quiz_arena/app/app_dependencies.dart';
import 'package:quiz_arena/app/providers.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/spacing.dart';
import 'package:quiz_arena/core/theme/theme_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-memory preferences, filled with [saved].
Future<SharedPreferences> _prefs([Map<String, Object> saved = const {}]) {
  SharedPreferences.setMockInitialValues(saved);
  return SharedPreferences.getInstance();
}

void main() {
  group('AppTheme', () {
    test('both themes are Material 3 with the right brightness', () {
      expect(AppTheme.light.useMaterial3, isTrue);
      expect(AppTheme.dark.useMaterial3, isTrue);
      expect(AppTheme.light.colorScheme.brightness, Brightness.light);
      expect(AppTheme.dark.colorScheme.brightness, Brightness.dark);
    });

    test('both themes carry the Spacing extension', () {
      expect(AppTheme.light.extension<Spacing>(), isNotNull);
      expect(AppTheme.dark.extension<Spacing>()?.md, 16);
    });
  });

  group('ThemeViewModel', () {
    test('uses the system theme when nothing is saved', () async {
      final vm = ThemeViewModel(preferences: await _prefs());
      expect(vm.mode, ThemeMode.system);
    });

    test('loads the saved choice', () async {
      final vm = ThemeViewModel(
        preferences: await _prefs({ThemeViewModel.prefsKey: 'dark'}),
      );
      expect(vm.mode, ThemeMode.dark);
    });

    test('falls back to system for an unknown saved value', () async {
      final vm = ThemeViewModel(
        preferences: await _prefs({ThemeViewModel.prefsKey: 'purple'}),
      );
      expect(vm.mode, ThemeMode.system);
    });

    test('setMode notifies, saves, and survives a restart', () async {
      final prefs = await _prefs();
      final vm = ThemeViewModel(preferences: prefs);
      var notified = 0;
      vm.addListener(() => notified++);

      await vm.setMode(ThemeMode.light);

      expect(vm.mode, ThemeMode.light);
      expect(notified, 1);
      expect(prefs.getString(ThemeViewModel.prefsKey), 'light');
      // A new view-model on the same preferences is like the next app launch.
      expect(ThemeViewModel(preferences: prefs).mode, ThemeMode.light);
    });

    test('choosing the current mode again does nothing', () async {
      final vm = ThemeViewModel(preferences: await _prefs());
      var notified = 0;
      vm.addListener(() => notified++);

      await vm.setMode(ThemeMode.system);

      expect(notified, 0);
    });

    test('works without preferences (choice is just not saved)', () async {
      final vm = ThemeViewModel();
      await vm.setMode(ThemeMode.dark);
      expect(vm.mode, ThemeMode.dark);
    });
  });

  group('app theme', () {
    setUpAll(sqfliteFfiInit);

    Future<void> pumpApp(WidgetTester tester, SharedPreferences prefs) async {
      final deps = AppDependencies(
        database: AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath),
        preferences: prefs,
      );
      await tester.pumpWidget(QuizArenaApp(providers: buildProviders(deps)));
      await tester.pumpAndSettle();
    }

    Brightness brightnessOf(WidgetTester tester) =>
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

    testWidgets('the first frame uses the saved dark theme', (tester) async {
      await pumpApp(tester, await _prefs({ThemeViewModel.prefsKey: 'dark'}));
      expect(brightnessOf(tester), Brightness.dark);
    });

    testWidgets('changing the theme rebuilds the app', (tester) async {
      await pumpApp(tester, await _prefs({ThemeViewModel.prefsKey: 'light'}));
      expect(brightnessOf(tester), Brightness.light);

      final context = tester.element(find.byType(Scaffold).first);
      await Provider.of<ThemeViewModel>(context, listen: false).setMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      expect(brightnessOf(tester), Brightness.dark);
    });
  });
}
