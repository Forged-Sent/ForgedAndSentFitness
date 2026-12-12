import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'rest_restart_support.dart';
import 'workout_restart_support.dart';

/// First half of the rest restart test. See `rest_restart_support.dart`
/// for how the two halves are run.
///
/// He starts today's workout, sets the first lift's rest to ten minutes,
/// the most it takes, and starts it. The test runner then stops the app's
/// process with the rest running.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a rest of ten minutes is started and left running', (
    tester,
  ) async {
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

    // Up to the upper limit, ten minutes, where "+15" does nothing.
    await showOnWorkoutPage(tester, restTime);
    for (var i = 0; i < 45 && restLeft(tester) < 600; i++) {
      final before = restLeft(tester);
      await pressRest(tester, restMore);
      await waitFor(
        tester,
        () => restLeft(tester) > before,
        what: 'the timer to gain 15 seconds from $before',
      );
    }
    expect(restShown(tester), '10:00');
    await pressRest(tester, restMore);
    await tester.pump(const Duration(seconds: 1));
    expect(restShown(tester), '10:00');

    // Start it. The store holds the moment it counts down to.
    // ignore: avoid_print
    print(
      'DEVICE TEST: the first rest is about to start. The phone may ask '
      'to allow notifications; this test needs no answer.',
    );
    await pressRest(tester, restGo);
    await waitFor(
      tester,
      () => restGoLabel(tester) == 'Pause',
      what: 'a running rest',
    );
    final ends = (await sessionOn(tester, day))!.exercises.first.restEndsAtUtc;
    expect(ends, isNotNull);
    final stored = ends!.difference(clock.now().toUtc()).inSeconds;
    expect(stored, inInclusiveRange(590, 600));
    expect((stored - restLeft(tester)).abs(), lessThanOrEqualTo(3));

    // Left for the second half, which must find this very moment in the
    // database when a new process opens it.
    await (await restEndNote()).writeAsString(
      ends.toUtc().toIso8601String(),
      flush: true,
    );
  });
}
