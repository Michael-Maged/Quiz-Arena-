import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/voice/voice_command_button.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';

/// "Hears" what the test sets, and records what was spoken.
class _Voice implements VoiceService {
  Completer<String?>? pending;
  String? heard;
  int listens = 0;
  final spoken = <String>[];

  @override
  Future<String?> listen() {
    listens++;
    final completer = pending;
    return completer != null ? completer.future : Future.value(heard);
  }

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async {}

  @override
  int? parseAnswer(String spoken, List<String> options) => null;
}

Future<void> _pump(WidgetTester tester, _Voice voice, {VoiceSettings? settings}) async {
  Widget page(String text) => Scaffold(
        appBar: AppBar(title: Text(text), actions: const [VoiceCommandButton()]),
      );
  final router = GoRouter(
    initialLocation: Routes.home,
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => page('HOME')),
      GoRoute(
        path: Routes.arena,
        builder: (_, state) => page('ARENA ${state.uri.queryParameters['tab']}'),
      ),
      GoRoute(
        path: Routes.setup,
        builder: (_, state) => page('SETUP ${state.uri.queryParameters['mode']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<VoiceService>.value(value: voice),
        Provider<VoiceSettings>.value(value: settings ?? VoiceSettings()),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapMic(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Voice command'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('"open the leaderboard please" opens the leaderboard', (tester) async {
    final voice = _Voice()..heard = 'open the leaderboard please';
    await _pump(tester, voice);

    await _tapMic(tester);

    expect(find.text('ARENA leaderboard'), findsOneWidget);
    expect(voice.spoken, ['Opening Leaderboard']);
  });

  testWidgets('"start solo game" opens the solo setup', (tester) async {
    await _pump(tester, _Voice()..heard = 'start solo game');
    await _tapMic(tester);
    expect(find.text('SETUP solo'), findsOneWidget);
  });

  testWidgets('shows the listening state until something is heard', (tester) async {
    final voice = _Voice()..pending = Completer<String?>();
    await _pump(tester, voice);

    await tester.tap(find.byTooltip('Voice command'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500)); // snack bar slides in

    expect(find.byTooltip('Listening…'), findsOneWidget);
    expect(find.textContaining('Listening…'), findsOneWidget);

    voice.pending!.complete('go home');
    await tester.pumpAndSettle();

    expect(find.byTooltip('Voice command'), findsOneWidget);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('an unknown phrase is explained with an example', (tester) async {
    await _pump(tester, _Voice()..heard = 'bananas');

    await _tapMic(tester);

    expect(find.textContaining('"bananas" is not a command'), findsOneWidget);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('hearing nothing asks to try again', (tester) async {
    await _pump(tester, _Voice());

    await _tapMic(tester);

    expect(find.textContaining("Didn't catch that"), findsOneWidget);
  });

  testWidgets('with voice off it explains and does not listen', (tester) async {
    final voice = _Voice()..heard = 'open leaderboard';
    final settings = VoiceSettings();
    await settings.setEnabled(false);
    await _pump(tester, voice, settings: settings);

    await _tapMic(tester);

    expect(find.textContaining('Voice is off'), findsOneWidget);
    expect(voice.listens, 0);
    expect(find.text('HOME'), findsOneWidget);
  });
}
