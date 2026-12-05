/// The day streak shown on Home. Owner: Part 1.
///
/// The streak is the number of **consecutive days** on which the player finished at
/// least one match, counting back from today, or from yesterday if today has no
/// match yet (the streak isn't lost until the day is over).
///
/// Example: played on 1, 2 and 3 December, today is 4 December and nothing played
/// yet → streak = 3, and it is "at risk": the reminder fires this evening.
class DayStreak {
  const DayStreak({required this.days, required this.playedToday});

  /// Calculates the streak from the days the player played on.
  /// Only the calendar date of each [playedDays] entry counts, not the time.
  factory DayStreak.from(Set<DateTime> playedDays, {required DateTime today}) {
    final played = {for (final d in playedDays) _dateOnly(d)};
    final todayDate = _dateOnly(today);
    final playedToday = played.contains(todayDate);

    // Today without a match yet doesn't break the streak: start from yesterday.
    var day = playedToday ? todayDate : _previous(todayDate);
    var days = 0;
    while (played.contains(day)) {
      days++;
      day = _previous(day);
    }
    return DayStreak(days: days, playedToday: playedToday);
  }

  /// Consecutive days with at least one finished match.
  final int days;

  /// Whether a match was already finished today.
  final bool playedToday;

  /// The streak ends tonight unless the player finishes a match today.
  bool get atRisk => days > 0 && !playedToday;

  /// Midnight of [d]'s calendar day.
  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The day before. `DateTime(y, m, d - 1)` handles month and year changes and
  /// daylight-saving days, which subtracting 24 hours would not.
  static DateTime _previous(DateTime d) => DateTime(d.year, d.month, d.day - 1);
}
