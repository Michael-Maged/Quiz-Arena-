import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../contracts/auth_repository.dart';
import '../contracts/notification_service.dart' as contract;
import '../contracts/models/player_profile.dart';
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

  @override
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

class ChallengeNotificationListener {
  ChallengeNotificationListener({
    required this.firestore,
    required this.auth,
    required this.notifications,
    required this.preferences,
  });

  static const _preferenceKey = 'notified_challenge_events';
  static const _challengeRoute = '/arena?tab=challenges';

  final FirebaseFirestore firestore;
  final AuthRepository auth;
  final LocalNotificationService notifications;
  final SharedPreferences? preferences;
  final Set<String> _notifiedIds = {};
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  _challengeSubscriptions = [];

  StreamSubscription<PlayerProfile?>? _authSubscription;
  Future<bool?>? _permissionRequest;
  Future<void> _persistTail = Future<void>.value();
  var _notifiedIdsLoaded = false;
  var _generation = 0;

  void start() {
    if (_authSubscription != null) return;
    _authSubscription = auth.authChanges().listen(
      (player) => unawaited(_onPlayerChanged(player)),
      onError: _reportAuthError,
    );
  }

  Future<void> _onPlayerChanged(PlayerProfile? player) async {
    final generation = ++_generation;
    try {
      await _cancelChallengeSubscriptions();
      if (generation != _generation) return;
      _permissionRequest = null;
      if (player == null || player.isGuest) return;

      _loadNotifiedIds();
      _watchChallenges(
        field: 'toUid',
        playerUid: player.uid,
        status: 'pending',
        event: 'received',
        generation: generation,
      );
      _watchChallenges(
        field: 'fromUid',
        playerUid: player.uid,
        status: 'completed',
        event: 'completed',
        generation: generation,
      );
    } catch (error, stackTrace) {
      _reportError(
        'Could not start challenge notifications',
        error,
        stackTrace,
      );
    }
  }

  void _loadNotifiedIds() {
    if (_notifiedIdsLoaded) return;
    _notifiedIds.addAll(preferences?.getStringList(_preferenceKey) ?? const []);
    _notifiedIdsLoaded = true;
  }

  void _watchChallenges({
    required String field,
    required String playerUid,
    required String status,
    required String event,
    required int generation,
  }) {
    final subscription = firestore
        .collection('challenges')
        .where(field, isEqualTo: playerUid)
        .where('status', isEqualTo: status)
        .snapshots()
        .listen((snapshot) {
          for (final change in snapshot.docChanges) {
            if (change.type == DocumentChangeType.removed) continue;
            final data = change.doc.data();
            if (data == null) {
              _reportError(
                'Ignoring challenge ${change.doc.id} with no data',
                const FormatException('Challenge document is missing.'),
                StackTrace.current,
              );
              continue;
            }
            final nicknameField = event == 'received'
                ? 'fromNickname'
                : 'toNickname';
            final nickname = data[nicknameField];
            if (nickname is! String || nickname.trim().isEmpty) {
              _reportError(
                'Ignoring challenge ${change.doc.id} with invalid notification data',
                const FormatException('Challenge nickname is missing.'),
                StackTrace.current,
              );
              continue;
            }
            unawaited(
              _notifyOnce(
                event: event,
                challengeId: change.doc.id,
                nickname: nickname,
                generation: generation,
              ).catchError(_reportNotificationError),
            );
          }
        }, onError: _reportChallengeError);
    _challengeSubscriptions.add(subscription);
  }

  Future<void> _notifyOnce({
    required String event,
    required String challengeId,
    required String nickname,
    required int generation,
  }) async {
    if (generation != _generation) return;
    final permission = await (_permissionRequest ??= notifications
        .requestPermission());
    if (generation != _generation || permission == false) return;

    final notificationKey = '$event:$challengeId';
    if (!_notifiedIds.add(notificationKey)) return;
    try {
      await notifications.show(
        id: _notificationId(notificationKey),
        title: event == 'received' ? 'New challenge' : 'Challenge result ready',
        body: event == 'received'
            ? '$nickname challenged you.'
            : '$nickname completed your challenge.',
        route: _challengeRoute,
      );
      await _persistNotifiedIds();
    } catch (_) {
      _notifiedIds.remove(notificationKey);
      rethrow;
    }
  }

  Future<void> _persistNotifiedIds() {
    final preferences = this.preferences;
    if (preferences == null) return Future<void>.value();
    final ids = _notifiedIds.toList()..sort();
    _persistTail = _persistTail.then((_) async {
      final saved = await preferences.setStringList(_preferenceKey, ids);
      if (!saved) {
        throw StateError('Could not save notified challenge IDs.');
      }
    });
    return _persistTail;
  }

  static int _notificationId(String value) {
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  Future<void> _cancelChallengeSubscriptions() async {
    final subscriptions = List.of(_challengeSubscriptions);
    _challengeSubscriptions.clear();
    await Future.wait(
      subscriptions.map((subscription) => subscription.cancel()),
    );
  }

  void dispose() {
    _generation++;
    final authSubscription = _authSubscription;
    if (authSubscription != null) unawaited(authSubscription.cancel());
    unawaited(_cancelChallengeSubscriptions());
  }

  void _reportAuthError(Object error, StackTrace stackTrace) => _reportError(
    'Challenge notification auth stream failed',
    error,
    stackTrace,
  );

  void _reportChallengeError(Object error, StackTrace stackTrace) =>
      _reportError('Challenge notification stream failed', error, stackTrace);

  void _reportNotificationError(Object error, StackTrace stackTrace) =>
      _reportError('Could not show challenge notification', error, stackTrace);

  void _reportError(String context, Object error, StackTrace stackTrace) {
    debugPrint('$context: $error\n$stackTrace');
  }
}
