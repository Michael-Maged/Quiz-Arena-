import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes.dart';

/// A plain app bar with a back arrow for the register and forgot-password screens.
/// Goes back to the previous screen, or to Login when there is none (for example
/// after a hot restart on this route).
class BackToLoginBar extends StatelessWidget implements PreferredSizeWidget {
  const BackToLoginBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: BackButton(
        onPressed: () => context.canPop() ? context.pop() : context.go(Routes.login),
      ),
    );
  }
}
