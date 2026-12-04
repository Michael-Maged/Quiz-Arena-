import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/sync/week_id.dart';

void main() {
  final cases = <DateTime, String>{
    DateTime(2026, 12, 4): '2026-W49', // a normal Friday
    DateTime(2026, 1, 1): '2026-W01', // Thursday → week 1 of its own year
    DateTime(2026, 12, 31): '2026-W53', // 2026 has 53 weeks
    DateTime(2027, 1, 1): '2026-W53', // 1 Jan in the last week of the year before
    DateTime(2027, 1, 4): '2027-W01', // first Monday of 2027
    DateTime(2024, 12, 30): '2025-W01', // 30 Dec in week 1 of the next year
    DateTime(2021, 1, 3): '2020-W53', // Sunday 3 Jan still in 2020's last week
    DateTime(2026, 12, 6, 23, 59): '2026-W49', // Sunday night is still the same week
    DateTime(2026, 12, 7, 0, 1): '2026-W50', // Monday starts a new week
  };

  cases.forEach((date, expected) {
    test('$date is $expected', () => expect(isoWeekId(date), expected));
  });
}
