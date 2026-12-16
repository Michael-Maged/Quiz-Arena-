import 'package:flutter/foundation.dart';

class NotificationRouter {
  Object? _owner;
  void Function(String route)? _onRoute;
  String? _pendingRoute;

  void attach(Object owner, void Function(String route) onRoute) {
    _owner = owner;
    _onRoute = onRoute;
  }

  void detach(Object owner) {
    if (!identical(owner, _owner)) return;
    _owner = null;
    _onRoute = null;
  }

  void dispatch(String? route) {
    if (route == null || route.isEmpty) return;
    final uri = Uri.tryParse(route);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        !uri.path.startsWith('/') ||
        uri.path.startsWith('//')) {
      debugPrint('Ignoring invalid notification route: $route');
      return;
    }

    final onRoute = _onRoute;
    if (onRoute == null) {
      _pendingRoute = route;
    } else {
      onRoute(route);
    }
  }

  void flushPending() {
    final route = _pendingRoute;
    final onRoute = _onRoute;
    if (route == null || onRoute == null) return;
    _pendingRoute = null;
    onRoute(route);
  }
}
