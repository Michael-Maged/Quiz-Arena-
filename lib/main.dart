import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' show databaseFactory;

import 'app/app.dart';
import 'app/app_dependencies.dart';
import 'app/providers.dart';
import 'core/database/app_database.dart';
import 'core/database/db_key_store.dart';
import 'core/notifications/notification_service.dart';
import 'firebase_options.dart';

/// Only wires things together. Each part's code lives in its own folder.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The database file is encrypted with SQLCipher. The key is created on first launch
  // and kept in secure storage (Android Keystore). If you ran an older build that made
  // an unencrypted database, uninstall the app once so it is recreated encrypted.
  final keyStore = DbKeyStore(const SecureStorageSecretStore());
  final database = AppDatabase(
    databaseFactory: databaseFactory,
    path: p.join(await databaseFactory.getDatabasesPath(), 'quiz_arena.db'),
    passwordProvider: keyStore.getOrCreateKey,
  );
  final notificationRuntime = NotificationRuntime();
  await notificationRuntime.init();
  final deps = AppDependencies(
    database: database,
    firebaseReady: await _initFirebase(),
    // Loaded before runApp, so the first frame already has the saved theme.
    preferences: await SharedPreferences.getInstance(),
    notificationRuntime: notificationRuntime,
  );

  runApp(QuizArenaApp(providers: buildProviders(deps)));
}

/// Starts Firebase. Returns `false` until the project is configured with
/// `flutterfire configure` (see docs/shared-setup.md); the app then runs on fakes.
Future<bool> _initFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    return true;
  } catch (e) {
    debugPrint('Firebase is not configured yet, using fakes: $e');
    return false;
  }
}
