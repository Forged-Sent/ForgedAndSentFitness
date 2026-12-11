import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_restart_support.dart';

/// First half of the "last time, by movement" restart test (review
/// finding U3: last time's values are found by the movement, never by
/// where the exercise stood in the plan).
///
///     flutter test integration_test/last_time_moved_restart_1_wednesday_test.dart -d <device> --no-uninstall
///     flutter test integration_test/last_time_moved_restart_2_later_friday_test.dart -d <device>
///
/// Start with the app not installed, and run both on the same real day.
/// The second half uninstalls the app. See `device_walk_support.dart`.
///
/// **The clock.** This half starts the app on the next Wednesday, which
/// a new install makes the first Wednesday of the Forged program, and the
/// second half 58 days later, on the Friday of its ninth week. That is the
/// nearest pair of training days in the program on which a lift counted in
/// reps stands at another place in the list. (The optional Saturday
/// session is switched off, and the recovery days share only movements
/// counted in seconds.) No device's date is moved.
///
/// He does Wednesday's session and logs every set with a number of its
/// own, so that each place in the list holds something different, and
/// finishes. The test runner then stops the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Wednesday: every set of the session logged with a number of '
      'its own, and the session finished', (tester) async {
    final clock = OnWeekdayClock(DateTime.wednesday);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());
    expect(day.weekday, DateTime.wednesday);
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

    // Every set gets its own number of reps: the first exercise's sets
    // 21, 22, 23, the second's 31, 32, 33, and so on. A lift that needs a
    // weight gets one that tells its place too. An exercise that is only
    // ticked has nothing to type.
    final started = (await sessionOn(tester, day))!;
    var typed = 0;
    for (var e = 0; e < started.exercises.length; e++) {
      final exercise = started.exercises[e];
      if (exercise.measure == SetMeasure.tick) continue;
      for (var s = 0; s < exercise.sets.length; s++) {
        await typeNumber(tester, repsField(e, s), '${numberFor(e, s)}');
        if (exercise.weightMode == WeightMode.required) {
          await typeNumber(tester, weightField(e, s), '${weightFor(e)}');
        }
        typed++;
      }
    }
    expect(typed, greaterThanOrEqualTo(4));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    // With every counted set logged the app may finish at once, or ask
    // about an exercise that is only ticked.
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    for (var i = 0; i < 30; i++) {
      if (anyway.evaluate().isNotEmpty) {
        // At the largest text sizes it is below the foot of the dialog.
        await bringIntoView(tester, anyway);
        await tester.tap(anyway);
        await tester.pumpAndSettle();
        break;
      }
      if ((await sessionOn(tester, day))!.finished) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 100; i++) {
      if ((await sessionOn(tester, day))!.finished) break;
      await tester.pump(const Duration(milliseconds: 100));
    }

    final session = (await sessionOn(tester, day))!;
    expect(session.finished, isTrue);
    for (var e = 0; e < session.exercises.length; e++) {
      final exercise = session.exercises[e];
      if (exercise.measure == SetMeasure.tick) continue;
      expect(exercise.sets.map((s) => s.reps), <int>[
        for (var s = 0; s < exercise.sets.length; s++) numberFor(e, s),
      ], reason: 'the reps the file holds for "${exercise.name}"');
      if (exercise.weightMode == WeightMode.required) {
        expect(
          exercise.sets.map((s) => s.weightLb),
          everyElement(weightFor(e).toDouble()),
          reason: 'the weight the file holds for "${exercise.name}"',
        );
      }
    }
  });
}

/// The number typed into set [set] of the exercise at place [exercise]:
/// different for every place and every set.
int numberFor(int exercise, int set) => 10 * (exercise + 2) + set + 1;

/// The weight in pounds typed for every set of a loaded lift at place
/// [exercise]: different for every place.
int weightFor(int exercise) => 105 + 5 * exercise;

/// How many days after the first half the second half starts the app.
const int daysToTheSecondHalf = 58;
