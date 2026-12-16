import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../contracts/notification_service.dart' as contract;
import 'notification_router.dart';

export '../contracts/notification_service.dart';

class LocalNotificationService implements contract.NotificationService {
  LocalNotificationService({
    required this.router,
    FlutterLocalNotificationsPlugin? plugin,
    Future<void> Function()? configureTimeZone,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _configureTimeZone = configureTimeZone ?? _configureLocalTimeZone;

  static const _channelId = 'quiz_arena_notifications';
  static const _channelName = 'Quiz Arena';

  final NotificationRouter router;
  final FlutterLocalNotificationsPlugin _plugin;
  final Future<void> Function() _configureTimeZone;
  Future<void>? _initialization;

  @override
  Future<void> init() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    await _configureTimeZone();
    final initialized = await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) {
        router.dispatch(response.payload);
      },
    );
    if (initialized != true) {
      throw StateError('Local notifications failed to initialize.');
    }

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(_channelId, _channelName),
        );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      router.dispatch(launchDetails?.notificationResponse?.payload);
    }
  }

  Future<bool?> requestPermission() async {
    await init();
    if (kIsWeb) return null;

    if (defaultTargetPlatform == TargetPlatform.android) {
      return _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    }
    return null;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String route,
  }) async {
    await init();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _notificationDetails,
      payload: route,
    );
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required String route,
    required DateTime at,
    bool repeatDaily = false,
  }) async {
    await init();
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: timezone.TZDateTime.from(at, timezone.local),
      notificationDetails: _notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: repeatDaily ? DateTimeComponents.time : null,
      payload: route,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id: id);
  }

  static const _notificationDetails = NotificationDetails(
    android: AndroidNotificationDetails(_channelId, _channelName),
  );

  static Future<void> _configureLocalTimeZone() async {
    timezone_data.initializeTimeZones();
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows) {
      return;
    }
    final localTimeZone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimeZone.identifier));
  }
}

class NotificationRuntime {
  factory NotificationRuntime() {
    final router = NotificationRouter();
    return NotificationRuntime._(
      router,
      LocalNotificationService(router: router),
    );
  }

  const NotificationRuntime._(this.router, this.service);

  final NotificationRouter router;
  final LocalNotificationService service;

  Future<void> init() => service.init();
}
