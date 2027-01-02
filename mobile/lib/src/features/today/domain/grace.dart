import '../../../core/local_date.dart';
import 'completion_event.dart';
import 'streak.dart';

/// The verse that stands under the line of grace, as the bundled readings
/// name it. Its words come from the bundled scripture, never from here.
const String graceReference = 'Lamentations 3:22\u201323';

/// Whether Today gives him grace for yesterday: [rule]'s day was not kept
/// yesterday, today's is still to do ([missedYesterday]), and he did
/// something in the app, whatever it was, on a day before today: a box he
/// checked other than the workout box, or a workout he finished on one of
/// [workedOutOn]. A workout can
/// check no box, as the optional fourth day's does while that day is off
/// (record `2026-12-05-rest-day-activity`, choice A); he did it all the same.
///
/// A man with no such earlier day is new, not late, and sees nothing. The
/// streak itself is not touched: it counts as decision Q6 says.
bool graceForYesterday({
  required StreakRule rule,
  required Map<LocalDate, Set<String>> doneByDay,
  required LocalDate today,
  Iterable<LocalDate> workedOutOn = const <LocalDate>[],
}) {
  if (!missedYesterday(rule: rule, doneByDay: doneByDay, today: today)) {
    return false;
  }
  bool earlier(LocalDate day) => day.compareTo(today) < 0;
  if (workedOutOn.any(earlier)) return true;
  return doneByDay.entries.any(
    (MapEntry<LocalDate, Set<String>> day) =>
        earlier(day.key) && day.value.any((item) => item != DayItems.workout),
  );
}

/// Whether [rule]'s day was kept neither yesterday nor today: only then can
/// there be grace for yesterday ([graceForYesterday]).
bool missedYesterday({
  required StreakRule rule,
  required Map<LocalDate, Set<String>> doneByDay,
  required LocalDate today,
}) {
  bool kept(LocalDate day) => doneByDay[day]?.containsAll(rule.items) ?? false;
  return !kept(today) && !kept(today.previous);
}
