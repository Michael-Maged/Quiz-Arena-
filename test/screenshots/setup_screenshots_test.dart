/// Renders the Game Setup screenshots for the Milestone 1 report into
/// `docs/screenshots/`. Skipped in a normal `flutter test` run. To make them:
///
/// ```
/// flutter test --update-goldens --dart-define=SCREENSHOTS=true test/screenshots/setup_screenshots_test.dart
/// ```
///
/// The real `SetupScreen` is drawn with the Roboto and Material Icons fonts that
/// come with the Flutter SDK, in logical pixels (no status bar).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/core/fakes/fake_voice_service.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/setup/view_models/setup_view_model.dart';
import 'package:quiz_arena/features/setup/views/setup_screen.dart';

const _render = bool.fromEnvironment('SCREENSHOTS');

/// The same logical sizes as the emulators used for the other screenshots.
const _phone = Size(411, 914); // 1080×2400 at 2.625
const _tablet = Size(800, 1280); // 1600×2560 at density 320
const _tabletLandscape = Size(1280, 800);

/// `<flutter>/bin/cache/artifacts/material_fonts`, found from `FLUTTER_ROOT` or from
/// the test runner's own path (it lives inside `<flutter>/bin/cache`).
Directory _materialFonts() {
  final candidates = [
    if (Platform.environment['FLUTTER_ROOT'] case final root?) Directory(root),
    for (var dir = File(Platform.resolvedExecutable).parent;
        dir.path != dir.parent.path;
        dir = dir.parent)
      dir,
  ];
  for (final root in candidates) {
    final fonts = Directory('${root.path}/bin/cache/artifacts/material_fonts');
    if (fonts.existsSync()) return fonts;
  }
  throw StateError('Material fonts not found: set FLUTTER_ROOT to your Flutter SDK folder');
}

Future<void> _loadFonts() async {
  final dir = _materialFonts();
  final files = dir.listSync().whereType<File>();
  Future<ByteData> bytes(File f) async => ByteData.sublistView(await f.readAsBytes());

  final roboto = FontLoader('Roboto');
  for (final f in files.where((f) => f.uri.pathSegments.last.startsWith('Roboto-'))) {
    roboto.addFont(bytes(f));
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(bytes(files.firstWhere(
      (f) => f.uri.pathSegments.last.startsWith('MaterialIcons-'),
    )));
  await Future.wait([roboto.load(), icons.load()]);
}

/// Draws Setup with [prepare] applied, and saves it as `docs/screenshots/<name>.png`.
Future<void> _shoot(
  WidgetTester tester, {
  required String name,
  required Size size,
  required ThemeData theme,
  required void Function(SetupViewModel vm) prepare,
  String query = '',
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  final vm = SetupViewModel(trivia: FakeTriviaRepository(), auth: FakeAuthRepository());
  addTearDown(vm.dispose);
  final router = GoRouter(
    initialLocation: '${Routes.setup}$query',
    routes: [
      GoRoute(
        path: Routes.setup,
        builder: (_, state) => SetupScreen(
          mode: SetupScreen.modeFromQuery(state.uri.queryParameters['mode']),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SetupViewModel>.value(value: vm),
        Provider<VoiceService>.value(value: FakeVoiceService()),
        Provider<VoiceSettings>.value(value: VoiceSettings()),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: theme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle(); // categories loaded
  prepare(vm);
  await tester.pumpAndSettle();

  await expectLater(
    find.byType(SetupScreen),
    matchesGoldenFile('../../docs/screenshots/$name.png'),
  );
}

/// Solo: Science & Nature, medium, 15 questions.
void _solo(SetupViewModel vm) => vm
  ..selectCategory(17)
  ..setDifficulty(DifficultyOption.medium)
  ..setQuestionCount(15);

/// Pass-and-play: Geography, any difficulty, 20 questions, 3 players.
void _pass(SetupViewModel vm) {
  vm
    ..selectCategory(22)
    ..setQuestionCount(20)
    ..addPlayer();
  final [first, second, third] = vm.players;
  vm
    ..setPlayerName(first.id, 'Maya')
    ..setPlayerName(second.id, 'Omar')
    ..setPlayerName(third.id, 'Lina');
}

void main() {
  setUpAll(() async {
    if (_render) await _loadFonts();
  });

  final themes = {'light': AppTheme.light, 'dark': AppTheme.dark};

  for (final MapEntry(key: themeName, value: theme) in themes.entries) {
    testWidgets('phone $themeName, solo', skip: !_render, (tester) async {
      await _shoot(
        tester,
        name: 'phone-$themeName-09-setup',
        size: _phone,
        theme: theme,
        prepare: _solo,
      );
    });

    testWidgets('phone $themeName, pass-and-play', skip: !_render, (tester) async {
      await _shoot(
        tester,
        name: 'phone-$themeName-09b-setup-pass-and-play',
        size: _phone,
        theme: theme,
        query: '?mode=pass',
        prepare: _pass,
      );
    });

    testWidgets('tablet $themeName, pass-and-play', skip: !_render, (tester) async {
      await _shoot(
        tester,
        name: 'tablet-$themeName-09-setup',
        size: _tablet,
        theme: theme,
        query: '?mode=pass',
        prepare: _pass,
      );
    });

    testWidgets('tablet landscape $themeName, solo', skip: !_render, (tester) async {
      await _shoot(
        tester,
        name: 'tablet-landscape-$themeName-09-setup',
        size: _tabletLandscape,
        theme: theme,
        prepare: _solo,
      );
    });
  }
}
