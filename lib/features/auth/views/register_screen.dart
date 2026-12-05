import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/spacing.dart';
import '../auth_validators.dart';
import '../view_models/auth_view_model.dart';
import 'widgets/auth_error_text.dart';
import 'widgets/auth_layout.dart';
import 'widgets/back_to_login_bar.dart';
import 'widgets/password_field.dart';

/// Register: email, nickname, password and confirm password. Owner: Part 1.
///
/// The form checks the format first (nickname 3–15 letters, digits or `_`, ...).
/// Whether the nickname is free is only known after the repository's Firestore
/// transaction, so "This nickname is taken" appears in the error box.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _nickname = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthViewModel>().clearError();
    });
  }

  @override
  void dispose() {
    for (final c in [_email, _nickname, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await context.read<AuthViewModel>().register(
          email: _email.text,
          password: _password.text,
          nickname: _nickname.text,
        );
    if (ok && mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    final busy = vm.isLoading;
    final gap = SizedBox(height: context.spacing.md);

    return Scaffold(
      appBar: const BackToLoginBar(),
      body: AuthLayout(
        title: 'Create your account',
        subtitle: 'Pick a nickname: it is how other players see you',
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
                TextFormField(
                  controller: _nickname,
                  enabled: !busy,
                  maxLength: AuthValidators.nicknameMax,
                  autofillHints: const [AutofillHints.nickname],
                  textInputAction: TextInputAction.next,
                  validator: AuthValidators.nickname,
                  decoration: const InputDecoration(
                    labelText: 'Nickname',
                    helperText: '3–15 letters, digits or _',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                gap,
                PasswordField(
                  controller: _password,
                  enabled: !busy,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  validator: AuthValidators.password,
                ),
                gap,
                PasswordField(
                  controller: _confirm,
                  label: 'Confirm password',
                  enabled: !busy,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (v) => AuthValidators.confirmPassword(v, _password.text),
                  onSubmitted: _register,
                ),
                SizedBox(height: context.spacing.lg),
                FilledButton(
                  onPressed: busy ? null : _register,
                  child: busy
                      ? SizedBox.square(
                          dimension: context.spacing.md,
                          child: const CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Create account'),
                ),
                gap,
                TextButton(
                  onPressed: busy
                      ? null
                      : () => context.canPop() ? context.pop() : context.go(Routes.login),
                  child: const Text('Already have an account? Log in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
