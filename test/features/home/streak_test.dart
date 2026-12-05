import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/home/streak.dart';

DateTime _dec(int day, [int hour = 12]) => DateTime(2026, 12, day, hour);

void main() {
  test('no history means no streak', () {
    final streak = DayStreak.from({}, today: _dec(4));

    expect(streak.days, 0);
    expect(streak.playedToday, isFalse);
    expect(streak.atRisk, isFalse);
  });

  test('today not played yet: counts back from yesterday and is at risk', () {
    // The example from the plan: played 1–3 Dec, today is 4 Dec.
    final streak = DayStreak.from({_dec(1), _dec(2), _dec(3)}, today: _dec(4));

    expect(streak.days, 3);
    expect(streak.playedToday, isFalse);
    expect(streak.atRisk, isTrue);
  });

  test('today played: today counts and the streak is safe', () {
    final streak = DayStreak.from({_dec(2), _dec(3), _dec(4)}, today: _dec(4));

    expect(streak.days, 3);
    expect(streak.playedToday, isTrue);
    expect(streak.atRisk, isFalse);
  });

  test('a gap ends the streak', () {
    final streak = DayStreak.from({_dec(1), _dec(3), _dec(4)}, today: _dec(4));
    expect(streak.days, 2);
  });

  test('last match two days ago: the streak is already lost', () {
    final streak = DayStreak.from({_dec(1), _dec(2)}, today: _dec(4));

    expect(streak.days, 0);
    expect(streak.atRisk, isFalse);
  });

  test('only the date counts, not the time of day', () {
    final streak = DayStreak.from(
      {DateTime(2026, 12, 3, 23, 59), DateTime(2026, 12, 4, 0, 1)},
      today: DateTime(2026, 12, 4, 20),
    );
    expect(streak.days, 2);
  });

  test('several matches on one day count once', () {
    final streak = DayStreak.from({_dec(3, 9), _dec(3, 18)}, today: _dec(4));
    expect(streak.days, 1);
  });

  test('works across a month and a year change', () {
    final streak = DayStreak.from(
      {DateTime(2025, 12, 31), DateTime(2026, 1, 1)},
      today: DateTime(2026, 1, 2),
    );
    expect(streak.days, 2);
  });

  test('days in the future are ignored', () {
    final streak = DayStreak.from({_dec(3), _dec(10)}, today: _dec(4));
    expect(streak.days, 1);
  });
}
