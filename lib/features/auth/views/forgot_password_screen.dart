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

/// Forgot password: sends Firebase's password reset email. Owner: Part 1.
///
/// Firebase doesn't tell apps whether an email has an account (so nobody can find
/// out who is registered), so the confirmation is worded for both cases.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  /// `true` after the email was sent: the form is replaced by a confirmation.
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AuthViewModel>().clearError();
    });
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await context.read<AuthViewModel>().sendPasswordReset(_email.text);
    if (ok && mounted) setState(() => _sent = true);
  }

  void _backToLogin() => context.canPop() ? context.pop() : context.go(Routes.login);

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    final busy = vm.isLoading;

    return Scaffold(
      appBar: const BackToLoginBar(),
      body: AuthLayout(
        title: _sent ? 'Check your inbox' : 'Reset your password',
        subtitle: _sent
            ? 'If an account exists for ${_email.text.trim()}, a reset link is on its way.'
            : 'Enter your email and we will send you a link to choose a new password',
        form: _sent
            ? FilledButton(onPressed: _backToLogin, child: const Text('Back to login'))
            : Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthErrorText(vm.error),
                    TextFormField(
                      controller: _email,
                      enabled: !busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.send,
                      onFieldSubmitted: (_) => _send(),
                      validator: AuthValidators.email,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    SizedBox(height: context.spacing.lg),
                    FilledButton(
                      onPressed: busy ? null : _send,
                      child: busy
                          ? SizedBox.square(
                              dimension: context.spacing.md,
                              child: const CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Send reset link'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
