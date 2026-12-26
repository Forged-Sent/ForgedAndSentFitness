import '../../../core/local_date.dart';
import 'journal_entry.dart';

/// An entry he wrote one year or one month ago today.
class OnThisDay {
  const OnThisDay({required this.entry, required this.ago});

  final JournalEntry entry;

  /// "one year ago" or "one month ago".
  final String ago;
}

/// The entry the Journal page brings back on [today], or null: one he wrote
/// one year ago today or, with none, one month ago today. Of several that
/// day, the one with the latest time, as the list orders them.
///
/// The date is the same day of the month. A day last month or last year did
/// not have, as the 31st after a month of thirty days or February 29,
/// brings nothing back, rather than the entry of another day.
OnThisDay? onThisDay(Iterable<JournalEntry> entries, LocalDate today) {
  final month = today.month == 1 ? 12 : today.month - 1;
  final monthsYear = today.month == 1 ? today.year - 1 : today.year;
  // A day that does not exist is no entry's day, so it matches nothing.
  for (final (day, ago) in <(LocalDate, String)>[
    (LocalDate(today.year - 1, today.month, today.day), 'one year ago'),
    (LocalDate(monthsYear, month, today.day), 'one month ago'),
  ]) {
    JournalEntry? last;
    for (final entry in entries) {
      if (entry.day != day) continue;
      if (last == null || entry.createdAtUtc.isAfter(last.createdAtUtc)) {
        last = entry;
      }
    }
    if (last != null) return OnThisDay(entry: last, ago: ago);
  }
  return null;
}
