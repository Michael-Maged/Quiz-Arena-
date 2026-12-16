import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quiz_arena/core/notifications/notification_router.dart';
import 'package:quiz_arena/core/notifications/notification_service.dart';

class _MockFlutterLocalNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

void main() {
  late _MockFlutterLocalNotificationsPlugin plugin;
  late NotificationRouter router;
  late DidReceiveNotificationResponseCallback? onResponse;

  setUpAll(() {
    registerFallbackValue(const InitializationSettings());
  });

  setUp(() {
    plugin = _MockFlutterLocalNotificationsPlugin();
    router = NotificationRouter();
    onResponse = null;
    when(
      () => plugin.initialize(
        settings: any(named: 'settings'),
        onDidReceiveNotificationResponse: any(
          named: 'onDidReceiveNotificationResponse',
        ),
      ),
    ).thenAnswer((invocation) async {
      onResponse =
          invocation.namedArguments[#onDidReceiveNotificationResponse]
              as DidReceiveNotificationResponseCallback?;
      return true;
    });
    when(() => plugin.getNotificationAppLaunchDetails())
        .thenAnswer((_) async => const NotificationAppLaunchDetails(false));
  });

  test('routes notification tap payloads through the dispatcher', () async {
    final service = LocalNotificationService(
      router: router,
      plugin: plugin,
      configureTimeZone: () async {},
    );
    final received = <String>[];

    await service.init();
    onResponse!(
      const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: '/arena?tab=challenges',
      ),
    );
    router.attach(Object(), received.add);
    router.flushPending();

    expect(received, ['/arena?tab=challenges']);
  });

  test(
    'holds cold-start notification routes until router attachment',
    () async {
      when(() => plugin.getNotificationAppLaunchDetails()).thenAnswer(
        (_) async => const NotificationAppLaunchDetails(
          true,
          notificationResponse: NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotification,
            payload: '/challenge/abc',
          ),
        ),
      );
      final service = LocalNotificationService(
        router: router,
        plugin: plugin,
        configureTimeZone: () async {},
      );
      final received = <String>[];

      await service.init();
      router.attach(Object(), received.add);
      router.flushPending();

      expect(received, ['/challenge/abc']);
    },
  );
}
