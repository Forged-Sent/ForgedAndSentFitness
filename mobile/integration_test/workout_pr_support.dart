import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

import 'device_walk_support.dart';
import 'workout_restart_support.dart';

/// Shared by the three parts of the device test for the "PR" mark on a
/// finished workout's summary (choice B of the accepted record
/// `2026-12-06-workout-personal-records`). Run them in order, on the same
/// real day, starting with the app not installed:
///
///     flutter test integration_test/workout_pr_restart_1_first_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_pr_restart_2_heavier_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_pr_restart_3_reopen_test.dart -d <device>
///
/// The first part starts the app on the next lifting day, the other two
/// seven days after it, when the plan brings the same lift round again. No
/// device's date is moved.

/// "PR", beside the first lift's name on the summary.
final Finder prMark = find.byKey(const ValueKey<String>('fs-pr-0'));

/// The line under it: the new weight and the one it beat.
final Finder prLine = find.byKey(const ValueKey<String>('fs-pr-line-0'));

/// Starts today's workout, logs the first set of the first lift, five reps
/// at [weight], and finishes.
Future<void> logAndFinish(WidgetTester tester, String weight) async {
  await openTodaysWorkout(tester);
  await showAndTap(tester, startWorkoutButton);
  await showAndTap(tester, prayerAmenButton);
  await pumpUntilFound(tester, workoutClock);
  await reachOnWorkoutPage(tester, repsField(0, 0), what: 'the first set');
  await pumpUntilFound(tester, repsField(0, 0));
  await typeNumber(tester, repsField(0, 0), '5');
  await typeNumber(tester, weightField(0, 0), weight);

  await showOnWorkoutPage(tester, finishWorkoutButton);
  await tester.tap(finishWorkoutButton);
  await tester.pumpAndSettle();
  final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
  await pumpUntilFound(tester, anyway);
  await bringIntoView(tester, anyway);
  await tester.tap(anyway);
  await tester.pumpAndSettle();
  await reachOnWorkoutPage(
    tester,
    lockedSummary,
    what: 'the locked summary',
    fromTop: true,
  );
  await pumpUntilFound(tester, lockedSummary);
}

/// Scrolls the summary to the first lift and checks its mark and its line.
Future<void> expectRecordShown(WidgetTester tester) async {
  await pumpUntilFound(tester, lockedSummary);
  await tester.scrollUntilVisible(
    prLine,
    100,
    scrollable: scrollableOf(WorkoutPage).first,
  );
  await tester.pumpAndSettle();
  expect(prMark, findsOneWidget);
  expect(tester.widget<Text>(prLine).data, 'Heaviest set 140 lb, was 135 lb');
  expect(find.text('Volume PR', skipOffstage: false), findsOneWidget);
  expect(find.text('Day total 700 lb, was 675 lb'), findsOneWidget);
  expect(find.text('PR', skipOffstage: false), findsOneWidget);
}
