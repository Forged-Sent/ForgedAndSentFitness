import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_restart_support.dart';

/// First half of the "last time" restart test (review finding U3).
///
///     flutter test integration_test/last_time_restart_1_this_week_test.dart -d <device> --no-uninstall
///     flutter test integration_test/last_time_restart_2_next_week_test.dart -d <device>
///
/// Start with the app not installed, and run both on the same real day.
/// The second half uninstalls the app. See `device_walk_support.dart`.
///
/// **The clock.** This half starts the app on the next lifting day; the
/// second half starts it seven days after that, when the plan brings the
/// same lift round again. No device's date is moved.
///
/// He starts today's workout, logs the first two sets of the first lift,
/// leaves its third set empty, and finishes. The test runner then stops
/// the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('this week: two sets of the first lift logged, the third '
      'left empty, and the workout finished', (tester) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());
    expect(
      await sessionOn(tester, day),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'and run both halves again.',
    );

    await openTodaysWorkout(tester);
    await showAndTap(tester, startWorkoutButton);
    await showAndTap(tester, prayerAmenButton);
    await pumpUntilFound(tester, workoutClock);
    await pumpUntilFound(tester, repsField(0, 0));

    // A new man has no earlier workout: nothing stands under a set's
    // number yet.
    expect(lastTime(0, 0), findsNothing);

    for (var set = 0; set < enteredSets.length; set++) {
      await typeNumber(tester, repsField(0, set), enteredSets[set].$1);
      await typeNumber(tester, weightField(0, set), enteredSets[set].$2);
    }

    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    await pumpUntilFound(tester, anyway);
    // At the largest text sizes it is below the foot of the dialog.
    await bringIntoView(tester, anyway);
    await tester.tap(anyway);
    await tester.pumpAndSettle();
    // At larger text sizes the summary can be off the screen after Finish.
    await reachOnWorkoutPage(
      tester,
      lockedSummary,
      what: 'the locked summary',
      fromTop: true,
    );
    await pumpUntilFound(tester, lockedSummary);

    final session = (await sessionOn(tester, day))!;
    expect(session.finished, isTrue);
    final lift = session.exercises.first;
    expect(
      lift.sets.map((s) => (s.reps, s.weightLb)).take(3),
      <(int?, double?)>[(5, 135), (4, 137.5), (null, null)],
    );
    expect(await itemStored(tester, day, DayItems.workout), isTrue);
  });
}

/// Last time's value, under the number of one set.
Finder lastTime(int exercise, int set) =>
    find.byKey(ValueKey<String>('fs-last-$exercise-$set'));
