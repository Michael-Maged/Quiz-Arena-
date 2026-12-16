import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/fakes/fake_trivia_repository.dart';
import 'package:quiz_arena/features/home/repositories/daily_challenge_repository.dart';
import 'package:quiz_arena/features/home/view_models/home_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// History that returns [days].
class _History implements MatchHistoryRepository {
  _History(this.days);

  final Set<DateTime> days;

  @override
  Future<Set<DateTime>> playedDays({required String playerUid}) async => days;

  @override
  Future<List<MatchSummary>> recentMatches({required String playerUid, int limit = 50}) async =>
      const [];

  @override
  Future<List<CategoryAccuracy>> accuracyByCategory({required String playerUid}) async =>
      const [];
}

/// Records what was scheduled and cancelled.
class _Notifications implements NotificationService {
  final scheduled = <int, DateTime>{};
  final repeatsDaily = <int, bool>{};
  final cancelled = <int>[];
  int permissionRequests = 0;

  @override
  Future<void> init() async {}

  @override
  Future<bool?> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String route,
  }) async {}

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required String route,
    required DateTime at,
    bool repeatDaily = false,
  }) async {
    scheduled[id] = at;
    repeatsDaily[id] = repeatDaily;
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

/// Trivia that fails, like having no internet.
class _OfflineTrivia extends FakeTriviaRepository {
  @override
  Future<List<Question>> getQuestions({
    int? categoryId,
    Difficulty? difficulty,
    required int count,
  }) =>
      Future.error(Exception('offline'));
}

// 4 December, 9:00. Played on 1, 2 and 3 December.
final _now = DateTime(2026, 12, 4, 9);
final _threeDays = {DateTime(2026, 12, 1), DateTime(2026, 12, 2), DateTime(2026, 12, 3)};

void main() {
  late _Notifications notifications;
  late DailyChallengeRepository daily;

  setUp(() async {
    notifications = _Notifications();
    SharedPreferences.setMockInitialValues({});
    daily = DailyChallengeRepository(
      trivia: FakeTriviaRepository(),
      preferences: await SharedPreferences.getInstance(),
    );
  });

  HomeViewModel build({
    Set<DateTime>? days,
    PlayerProfile? player = FakeAuthRepository.defaultPlayer,
    DateTime? now,
    DailyChallengeRepository? dailyRepository,
  }) =>
      HomeViewModel(
        auth: FakeAuthRepository(signedInAs: player),
        history: _History(days ?? _threeDays),
        daily: dailyRepository ?? daily,
        notifications: notifications,
        clock: () => now ?? _now,
      );

  group('streak and reminders', () {
    test('loads the streak from the history', () async {
      final vm = build();
      await vm.load();

      expect(vm.streak.days, 3);
      expect(vm.streak.atRisk, isTrue);
    });

    test('a streak at risk schedules the 20:00 reminder for today', () async {
      await build().load();

      expect(notifications.scheduled[HomeViewModel.streakReminderId], DateTime(2026, 12, 4, 20));
    });

    test('after playing today the streak reminder is cancelled', () async {
      await build(days: {..._threeDays, DateTime(2026, 12, 4)}).load();

      expect(notifications.scheduled.containsKey(HomeViewModel.streakReminderId), isFalse);
      expect(notifications.cancelled, contains(HomeViewModel.streakReminderId));
    });

    test('after 20:00 the streak reminder is not scheduled for the past', () async {
      await build(now: DateTime(2026, 12, 4, 21)).load();

      expect(notifications.scheduled.containsKey(HomeViewModel.streakReminderId), isFalse);
    });

    test('the daily reminder repeats at 18:00 today, or tomorrow once past', () async {
      await build().load();
      expect(notifications.scheduled[HomeViewModel.dailyReminderId], DateTime(2026, 12, 4, 18));
      expect(notifications.repeatsDaily[HomeViewModel.dailyReminderId], isTrue);

      await build(now: DateTime(2026, 12, 4, 19)).load();
      expect(notifications.scheduled[HomeViewModel.dailyReminderId], DateTime(2026, 12, 5, 18));
    });

    test('notification permission is requested once per view-model', () async {
      final vm = build();
      await vm.load();
      await vm.load();

      expect(notifications.permissionRequests, 1);
    });

    test('nobody signed in means a streak of 0', () async {
      final vm = build(player: null);
      await vm.load();

      expect(vm.streak.days, 0);
    });
  });

  group('daily challenge', () {
    test('starts with 10 preset questions in daily mode', () async {
      final vm = build();

      final config = await vm.startDailyChallenge();

      expect(config?.mode, GameMode.daily);
      expect(config?.presetQuestions, hasLength(10));
      expect(config?.questionCount, 10);
      expect(config?.playerNames, ['Tester']);
    });

    test('only one attempt per day', () async {
      final vm = build();
      await vm.startDailyChallenge();

      expect(vm.dailyPlayed, isTrue);
      expect(await vm.startDailyChallenge(), isNull);
    });

    test('a loading failure shows a message and keeps the attempt', () async {
      final vm = build(
        dailyRepository: DailyChallengeRepository(
          trivia: _OfflineTrivia(),
          preferences: await SharedPreferences.getInstance(),
        ),
      );

      expect(await vm.startDailyChallenge(), isNull);
      expect(vm.dailyError, isNotNull);
      expect(vm.dailyPlayed, isFalse);
    });
  });

  group('guest limits', () {
    const guest = PlayerProfile(uid: 'g', nickname: 'Guest_g', isGuest: true);

    test('guests can play solo, pass-and-play and packs, but not challenges', () {
      final vm = build(player: guest);

      expect(vm.canPlay(HomeMode.solo), isTrue);
      expect(vm.canPlay(HomeMode.passAndPlay), isTrue);
      expect(vm.canPlay(HomeMode.pack), isTrue);
      expect(vm.canPlay(HomeMode.challenge), isFalse);
      expect(vm.canOpenLeaderboard, isFalse);
    });

    test('members can use every mode and the leaderboard', () {
      final vm = build();

      expect(HomeMode.values.every(vm.canPlay), isTrue);
      expect(vm.canOpenLeaderboard, isTrue);
    });
  });
}
