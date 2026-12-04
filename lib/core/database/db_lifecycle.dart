import 'package:flutter/widgets.dart';

import 'app_database.dart';

/// Closes the database when the app is no longer in use, so the decrypted
/// database is only open while the player is actually using the app.
///
/// - paused (app in the background) or detached → close (waits for running queries);
/// - back in the app → the next query opens it again with the key.
class DatabaseLifecycleGuard {
  DatabaseLifecycleGuard(this._database) {
    _listener = AppLifecycleListener(onPause: _lock, onDetach: _lock);
  }

  final AppDatabase _database;
  late final AppLifecycleListener _listener;

  void _lock() => _database.close();

  void dispose() => _listener.dispose();
}
