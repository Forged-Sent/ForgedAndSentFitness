import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'last_time_moved_restart_1_wednesday_test.dart'
    show daysToTheSecondHalf, numberFor, weightFor;
import 'last_time_restart_1_this_week_test.dart' show lastTime;
import 'workout_restart_support.dart';

/// Second half of the "last time, by movement" restart test. Run it after
/// `last_time_moved_restart_1_wednesday_test` has finished that
/// Wednesday's session and the app's process has been stopped, on the
/// same real day.
///
/// The app starts 58 days later, on a Friday. Its session shares a lift
/// with that Wednesday's at another place in the list. Beside that lift's
/// sets stand the numbers he logged for **it** that Wednesday, not the
/// numbers of whatever stood at the same place; and a lift he did not do
/// then has nothing beside it, also where another lift stood at its place.
///
/// Only lifts counted in reps are looked at. The page shows last time's
/// value for those alone; a set counted in seconds has none beside it.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Weeks later: a lift that has moved in the list shows its '
      'own numbers from the first day, not those of the place it now has', (
    tester,
  ) async {
    final clock = OnWeekdayClock(
      DateTime.wednesday,
      daysLater: daysToTheSecondHalf,
    );
    await startAppOn(tester, clock);
    final today = LocalDate.of(clock.now());
    expect(today.weekday, DateTime.friday);

    final first = await sessionOn(tester, today.addDays(-daysToTheSecondHalf));
    expect(
      first,
      isNotNull,
      reason:
          'No workout is stored for the Wednesday 58 days before. Run '
          'last_time_moved_restart_1_wednesday_test first, with '
          '--no-uninstall, on the same real day.',
    );
    expect(first!.finished, isTrue);

    await openTodaysWorkout(tester);
    await showAndTap(tester, startWorkoutButton);
    await showAndTap(tester, prayerAmenButton);
    await pumpUntilFound(tester, workoutClock);
    final later = (await sessionOn(tester, today))!;

    // Where each of the first day's lifts counted in reps stood.
    final placeOnTheFirstDay = <String, int>{
      for (var e = 0; e < first.exercises.length; e++)
        if (first.exercises[e].measure == SetMeasure.reps)
          first.exercises[e].movementId: e,
    };
    SessionExercise at(int place) => later.exercises[place];

    var moved = 0;
    var fresh = 0;
    var freshWhereALiftStood = 0;
    for (var e = 0; e < later.exercises.length; e++) {
      if (at(e).measure != SetMeasure.reps) continue;
      final was = placeOnTheFirstDay[at(e).movementId];
      for (var s = 0; s < at(e).sets.length; s++) {
        await showOnWorkoutPage(tester, repsField(e, s));
        if (was == null || s >= first.exercises[was].sets.length) {
          // Not done on the first day (or not this set of it): nothing beside
          // it, whatever stood at this place then.
          expect(
            lastTime(e, s),
            findsNothing,
            reason:
                '"${at(e).name}", set ${s + 1}, was not logged on the first day',
          );
        } else {
          // The first day's numbers for this lift, from the place it had: the
          // weight typed for that place where the lift takes one, and the
          // reps typed for that place and set.
          final loaded = first.exercises[was].weightMode == WeightMode.required;
          expect(
            tester.widget<Text>(lastTime(e, s)).data,
            loaded
                ? '${weightFor(was)}×${numberFor(was, s)}'
                : '${numberFor(was, s)}',
            reason:
                '"${at(e).name}" stands at place $e today and stood at '
                'place $was on the first day',
          );
        }
      }
      if (was == null) {
        fresh++;
        if (e < first.exercises.length &&
            first.exercises[e].measure == SetMeasure.reps) {
          freshWhereALiftStood++;
        }
      } else if (was != e) {
        moved++;
      }
    }

    // The test means something only if the plan really moves a lift
    // between the two days, and puts a new one where another stood:
    // a lookup by place would show that one's numbers beside the new lift.
    expect(
      moved,
      greaterThanOrEqualTo(1),
      reason:
          'No lift of the first day\'s session stands at another place in '
          'this one. The program has changed: choose another pair of '
          'days.',
    );
    expect(fresh, greaterThanOrEqualTo(1));
    expect(freshWhereALiftStood, greaterThanOrEqualTo(1));
  });
}
