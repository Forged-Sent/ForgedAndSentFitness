import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';

/// Shared by the two halves of the device test for "On this day" on the
/// Journal page (built on choice A of the open record
/// `2026-12-06-journal-on-this-day`). Run them in order, starting with the
/// app not installed:
///
///     flutter test integration_test/journal_on_this_day_restart_1_write_test.dart -d <device> --no-uninstall
///     flutter test integration_test/journal_on_this_day_restart_2_year_later_test.dart -d <device>
///
/// The first writes an entry with the app's clock on a fixed day, the second
/// starts the app on the same day a year later. No device's date is moved.
const LocalDate writtenOn = LocalDate(2027, 3, 10);
const LocalDate aYearLater = LocalDate(2028, 3, 10);

/// Made up for this test; nobody's journal.
const String writtenWords = 'On this day test. Written a year before.';

/// The card above the list, and its button.
final Finder onThisDayCard = find.byKey(
  const ValueKey<String>('fs-journal-on-this-day'),
);
final Finder onThisDayRead = find.byKey(
  const ValueKey<String>('fs-journal-on-this-day-read'),
);

/// The phone's time of day, on [day].
class OnDayClock implements Clock {
  const OnDayClock(this.day);

  final LocalDate day;

  @override
  DateTime now() {
    final real = DateTime.now();
    return DateTime(
      day.year,
      day.month,
      day.day,
      real.hour,
      real.minute,
      real.second,
      real.millisecond,
    );
  }
}
