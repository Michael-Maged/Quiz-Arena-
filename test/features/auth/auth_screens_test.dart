import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/app/routes.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/theme/app_theme.dart';
import 'package:quiz_arena/features/auth/auth_exception.dart';
import 'package:quiz_arena/features/auth/view_models/auth_view_model.dart';
import 'package:quiz_arena/features/auth/views/forgot_password_screen.dart';
import 'package:quiz_arena/features/auth/views/login_screen.dart';
import 'package:quiz_arena/features/auth/views/register_screen.dart';
import 'package:quiz_arena/features/auth/views/splash_screen.dart';
import 'package:quiz_arena/features/auth/views/widgets/app_logo.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const _ali = PlayerProfile(uid: 'u1', nickname: 'Ali');

/// A phone in portrait.
const _phone = Size(400, 800);

/// A phone in landscape (wide enough for the two-column layout).
const _landscape = Size(800, 400);

/// Pumps the auth screens with [repository], starting at [start].
Future<void> _pump(
  WidgetTester tester,
  AuthRepository repository, {
  String start = Routes.login,
  Size size = _phone,
  ThemeData? theme,
}) async {
  _setSize(tester, size);
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, _) => const SplashScreen(minimumDuration: Duration(milliseconds: 100)),
      ),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: Routes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: Routes.home, builder: (_, _) => const Scaffold(body: Text('HOME'))),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthViewModel(repository: repository),
      child: MaterialApp.router(theme: theme ?? AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
}

void main() {
  late _MockAuthRepository repository;

  setUp(() => repository = _MockAuthRepository());

  group('Splash', () {
    testWidgets('goes to Home when a player is signed in', (tester) async {
      await _pump(tester, FakeAuthRepository(), start: Routes.splash);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('goes to Login when nobody is signed in', (tester) async {
      await _pump(tester, FakeAuthRepository(signedInAs: null), start: Routes.splash);
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('shows the logo and a loading indicator first', (tester) async {
      _setSize(tester, _phone);
      final router = GoRouter(
        initialLocation: Routes.splash,
        routes: [
          GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
          GoRoute(path: Routes.home, builder: (_, _) => const Text('HOME')),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(repository: FakeAuthRepository()),
          child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(AppLogo), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle(); // let it navigate, so no timer is left running
    });
  });

  group('Login', () {
    testWidgets('empty fields show errors and nothing is sent', (tester) async {
      await _pump(tester, repository);

      await _tapButton(tester, 'Log in');

      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      verifyNever(() => repository.signIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ));
    });

    testWidgets('valid input calls signIn and opens Home', (tester) async {
      when(() => repository.signIn(email: 'ali@example.com', password: 'secret1'))
          .thenAnswer((_) async => _ali);
      await _pump(tester, repository);

      await _type(tester, 'Email', 'ali@example.com');
      await _type(tester, 'Password', 'secret1');
      await _tapButton(tester, 'Log in');

      verify(() => repository.signIn(email: 'ali@example.com', password: 'secret1')).called(1);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('a wrong password shows the message and stays on Login', (tester) async {
      when(() => repository.signIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          )).thenThrow(const AuthException('Wrong email or password'));
      await _pump(tester, repository);

      await _type(tester, 'Email', 'ali@example.com');
      await _type(tester, 'Password', 'nope00');
      await _tapButton(tester, 'Log in');

      expect(find.text('Wrong email or password'), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('Play as guest opens Home', (tester) async {
      when(() => repository.signInAsGuest()).thenAnswer(
        (_) async => const PlayerProfile(uid: 'g', nickname: 'Guest_g', isGuest: true),
      );
      await _pump(tester, repository);

      await _tapButton(tester, 'Play as guest');

      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('the links open Register and Forgot password', (tester) async {
      await _pump(tester, repository);

      await _tapButton(tester, 'Create an account');
      expect(find.text('Create your account'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await _tapButton(tester, 'Forgot password?');
      expect(find.text('Reset your password'), findsOneWidget);
    });

    testWidgets('typed text survives rotation', (tester) async {
      await _pump(tester, repository);
      await _type(tester, 'Email', 'ali@example.com');

      _setSize(tester, _landscape);
      await tester.pumpAndSettle();

      expect(find.text('ali@example.com'), findsOneWidget);
    });

    testWidgets('landscape puts the logo beside the form', (tester) async {
      await _pump(tester, repository, size: _landscape);

      final logo = tester.getCenter(find.byType(AppLogo));
      final title = tester.getCenter(find.text('Welcome back'));
      expect(logo.dx, lessThan(title.dx));
    });

    testWidgets('portrait puts the logo above the form', (tester) async {
      await _pump(tester, repository);

      final logo = tester.getCenter(find.byType(AppLogo));
      final title = tester.getCenter(find.text('Welcome back'));
      expect(logo.dy, lessThan(title.dy));
    });

    testWidgets('renders in the dark theme', (tester) async {
      await _pump(tester, repository, theme: AppTheme.dark);

      final context = tester.element(find.text('Welcome back'));
      expect(Theme.of(context).brightness, Brightness.dark);
    });
  });

  group('Register', () {
    testWidgets('checks nickname and password confirmation', (tester) async {
      await _pump(tester, repository, start: Routes.register);

      await _type(tester, 'Email', 'ali@example.com');
      await _type(tester, 'Nickname', 'Al');
      await _type(tester, 'Password', 'secret1');
      await _type(tester, 'Confirm password', 'secret2');
      await _tapButton(tester, 'Create account');

      expect(find.text('Nickname must be 3–15 characters'), findsOneWidget);
      expect(find.text('Passwords do not match'), findsOneWidget);
      verifyNever(() => repository.register(
            email: any(named: 'email'),
            password: any(named: 'password'),
            nickname: any(named: 'nickname'),
          ));
    });

    testWidgets('a taken nickname is shown', (tester) async {
      when(() => repository.register(
            email: any(named: 'email'),
            password: any(named: 'password'),
            nickname: any(named: 'nickname'),
          )).thenThrow(AuthException.nicknameTaken);
      await _pump(tester, repository, start: Routes.register);

      await _type(tester, 'Email', 'ali@example.com');
      await _type(tester, 'Nickname', 'Ali');
      await _type(tester, 'Password', 'secret1');
      await _type(tester, 'Confirm password', 'secret1');
      await _tapButton(tester, 'Create account');

      expect(find.text('This nickname is taken'), findsOneWidget);
    });

    testWidgets('a valid form registers and opens Home', (tester) async {
      when(() => repository.register(
            email: 'ali@example.com',
            password: 'secret1',
            nickname: 'Ali',
          )).thenAnswer((_) async => _ali);
      await _pump(tester, repository, start: Routes.register);

      await _type(tester, 'Email', 'ali@example.com');
      await _type(tester, 'Nickname', 'Ali');
      await _type(tester, 'Password', 'secret1');
      await _type(tester, 'Confirm password', 'secret1');
      await _tapButton(tester, 'Create account');

      expect(find.text('HOME'), findsOneWidget);
    });
  });

  group('Forgot password', () {
    testWidgets('sends the email and shows the confirmation', (tester) async {
      when(() => repository.sendPasswordReset('ali@example.com')).thenAnswer((_) async {});
      await _pump(tester, repository, start: Routes.forgotPassword);

      await _type(tester, 'Email', 'ali@example.com');
      await _tapButton(tester, 'Send reset link');

      verify(() => repository.sendPasswordReset('ali@example.com')).called(1);
      expect(find.text('Check your inbox'), findsOneWidget);
      expect(find.text('Back to login'), findsOneWidget);
    });

    testWidgets('an invalid email is refused before sending', (tester) async {
      await _pump(tester, repository, start: Routes.forgotPassword);

      await _type(tester, 'Email', 'not-an-email');
      await _tapButton(tester, 'Send reset link');

      expect(find.text('Enter a valid email'), findsOneWidget);
      verifyNever(() => repository.sendPasswordReset(any()));
    });
  });
}
