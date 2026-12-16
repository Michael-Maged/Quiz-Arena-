import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/notifications/notification_router.dart';

void main() {
  test('holds launch routes until the app router is ready', () {
    final router = NotificationRouter();
    final owner = Object();
    final received = <String>[];

    router.dispatch('/arena?tab=challenges');
    router.attach(owner, received.add);
    router.flushPending();

    expect(received, ['/arena?tab=challenges']);
    router.flushPending();
    expect(received, ['/arena?tab=challenges']);
  });

  test('dispatches attached routes and ignores non-app destinations', () {
    final router = NotificationRouter();
    final received = <String>[];
    router.attach(Object(), received.add);

    router.dispatch('/challenge/abc');
    router.dispatch('https://example.com');
    router.dispatch('//example.com/path');

    expect(received, ['/challenge/abc']);
  });
}
