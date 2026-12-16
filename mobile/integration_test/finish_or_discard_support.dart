import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';

import 'device_walk_support.dart';
import 'workout_restart_support.dart';

/// Shared by the two pairs of device tests for "Finish now" and "Discard"
/// on Train's "Workout in progress" card: the maintainer's decision of
/// 2026-12-12, record `2026-12-05-workout-never-finished`, choice A.
///
/// Each pair is two files, each its own process. The first starts a
/// workout on a lifting day, logs one set and ends with the workout in
/// progress; the test runner then stops the app. The second is run with
/// the app's data kept, as a new process the next day: the kill and the
/// reopen. It ends the workout from the card and uninstalls the app.
///
///     flutter test integration_test/workout_discard_restart_1_start_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_discard_restart_2_discard_test.dart -d <device>
///
///     flutter test integration_test/workout_finish_now_restart_1_start_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_finish_now_restart_2_finish_test.dart -d <device>
///
/// Start each pair with the app not installed, and run both files of a
/// pair on the same real day. **The clock:** the first file starts the app
/// on the next lifting day, the second on the day after it
/// (`LaterDayClock` in `device_walk_support.dart`); the card is only for a
/// workout begun on an earlier day. At larger text sizes each brings what
/// it taps onto the screen first; at the default size it does what a
/// finger does with the screen as it opens.

/// The card's row, and its two buttons.
final Finder carriedRow = find.byKey(
  const ValueKey<String>('fs-train-carried-over'),
);
final Finder finishNowButton = find.byKey(
  const ValueKey<String>('fs-train-finish-now'),
);
final Finder discardButton = find.byKey(
  const ValueKey<String>('fs-train-discard'),
);

/// The two answers to the question before Discard.
final Finder discardConfirm = find.byKey(
  const ValueKey<String>('fs-discard-confirm'),
);
final Finder discardKeep = find.byKey(
  const ValueKey<String>('fs-discard-keep'),
);

/// The first file of each pair: on the lifting day, start today's workout
/// through the prayer, log one set of the first lift, and leave it in
/// progress. [name] names the pair in what it says when it stops.
Future<void> startAndLeaveInProgress(
  WidgetTester tester, {
  required String name,
}) async {
  final clock = LaterDayClock(daysLater: 0);
  await startAppOn(tester, clock);
  final day = LocalDate.of(clock.now());
  expect(
    await sessionOn(tester, day),
    isNull,
    reason:
        'A workout is already stored for this day. Uninstall the app and '
        'run both files of the $name pair again.',
  );

  await openTodaysWorkout(tester);
  expect(startWorkoutButton, findsOneWidget);
  await showAndTap(tester, startWorkoutButton);
  expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
  await bringIntoView(tester, prayerAmenButton);
  await showAndTap(tester, prayerAmenButton);
  expect(find.byType(WorkoutPrayerDialog), findsNothing);
  await pumpUntilFound(tester, workoutClock);
  // At larger text sizes the first set's box is below the screen.
  await reachOnWorkoutPage(
    tester,
    repsField(0, 0),
    what: "the first set's reps box",
  );
  await pumpUntilFound(tester, repsField(0, 0));
  await typeNumber(tester, repsField(0, 0), enteredSets[0].$1);
  await typeNumber(tester, weightField(0, 0), enteredSets[0].$2);

  // In the database file already, and in progress.
  final session = (await sessionOn(tester, day))!;
  expect(session.finished, isFalse);
  expect(session.exercises.first.sets.first.reps, 5);
  expect(session.exercises.first.sets.first.weightLb, 135);
  expect(await itemStored(tester, day, DayItems.workout), isFalse);
  expect(find.byType(WorkoutPage), findsOneWidget);
}

/// The second file of each pair, up to the card: the app started the day
/// after, as a new process, finds yesterday's workout in the file, and
/// Train shows it on the card with its two buttons. Returns yesterday.
Future<LocalDate> openTheCardTheDayAfter(
  WidgetTester tester, {
  required String firstFile,
}) async {
  final clock = LaterDayClock(daysLater: 1);
  await startAppOn(tester, clock);
  final yesterday = LocalDate.of(clock.now()).addDays(-1);
  final found = await sessionOn(tester, yesterday);
  expect(
    found,
    isNotNull,
    reason:
        'No workout is stored for the day before. Run $firstFile first, '
        'with --no-uninstall, on the same real day.',
  );
  expect(found!.finished, isFalse);
  expect(found.exercises.first.sets.first.reps, 5);

  await tester.tap(trainTab);
  await tester.pumpAndSettle();
  expect(find.byType(TrainPage), findsOneWidget);
  await reachAtLargerText(
    tester,
    carriedRow,
    page: TrainPage,
    what: 'the "Workout in progress" card',
  );
  await pumpUntilFound(tester, carriedRow);
  expect(
    find.text(
      'You started this on ${heroDateLine(yesterday)} and have not '
      'finished it.',
    ),
    findsOneWidget,
  );
  return yesterday;
}

/// Taps [button] on the card, brought onto the screen first at larger
/// text sizes.
Future<void> tapOnTheCard(
  WidgetTester tester,
  Finder button, {
  required String what,
}) async {
  await reachAtLargerText(tester, button, page: TrainPage, what: what);
  expect(button, findsOneWidget);
  await showAndTap(tester, button);
}

/// Waits, for up to ten seconds, until the file holds no workout for
/// [day].
Future<void> waitUntilNoWorkoutOn(WidgetTester tester, LocalDate day) async {
  for (var i = 0; i < 100 && await sessionOn(tester, day) != null; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(await sessionOn(tester, day), isNull);
  await tester.pumpAndSettle();
}
