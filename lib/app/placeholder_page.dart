import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import 'routes.dart';

/// Temporary page for a route whose real screen isn't built yet.
/// Each part replaces its placeholders in `app/router.dart` with its real screens.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.title, required this.owner});

  final String title;
  final String owner;

  static const _links = {
    'Home': Routes.home,
    'Login': Routes.login,
    'Game Setup': Routes.setup,
    'Arena': Routes.arena,
    'Question Packs': Routes.packs,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: EdgeInsets.all(context.spacing.md),
        children: [
          Text('$title – built by $owner', style: text.titleMedium),
          SizedBox(height: context.spacing.md),
          for (final entry in _links.entries)
            ListTile(
              title: Text(entry.key),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go(entry.value),
            ),
        ],
      ),
    );
  }
}
