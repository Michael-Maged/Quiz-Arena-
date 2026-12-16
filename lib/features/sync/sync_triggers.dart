import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';

/// Calls [onOnline] whenever the device goes from no connection to a connection.
///
/// `connectivity_plus` only says "wifi/mobile is on", not that the internet works,
/// so a sync started here may still fail; the item stays queued.
class ConnectivityWatcher {
  ConnectivityWatcher({
    required Stream<List<ConnectivityResult>> changes,
    required void Function() onOnline,
  }) {
    _subscription = changes.listen(
      (results) {
        final online = results.any((r) => r != ConnectivityResult.none);
        if (online && !_wasOnline) onOnline();
        _wasOnline = online;
      },
      onError: (Object _) {}, // no connectivity info → rely on the other triggers
    );
  }

  late final StreamSubscription<List<ConnectivityResult>> _subscription;
  bool _wasOnline = false;

  Future<void> dispose() => _subscription.cancel();
}

/// Starts a sync when the app starts, when it comes back to the foreground and
/// when the connection comes back. Submitting a score or challenge result also starts one.
class SyncTriggers {
  SyncTriggers({
    required void Function() sync,
    Stream<List<ConnectivityResult>>? connectivityChanges,
  }) {
    // App start. Run just after the current build, not during it.
    Future.microtask(sync);
    _lifecycle = AppLifecycleListener(onResume: sync);
    if (connectivityChanges != null) {
      _connectivity = ConnectivityWatcher(changes: connectivityChanges, onOnline: sync);
    }
  }

  late final AppLifecycleListener _lifecycle;
  ConnectivityWatcher? _connectivity;

  void dispose() {
    _lifecycle.dispose();
    _connectivity?.dispose();
  }
}
