import 'package:flutter/foundation.dart';

import '../contracts/notification_service.dart';

/// Prints notifications instead of showing them. Replaced by Part 5's real version.
class FakeNotificationService implements NotificationService {
  @override
  Future<void> init() async {}

  @override
  Future<bool?> requestPermission() async => true;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String route,
  }) async =>
      debugPrint('[FakeNotification] #$id $title – $body → $route');

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required String route,
    required DateTime at,
    bool repeatDaily = false,
  }) async =>
      debugPrint('[FakeNotification] scheduled #$id at $at (daily: $repeatDaily) → $route');

  @override
  Future<void> cancel(int id) async {}
}
