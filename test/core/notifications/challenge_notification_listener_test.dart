import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:quiz_arena/core/contracts/auth_repository.dart';
import 'package:quiz_arena/core/contracts/models/player_profile.dart';
import 'package:quiz_arena/core/notifications/notification_router.dart';
import 'package:quiz_arena/core/notifications/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _TestNotificationService extends LocalNotificationService {
  _TestNotificationService(this.sent, {this.permissionGranted = true})
    : super(router: NotificationRouter(), configureTimeZone: () async {});

  final List<({int id, String title, String body, String route})> sent;
  final bool permissionGranted;

  @override
  Future<bool?> requestPermission() async => permissionGranted;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String route,
  }) async {
    sent.add((id: id, title: title, body: body, route: route));
  }
}

void main() {
  late FakeFirebaseFirestore firestore;
  late SharedPreferences preferences;
  late StreamController<PlayerProfile?> authChanges;
  late _MockAuthRepository auth;
  late List<({int id, String title, String body, String route})> sent;
  late ChallengeNotificationListener listener;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    authChanges = StreamController<PlayerProfile?>.broadcast(sync: true);
    auth = _MockAuthRepository();
    when(() => auth.authChanges()).thenAnswer((_) => authChanges.stream);
    sent = [];
  });

  tearDown(() async {
    listener.dispose();
    await authChanges.close();
    await firestore.clearPersistence();
  });

  ChallengeNotificationListener createListener() =>
      ChallengeNotificationListener(
        firestore: firestore,
        auth: auth,
        notifications: _TestNotificationService(sent),
        preferences: preferences,
      );

  test(
    'notifies once for a received pending challenge and persists its ID',
    () async {
      await firestore.collection('challenges').doc('received-1').set({
        'fromUid': 'sender-1',
        'fromNickname': 'Sara',
        'toUid': 'recipient-1',
        'toNickname': 'Omar',
        'status': 'pending',
      });
      listener = createListener();
      listener.start();
      authChanges.add(
        const PlayerProfile(uid: 'recipient-1', nickname: 'Omar'),
      );
      await pumpEventQueue();

      expect(sent, hasLength(1));
      expect(sent.single.title, 'New challenge');
      expect(sent.single.route, '/arena?tab=challenges');
      expect(preferences.getStringList('notified_challenge_events'), [
        'received:received-1',
      ]);

      await firestore.collection('challenges').doc('received-1').update({
        'updatedAt': Timestamp.now(),
      });
      await pumpEventQueue();
      expect(sent, hasLength(1));

      listener.dispose();
      await pumpEventQueue();
      final secondAuthChanges = StreamController<PlayerProfile?>.broadcast(
        sync: true,
      );
      final secondAuth = _MockAuthRepository();
      when(() => secondAuth.authChanges())
          .thenAnswer((_) => secondAuthChanges.stream);
      final secondSent =
          <({int id, String title, String body, String route})>[];
      final secondListener = ChallengeNotificationListener(
        firestore: firestore,
        auth: secondAuth,
        notifications: _TestNotificationService(secondSent),
        preferences: preferences,
      );
      listener = secondListener;
      secondListener.start();
      secondAuthChanges.add(
        const PlayerProfile(uid: 'recipient-1', nickname: 'Omar'),
      );
      await pumpEventQueue();

      expect(secondSent, isEmpty);
      await secondAuthChanges.close();
    },
  );

  test('notifies the sender when a challenge result is completed', () async {
    await firestore.collection('challenges').doc('completed-1').set({
      'fromUid': 'sender-1',
      'fromNickname': 'Sara',
      'toUid': 'recipient-1',
      'toNickname': 'Omar',
      'status': 'completed',
    });
    listener = createListener();
    listener.start();
    authChanges.add(const PlayerProfile(uid: 'sender-1', nickname: 'Sara'));
    await pumpEventQueue();

    expect(sent, hasLength(1));
    expect(sent.single.title, 'Challenge result ready');
    expect(sent.single.body, 'Omar completed your challenge.');
    expect(sent.single.route, '/arena?tab=challenges');
  });

  test('does not mark challenges notified when permission is denied', () async {
    await firestore.collection('challenges').doc('received-2').set({
      'fromUid': 'sender-1',
      'fromNickname': 'Sara',
      'toUid': 'recipient-1',
      'toNickname': 'Omar',
      'status': 'pending',
    });
    listener = ChallengeNotificationListener(
      firestore: firestore,
      auth: auth,
      notifications: _TestNotificationService(sent, permissionGranted: false),
      preferences: preferences,
    );
    listener.start();
    authChanges.add(const PlayerProfile(uid: 'recipient-1', nickname: 'Omar'));
    await pumpEventQueue();

    expect(sent, isEmpty);
    expect(preferences.getStringList('notified_challenge_events'), isNull);
  });
}
