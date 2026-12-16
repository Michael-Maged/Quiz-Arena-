import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_view_model.dart';
import '../core/notifications/notification_service.dart';
import 'router.dart';
import 'routes.dart';

/// The root widget: providers, themes and the router.
class QuizArenaApp extends StatefulWidget {
  const QuizArenaApp({
    super.key,
    required this.providers,
    // The splash decides where to go: Home when signed in, Login otherwise.
    this.initialLocation = Routes.splash,
  });

  final List<SingleChildWidget> providers;
  final String initialLocation;

  @override
  State<QuizArenaApp> createState() => _QuizArenaAppState();
}

class _QuizArenaAppState extends State<QuizArenaApp> {
  // Created once, so hot reload and rebuilds keep the current page.
  late final GoRouter _router = buildRouter(
    initialLocation: widget.initialLocation,
  );
  NotificationRuntime? _notificationRuntime;

  @override
  void dispose() {
    _notificationRuntime?.router.detach(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: widget.providers,
      child: Builder(
        builder: (context) {
          _attachNotificationRoutes(context);
          // Rebuilds only the MaterialApp when the player changes the theme.
          return Consumer<ThemeViewModel>(
            builder: (_, theme, _) => MaterialApp.router(
              title: 'Quiz Arena',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: theme.mode,
              routerConfig: _router,
            ),
          );
        },
      ),
    );
  }

  void _attachNotificationRoutes(BuildContext context) {
    final runtime = context.read<NotificationRuntime?>();
    if (runtime == null || identical(runtime, _notificationRuntime)) return;

    _notificationRuntime?.router.detach(this);
    _notificationRuntime = runtime;
    runtime.router.attach(this, _navigateFromNotification);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(runtime, _notificationRuntime)) {
        runtime.router.flushPending();
      }
    });
  }

  void _navigateFromNotification(String route) {
    _router.go(route);
  }
}
