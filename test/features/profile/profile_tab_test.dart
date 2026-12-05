import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/core/theme/theme_view_model.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/profile/repositories/profile_repository.dart';
import 'package:quiz_arena/features/profile/view_models/profile_view_model.dart';
import 'package:quiz_arena/features/profile/views/profile_tab.dart';

/// Keeps avatars in memory, so the tab needs no database in widget tests.
class _MemoryProfileRepository implements ProfileRepository {
  final avatars = <String, String>{};

  @override
  Future<String?> avatar(String uid) async => avatars[uid];

  @override
  Future<void> setAvatar(PlayerProfile player, String avatar) async =>
      avatars[player.uid] = avatar;
}

const _guest = PlayerProfile(uid: 'g', nickname: 'Guest_g', isGuest: true);

class _Harness {
  _Harness(PlayerProfile player) : auth = FakeAuthRepository(signedInAs: player);

  final FakeAuthRepository auth;
  final profile = _MemoryProfileRepository();
  final theme = ThemeViewModel();
  final voice = VoiceSettings();
}

Future<_Harness> _pump(
  WidgetTester tester, {
  PlayerProfile player = FakeAuthRepository.defaultPlayer,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 1000);
  addTearDown(tester.view.reset);

  final h = _Harness(player);
  await h.theme.setMode(themeMode);
  final router = GoRouter(
    initialLocation: Routes.arena,
    routes: [
      GoRoute(path: Routes.arena, builder: (_, _) => const Scaffold(body: ProfileTab())),
      GoRoute(path: Routes.login, builder: (_, _) => const Scaffold(body: Text('LOGIN'))),
      GoRoute(path: Routes.register, builder: (_, _) => const Scaffold(body: Text('REGISTER'))),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: h.theme),
        ChangeNotifierProvider(
          create: (_) => ProfileViewModel(auth: h.auth, profile: h.profile, voice: h.voice),
        ),
      ],
      // Like the real app: the theme follows ThemeViewModel.
      child: Consumer<ThemeViewModel>(
        builder: (_, theme, _) => MaterialApp.router(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: theme.mode,
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(ProfileTab))).brightness;

void main() {
  group('who the player is', () {
    testWidgets('a member sees their nickname and no account link', (tester) async {
      await _pump(tester);

      expect(find.text('Tester'), findsOneWidget);
      expect(find.text('Member'), findsOneWidget);
      expect(find.text('Create an account to keep your name'), findsNothing);
    });

    testWidgets('a guest sees "Guest" and can go to register', (tester) async {
      await _pump(tester, player: _guest);

      expect(find.text('Guest'), findsOneWidget);
      await _tap(tester, find.text('Create an account to keep your name'));
      expect(find.text('REGISTER'), findsOneWidget);
    });
  });

  testWidgets('picking an avatar selects and saves it', (tester) async {
    final h = await _pump(tester);

    await _tap(tester, find.byTooltip('Avatar rocket'));

    expect(h.profile.avatars['fake-uid'], 'rocket');
    final button = tester.widget<IconButton>(
      find.ancestor(of: find.byIcon(Icons.rocket_launch).last, matching: find.byType(IconButton)),
    );
    expect(button.isSelected, isTrue);
  });

  group('theme', () {
    testWidgets('choosing Dark switches the app to the dark theme', (tester) async {
      final h = await _pump(tester);
      expect(_brightness(tester), Brightness.light);

      await _tap(tester, find.text('Dark'));

      expect(h.theme.mode, ThemeMode.dark);
      expect(_brightness(tester), Brightness.dark);
    });

    testWidgets('the current choice is shown as selected', (tester) async {
      await _pump(tester, themeMode: ThemeMode.dark);

      final segmented =
          tester.widget<SegmentedButton<ThemeMode>>(find.byType(SegmentedButton<ThemeMode>));
      expect(segmented.selected, {ThemeMode.dark});
    });
  });

  group('voice', () {
    testWidgets('turning voice off saves it and disables the speech rate', (tester) async {
      final h = await _pump(tester);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNotNull);

      await _tap(tester, find.byType(Switch));

      expect(h.voice.enabled, isFalse);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    });

    testWidgets('moving the slider changes the speech rate', (tester) async {
      final h = await _pump(tester);
      final slider = find.byType(Slider);
      await tester.ensureVisible(slider);

      // Tap near the right end of the slider: a fast rate.
      final box = tester.getRect(slider);
      await tester.tapAt(Offset(box.right - 20, box.center.dy));
      await tester.pumpAndSettle();

      expect(h.voice.rate, greaterThan(VoiceSettings.defaultRate));
    });
  });

  group('log out', () {
    testWidgets('confirming signs out and opens Login', (tester) async {
      final h = await _pump(tester);

      await _tap(tester, find.widgetWithText(OutlinedButton, 'Log out'));
      expect(find.text('Log out?'), findsOneWidget);
      await _tap(tester, find.widgetWithText(FilledButton, 'Log out'));

      expect(h.auth.currentPlayer, isNull);
      expect(find.text('LOGIN'), findsOneWidget);
    });

    testWidgets('cancelling keeps the player signed in', (tester) async {
      final h = await _pump(tester);

      await _tap(tester, find.widgetWithText(OutlinedButton, 'Log out'));
      await _tap(tester, find.text('Cancel'));

      expect(h.auth.currentPlayer, isNotNull);
      expect(find.byType(ProfileTab), findsOneWidget);
    });
  });

  testWidgets('renders in the dark theme', (tester) async {
    await _pump(tester, themeMode: ThemeMode.dark);
    expect(_brightness(tester), Brightness.dark);
  });
}
