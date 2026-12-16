import 'package:shared_preferences/shared_preferences.dart';

import '../core/database/app_database.dart';
import '../core/notifications/notification_service.dart';

/// Things created once in `main()` that the parts' provider files may need.
class AppDependencies {
  const AppDependencies({
    required this.database,
    this.firebaseReady = false,
    this.preferences,
    this.notificationRuntime,
  });

  /// The one local database. Parts register their tables on it in their provider file.
  final AppDatabase database;

  /// `false` until `flutterfire configure` has been run (Part 1). While it is `false`,
  /// parts keep using their fakes instead of Firebase.
  final bool firebaseReady;

  /// Small saved settings (theme choice, ...). Loaded before `runApp`, so they can be
  /// read synchronously. `null` in tests: settings then work but aren't saved.
  final SharedPreferences? preferences;

  /// Initialized by the mobile entry point; omitted in tests that don't use plugins.
  final NotificationRuntime? notificationRuntime;
}
