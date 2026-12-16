/// Local notifications. Owner: Part 5. Used by Part 1 (daily and streak reminders).
///
/// [route] is where tapping the notification goes, for example `/arena?tab=challenges`.
abstract interface class NotificationService {
  Future<void> init();

  Future<bool?> requestPermission();

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String route,
  });

  /// Shows the notification at [at]; with [repeatDaily] it repeats every day at that time.
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required String route,
    required DateTime at,
    bool repeatDaily = false,
  });

  Future<void> cancel(int id);
}

abstract final class NotificationIds {
  static const dailyReminder = 1001;
  static const streakReminder = 1002;
}
