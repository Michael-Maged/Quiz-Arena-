import '../core/database/app_database.dart';

/// Things created once in `main()` that the parts' provider files may need.
class AppDependencies {
  const AppDependencies({required this.database, this.firebaseReady = false});

  /// The one local database. Parts register their tables on it in their provider file.
  final AppDatabase database;

  /// `false` until `flutterfire configure` has been run (Part 1). While it is `false`,
  /// parts keep using their fakes instead of Firebase.
  final bool firebaseReady;
}
