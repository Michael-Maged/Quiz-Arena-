import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/spacing.dart';
import '../auth_validators.dart';
import '../view_models/auth_view_model.dart';
import 'widgets/auth_error_text.dart';
import 'widgets/auth_layout.dart';
import 'widgets/password_field.dart';

/// Login: email and password, "Forgot password?", "Create an account" and
/// "Play as guest". Owner: Part 1.
///
/// The text controllers live in this [State], not in `build`, so the typed text
/// survives rotation and the switch between the phone and tablet layouts.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    // After the first frame: clearing notifies listeners, which can't happen mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthViewModel>().clearError();
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await context.read<AuthViewModel>().signIn(
          email: _email.text,
          password: _password.text,
        );
    if (ok && mounted) context.go(Routes.home);
  }

  Future<void> _playAsGuest() async {
    final ok = await context.read<AuthViewModel>().signInAsGuest();
    if (ok && mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    final busy = vm.isLoading;
    final gap = SizedBox(height: context.spacing.md);

    return Scaffold(
      body: AuthLayout(
        title: 'Welcome back',
        subtitle: 'Log in to keep your streak and climb the leaderboards',
        form: Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthErrorText(vm.error),
                TextFormField(
                  controller: _email,
                  enabled: !busy,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  validator: AuthValidators.email,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                gap,
                PasswordField(
                  controller: _password,
                  enabled: !busy,
                  // Login only checks that something was typed; Firebase checks the rest.
                  validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                  onSubmitted: _logIn,
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: busy ? null : () => context.push(Routes.forgotPassword),
                    child: const Text('Forgot password?'),
                  ),
                ),
                gap,
                FilledButton(
                  onPressed: busy ? null : _logIn,
                  child: busy
                      ? SizedBox.square(
                          dimension: context.spacing.md,
                          child: const CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Log in'),
                ),
                gap,
                OutlinedButton(
                  onPressed: busy ? null : () => context.push(Routes.register),
                  child: const Text('Create an account'),
                ),
                gap,
                TextButton.icon(
                  onPressed: busy ? null : _playAsGuest,
                  icon: const Icon(Icons.person_outline),
                  label: const Text('Play as guest'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
