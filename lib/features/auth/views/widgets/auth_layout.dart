import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/spacing.dart';
import 'app_logo.dart';

/// The layout shared by the login, register and forgot-password screens.
///
/// - Phone (narrow): the logo on top and the form under it, scrolling together.
/// - Tablet or landscape ([wideBreakpoint] or wider): the logo on the left half and
///   the form on the right half, so the form isn't stretched across the screen.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, this.subtitle, required this.form});

  /// From this width on, the two-column layout is used.
  static const wideBreakpoint = 600.0;

  /// The form never gets wider than this, so fields stay easy to read.
  static const maxFormWidth = 420.0;

  final String title;
  final String? subtitle;
  final Widget form;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= wideBreakpoint;
          if (!wide) {
            return _Scrolling(
              child: Column(
                children: [
                  const AppLogo(iconSize: 48),
                  SizedBox(height: context.spacing.lg),
                  _FormColumn(title: title, subtitle: subtitle, form: form),
                ],
              ),
            );
          }
          return Row(
            children: [
              const Expanded(child: Center(child: AppLogo())),
              Expanded(
                child: _Scrolling(
                  child: _FormColumn(title: title, subtitle: subtitle, form: form),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Centres its child and lets it scroll when the keyboard or a short screen
/// leaves too little room.
class _Scrolling extends StatelessWidget {
  const _Scrolling({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(context.spacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AuthLayout.maxFormWidth),
          child: child,
        ),
      ),
    );
  }
}

class _FormColumn extends StatelessWidget {
  const _FormColumn({required this.title, required this.subtitle, required this.form});

  final String title;
  final String? subtitle;
  final Widget form;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: text.headlineSmall, textAlign: TextAlign.center),
        if (subtitle != null) ...[
          SizedBox(height: context.spacing.sm),
          Text(
            subtitle!,
            style: text.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        SizedBox(height: context.spacing.lg),
        form,
      ],
    );
  }
}
