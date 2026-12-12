import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'midnight_support.dart';
import 'workout_restart_support.dart';

/// Midnight passes between opening a day's workout and Amen, on a device.
/// See `midnight_support.dart` for the clock and how this is run.
///
/// A little before midnight on a lifting day he opens today's workout and
/// taps "Pray, then train". He waits on the prayer until the day has
/// changed, and then says Amen. Nothing is started, for the old day or
/// the new one, and the page says: "It is a new day. Open today's workout
/// from Train." Train then shows the new day.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('midnight between opening the workout and Amen: nothing is '
      'started, and the page says it is a new day', (tester) async {
    final clock = BeforeMidnightClock(secondsBefore: 45, onLiftingDay: true);
    final day = clock.firstDay;
    final next = day.addDays(1);
    await startAppOn(tester, clock);
    expect(heroOf(tester).kicker, heroDateLine(day));

    // The lifting day's workout, and the prayer.
    await openTodaysWorkout(tester);
    expect(tester.widget<WorkoutPage>(find.byType(WorkoutPage)).day, day);
    await showAndTap(tester, startWorkoutButton);
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    expect(
      LocalDate.of(clock.now()),
      day,
      reason:
          'Midnight came before the prayer was open. The device was too '
          'slow for this run: run the test again.',
    );

    // He waits on the prayer until the day has changed, then says Amen.
    await waitForMidnight(tester, clock, day);
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    await showAndTap(tester, prayerAmenButton);
    final newDay = find.byKey(const ValueKey<String>('fs-workout-new-day'));
    await pumpUntilFound(tester, newDay);

    // Nothing is started, for either day, and the page says why.
    expect(find.byType(WorkoutPrayerDialog), findsNothing);
    expect(
      find.descendant(of: newDay, matching: find.text(workoutNewDayNotice)),
      findsOneWidget,
    );
    expect(workoutClock, findsNothing);
    expect(await sessionOn(tester, day), isNull);
    expect(await sessionOn(tester, next), isNull);

    // Train shows the new day.
    await backFrom(tester, WorkoutPage);
    expect(find.byType(TrainPage), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is FsLabelCaps && widget.text == heroDateLine(next),
      ),
      findsWidgets,
    );
  });
}
