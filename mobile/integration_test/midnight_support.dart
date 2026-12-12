import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';

/// Shared by the two device tests that let midnight pass with the app
/// open (decision Q9). Each is one process:
///
///     flutter test integration_test/midnight_reading_test.dart -d <device>
///     flutter test integration_test/midnight_workout_test.dart -d <device>
///
/// Start with the app not installed; each ends by uninstalling the app.
/// See `device_walk_support.dart`.
///
/// **The clock.** The app starts on the phone's clock moved, once, to a
/// little before midnight ([BeforeMidnightClock]). From there it runs in
/// real time, so midnight comes by itself and the app's own midnight
/// timer fires as it does on any night. No device's date is moved, and
/// the test can be run at any hour. A release build refuses any clock but
/// the phone's (`clockForStart` in `main.dart`); these tests run in debug
/// mode.

/// The phone's clock, moved once so that it stands [secondsBefore]
/// seconds before midnight when it is made, at the end of the next
/// lifting day (Monday, Wednesday or Friday; today counts) if
/// [onLiftingDay], otherwise of today. It then runs in real time.
class BeforeMidnightClock implements Clock {
  BeforeMidnightClock({required int secondsBefore, bool onLiftingDay = false})
    : _ahead = _aheadFor(secondsBefore, onLiftingDay);

  final Duration _ahead;

  static const Set<int> _liftingDays = <int>{
    DateTime.monday,
    DateTime.wednesday,
    DateTime.friday,
  };

  static Duration _aheadFor(int secondsBefore, bool onLiftingDay) {
    final real = DateTime.now();
    var days = 0;
    if (onLiftingDay) {
      final today = LocalDate.of(real);
      while (!_liftingDays.contains(today.addDays(days).weekday)) {
        days++;
      }
    }
    // Local midnight at the end of that day, by the calendar.
    final midnight = DateTime(real.year, real.month, real.day + days + 1);
    return midnight.subtract(Duration(seconds: secondsBefore)).difference(real);
  }

  /// The day the clock stood on when it was made: the day that ends.
  late final LocalDate firstDay = LocalDate.of(DateTime.now().add(_ahead));

  @override
  DateTime now() => DateTime.now().add(_ahead);
}

/// Waits, pumping, until [clock] has passed midnight into the day after
/// [day], and a moment more for the app's own midnight timer.
Future<void> waitForMidnight(
  WidgetTester tester,
  BeforeMidnightClock clock,
  LocalDate day,
) async {
  for (var i = 0; i < 1200 && LocalDate.of(clock.now()) == day; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(LocalDate.of(clock.now()), day.addDays(1));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

/// How far the page [scrollable] is scrolled.
double offsetOf(WidgetTester tester, Finder scrollable) =>
    tester.state<ScrollableState>(scrollable.first).position.pixels;
