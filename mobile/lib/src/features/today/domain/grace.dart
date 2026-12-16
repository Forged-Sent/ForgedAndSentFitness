import '../../../core/local_date.dart';
import 'streak.dart';

/// The verse that stands under the line of grace, as the bundled readings
/// name it. Its words come from the bundled scripture, never from here.
const String graceReference = 'Lamentations 3:22\u201323';

/// Whether Today gives him grace for yesterday: [rule]'s day was not kept
/// yesterday, it was on some day before that, and today's is still to do.
///
/// A man with no such earlier day is new, not late, and sees nothing. The
/// streak itself is not touched: it counts as decision Q6 says.
bool graceForYesterday({
  required StreakRule rule,
  required Map<LocalDate, Set<String>> doneByDay,
  required LocalDate today,
}) {
  bool kept(LocalDate day) => doneByDay[day]?.containsAll(rule.items) ?? false;
  final yesterday = today.previous;
  if (kept(today) || kept(yesterday)) return false;
  return doneByDay.keys.any(
    (LocalDate day) => day.compareTo(yesterday) < 0 && kept(day),
  );
}
