import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/spacing.dart';
import '../view_models/auth_view_model.dart';
import 'widgets/app_logo.dart';

/// Screen 1: the logo with a loading animation while the app finds out whether the
/// player is still signed in. Then it goes to Home, or to Login. Owner: Part 1.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.minimumDuration = const Duration(milliseconds: 1500)});

  /// The logo stays at least this long, so the screen doesn't just flash by.
  final Duration minimumDuration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  // The logo gently grows and shrinks while loading.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Animation<double> _scale = Tween<double>(begin: 0.9, end: 1.05)
      .animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    _goToFirstScreen();
  }

  /// Waits for both the saved session and the minimum time, then navigates.
  Future<void> _goToFirstScreen() async {
    final auth = context.read<AuthViewModel>();
    final (signedIn, _) = await (
      auth.restoreSession(),
      Future<void>.delayed(widget.minimumDuration),
    ).wait;
    if (!mounted) return;
    context.go(signedIn ? Routes.home : Routes.login);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(scale: _scale, child: const AppLogo()),
            SizedBox(height: context.spacing.xl),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
