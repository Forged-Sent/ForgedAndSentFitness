import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared by the two halves of the device test for a full day on Today
/// (built on choice A of the open record
/// `2026-12-06-today-mission-complete`). Run them in order on the same real
/// day, starting with the app not installed:
///
///     flutter test integration_test/today_full_day_restart_1_amen_test.dart -d <device> --no-uninstall
///     flutter test integration_test/today_full_day_restart_2_reopen_test.dart -d <device>
///
/// Both start the app on the next Sunday, the rest day of a new member's
/// plan, when the devotional is the one box he can check.

/// The dialog of a full day, shown once that day.
final Finder fullDayDialog = find.byKey(
  const ValueKey<String>('fs-full-day-dialog'),
);

/// "Onward", which closes it.
final Finder fullDayClose = find.byKey(
  const ValueKey<String>('fs-full-day-close'),
);

/// The line under Today's boxes.
final Finder fullDayLine = find.byKey(const ValueKey<String>('fs-full-day'));
