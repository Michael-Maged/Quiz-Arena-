import 'package:flutter/foundation.dart';

import '../../../app/routes.dart';
import '../../../core/contracts/contracts.dart';
import '../repositories/daily_challenge_repository.dart';
import '../streak.dart';

/// The four game modes on Home and where each one goes.
enum HomeMode {
  solo('Solo', '${Routes.setup}?mode=solo', guestAllowed: true),
  passAndPlay('Pass & play', '${Routes.setup}?mode=pass', guestAllowed: true),
  challenge('Challenge a friend', Routes.challengeNew, guestAllowed: false),
  pack('Custom pack', Routes.packs, guestAllowed: true);

  const HomeMode(this.label, this.route, {required this.guestAllowed});

  final String label;
  final String route;

  /// Guests can play locally, but challenges need an account (they are stored
  /// in Firestore under the player's name).
  final bool guestAllowed;
}

/// State of the Home screen: streak, daily challenge, reminders and guest limits.
/// Owner: Part 1.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required this._auth,
    required this._history,
    required this._daily,
    required this._notifications,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  /// Notification IDs, so rescheduling replaces the old reminder.
  static const dailyReminderId = NotificationIds.dailyReminder;
  static const streakReminderId = NotificationIds.streakReminder;

  /// Times of the two reminders (local time).
  static const dailyReminderHour = 18;
  static const streakReminderHour = 20;

  final AuthRepository _auth;
  final MatchHistoryRepository _history;
  final DailyChallengeRepository _daily;
  final NotificationService _notifications;
  final DateTime Function() _now;

  bool _isLoading = false;
  DayStreak _streak = const DayStreak(days: 0, playedToday: false);
  bool _dailyLoading = false;
  String? _dailyError;
  bool _disposed = false;
  bool _permissionRequested = false;

  bool get isLoading => _isLoading;
  DayStreak get streak => _streak;

  PlayerProfile? get player => _auth.currentPlayer;
  bool get isGuest => player?.isGuest ?? true;

  /// Whether today's daily challenge was already started on this device.
  bool get dailyPlayed => _daily.hasPlayed(_now());

  /// `true` while today's questions are being loaded.
  bool get dailyLoading => _dailyLoading;

  /// Why the daily challenge couldn't start, or `null`.
  String? get dailyError => _dailyError;

  bool canPlay(HomeMode mode) => !isGuest || mode.guestAllowed;

  /// Leaderboards need an account: guest scores are never uploaded.
  bool get canOpenLeaderboard => !isGuest;

  /// Loads the streak and schedules the reminders. Called when Home opens.
  Future<void> load() async {
    _isLoading = true;
    _notify();
    try {
      final player = this.player;
      Set<DateTime> days;
      try {
        days = player == null
            ? <DateTime>{}
            : await _history.playedDays(playerUid: player.uid);
      } catch (error, stackTrace) {
        debugPrint(
          'Could not load played days for the streak: $error\n$stackTrace',
        );
        days = <DateTime>{};
      }
      _streak = DayStreak.from(days, today: _now());
      await _scheduleReminders();
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// The daily reminder every day, and the "streak about to end" reminder this
  /// evening when there is a streak but no match today yet.
  Future<void> _scheduleReminders() async {
    if (!_permissionRequested) {
      try {
        final granted = await _notifications.requestPermission();
        _permissionRequested = true;
        if (granted == false) {
          debugPrint(
            'Notification permission was denied; Home reminders may not appear.',
          );
        }
      } catch (error, stackTrace) {
        debugPrint(
          'Could not request notification permission: $error\n$stackTrace',
        );
      }
    }

    final now = _now();
    final today = DateTime(now.year, now.month, now.day);

    // Next time of the daily reminder: today, or tomorrow if it is past or already played.
    var daily = today.add(const Duration(hours: dailyReminderHour));
    if (!daily.isAfter(now) || dailyPlayed) {
      daily = DateTime(
        today.year,
        today.month,
        today.day + 1,
        dailyReminderHour,
      );
    }
    try {
      await _notifications.schedule(
        id: dailyReminderId,
        title: 'Your daily challenge is ready',
        body: 'Ten new questions are waiting. Same questions for everyone!',
        route: Routes.home,
        at: daily,
        repeatDaily: true,
      );
    } catch (error, stackTrace) {
      debugPrint(
        'Could not schedule the daily challenge reminder: $error\n$stackTrace',
      );
    }

    final streakEnd = today.add(const Duration(hours: streakReminderHour));
    try {
      if (_streak.atRisk && streakEnd.isAfter(now)) {
        await _notifications.schedule(
          id: streakReminderId,
          title: 'Your ${_streak.days}-day streak is about to end',
          body: 'Finish one match today to keep it going.',
          route: Routes.home,
          at: streakEnd,
        );
      } else {
        await _notifications.cancel(streakReminderId);
      }
    } catch (error, stackTrace) {
      debugPrint('Could not update the streak reminder: $error\n$stackTrace');
    }
  }

  /// Gets today's questions and records the attempt. Returns the game to start,
  /// or `null` when it was already played today or the questions couldn't load.
  Future<GameConfig?> startDailyChallenge() async {
    if (dailyPlayed || _dailyLoading) return null;
    _dailyLoading = true;
    _dailyError = null;
    _notify();
    try {
      final now = _now();
      final questions = await _daily.questionsFor(now);
      await _daily.markPlayed(now);
      return GameConfig(
        mode: GameMode.daily,
        questionCount: questions.length,
        presetQuestions: questions,
        playerNames: [player?.nickname ?? 'Player'],
      );
    } catch (_) {
      _dailyError = "Couldn't load today's challenge. Check your connection and try again";
      return null;
    } finally {
      _dailyLoading = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
