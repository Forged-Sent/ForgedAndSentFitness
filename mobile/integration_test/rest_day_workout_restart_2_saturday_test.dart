import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'rest_day_workout_support.dart';
import 'workout_restart_support.dart';

/// Second part of the rest-day workout test. See
/// `rest_day_workout_support.dart` for the three parts and how they are
/// run; this one is run with `--no-uninstall`, after the first.
///
/// The app starts on the Saturday after the first part's Friday: the
/// optional fourth day of the plan the first part stored, which is off.
/// Today's Workout box reads "Rest day". Train's first card still says
/// "Rest day" and its line, and under the line has a small button, "Do the
/// optional workout", which opens the day's workout. Its start is the
/// small button too; the prayer comes first, and Amen starts it. He logs
/// one set, which is in the file at once, and finishes; the locked summary
/// shows the set. Before, during and after, the box reads "Rest day", is
/// not checked, and is not counted, on the screen and in the file.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('on the optional fourth day while it is off he starts its '
      'workout from the small button and finishes it, and Today\'s Workout '
      'box still reads "Rest day" and is not checked', (tester) async {
    final clock = saturdayClock();
    await startAppOn(tester, clock);
    final saturday = LocalDate.of(clock.now());
    expect(saturday.weekday, DateTime.saturday);

    final store = storeOf(tester);
    expect(
      await store.workouts.watchPlan(store.ownerId).first,
      isNotNull,
      reason:
          'No plan is stored. Run rest_day_workout_restart_1_friday_test '
          'first, with --no-uninstall, on the same real day.',
    );
    expect(await sessionOn(tester, saturday), isNull);

    // Before.
    await expectRestDayBox(tester, saturday);

    // Train: the card as on any rest day, and the small button.
    await openTrainOnRestDay(tester);
    expect(trainTodayRow, findsNothing);
    expect(tester.widget<Text>(trainMessage).data, offDayLine);
    await reachAtLargerText(
      tester,
      optionalWorkoutButton,
      page: TrainPage,
      what: 'the button "Do the optional workout"',
    );
    expect(optionalWorkoutButton, findsOneWidget);
    final button = tester.widget<FsButton>(optionalWorkoutButton);
    expect(button.variant, FsButtonVariant.mini);
    expect(button.label, 'Do the optional workout');
    await tester.tap(optionalWorkoutButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.byType(WorkoutPage));

    // The day's workout page: the program's workout for the day, the line
    // that says it is optional and checks no box, and the small start.
    await reachStartAtLargerText(tester);
    expect(startWorkoutButton, findsOneWidget);
    expect(
      tester.widget<FsButton>(startWorkoutButton).variant,
      FsButtonVariant.mini,
    );
    expect(restDayNotice, findsOneWidget);
    expect(find.text(workoutRestDayNotice), findsOneWidget);
    expect(find.text(optionalTitle.toUpperCase()), findsOneWidget);

    // Decision Q11: the prayer first; Amen starts the workout.
    await tester.tap(startWorkoutButton);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    await tester.ensureVisible(prayerAmenButton);
    await tester.pumpAndSettle();
    await tester.tap(prayerAmenButton);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPrayerDialog), findsNothing);
    await pumpUntilFound(tester, workoutClock);

    final started = await sessionOn(tester, saturday);
    expect(started, isNotNull);
    expect(started!.title, optionalTitle);
    expect(started.sessionType, 'Optional');
    expect(started.finished, isFalse);
    expect(await itemStored(tester, saturday, 'workout'), isFalse);

    // During: Train still says "Rest day", and its card leads back in.
    await backFrom(tester, WorkoutPage);
    await openTrainOnRestDay(tester);
    await pumpUntilFound(tester, trainTodayRow);
    expect(optionalWorkoutButton, findsNothing);
    expect(
      tester.widget<FsChevronRow>(trainTodayRow).subtitle,
      'Optional · 45 min · In progress · Tap to continue',
    );
    await expectRestDayBox(tester, saturday);

    // He logs one set, and it is in the file at once.
    await openTodaysWorkout(tester);
    await pumpUntilFound(tester, workoutClock);
    await reachOnWorkoutPage(
      tester,
      repsField(0, 0),
      what: "the first set's reps box",
    );
    await pumpUntilFound(tester, repsField(0, 0));
    await typeNumber(tester, repsField(0, 0), loggedSet.$1);
    await typeNumber(tester, weightField(0, 0), loggedSet.$2);
    final logged = (await sessionOn(tester, saturday))!;
    expect(logged.finished, isFalse);
    final first = logged.exercises.first.sets.first;
    expect((first.reps, first.weightLb), (8, 35.0));

    // He finishes. The other sets are blank, so the app asks first.
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    expect(anyway, findsOneWidget);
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

    expect(find.text(loggedSetLine), findsOneWidget);

    // After: finished in the file with the set, and the box is not
    // checked.
    final finished = (await sessionOn(tester, saturday))!;
    final kept = finished.exercises.first.sets.first;
    expect((kept.reps, kept.weightLb), (8, 35.0));
    expect(finished.finished, isTrue);
    expect(finished.id, started.id);
    expect(await itemStored(tester, saturday, 'workout'), isFalse);

    await backFrom(tester, WorkoutPage);
    await openTrainOnRestDay(tester);
    await pumpUntilFound(tester, trainTodayRow);
    expect(
      tester.widget<FsChevronRow>(trainTodayRow).subtitle,
      'Optional · 45 min · Finished · Tap to view',
    );
    expect(tester.widget<FsLabelCaps>(trainStatus).text, 'Rest day');
    await expectRestDayBox(tester, saturday);
  });
}
