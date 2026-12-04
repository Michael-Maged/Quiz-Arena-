/// The ISO-8601 week a date belongs to, for example `2026-W49`.
///
/// ISO weeks start on Monday, and week 1 is the week with the year's first Thursday.
/// So 31 Dec can be in week 1 of the next year, and 1 Jan can be in week 52/53 of
/// the year before. The weekly leaderboard uses the week the match was **played**.
String isoWeekId(DateTime date) {
  // Only the calendar day matters. UTC avoids daylight-saving hours changing the result.
  final day = DateTime.utc(date.year, date.month, date.day);
  // The Thursday of this week decides which year the week belongs to.
  final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
  final firstOfYear = DateTime.utc(thursday.year);
  final week = thursday.difference(firstOfYear).inDays ~/ 7 + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}
