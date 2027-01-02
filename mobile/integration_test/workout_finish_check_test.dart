import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/design/fs_number_field.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_restart_support.dart';

/// The check before a workout is finished, on a device, in one process:
///
///     flutter test integration_test/workout_finish_check_test.dart -d <device>
///
/// Start with the app not installed; it ends by uninstalling the app. The
/// app starts on the next lifting day, like the workout restart test. See
/// `device_walk_support.dart`.
///
/// Before the start the page shows the plan with its RPE or RIR and the
/// button "Pray, then train". A tap outside the prayer does nothing. In
/// progress: a set with reps and no weight, on a lift that needs one, must
/// be fixed before he can finish; a set with a weight and no reps is
/// listed, and he may finish without it (decision 6 of 2026-11-13). The
/// summary says which set was not counted, nothing in it can be changed,
/// and Train and Today both show the workout as done.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a set with reps and no weight holds Finish up; a weight '
      'with no reps is listed as not counted, in the dialog and in the '
      'locked summary', (tester) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());
    expect(
      await sessionOn(tester, day),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'and run the test again.',
    );

    // Train, before anything is started: where the day stands, and the
    // session to open.
    await openTrain(tester);
    final status = find.byKey(const ValueKey<String>('fs-train-status'));
    expect(tester.widget<FsLabelCaps>(status).text, 'Ready to train');
    expect(trainTodaySubtitle(tester), contains('Tap to open'));

    // Before the start: the plan, with RPE or RIR in its prescriptions
    // (decision 4), and the start button's words (decision 5).
    await openTodaysWorkout(tester);
    expect(
      tester.widget<FsButton>(startWorkoutButton).label,
      'Pray, then train',
    );
    expect(find.textContaining('(RPE 7, rest 2 min)'), findsOneWidget);
    expect(find.byType(FsNumberField), findsNothing);
    final withRir = find.textContaining('(RIR 2, rest 60 sec)');
    // More than one lift of the day is prescribed this way: the first
    // one that comes into view is enough. The page builds only what is near
    // the screen, so it is dragged until one such row is built: `.first`
    // of a finder that finds nothing yet would throw, as it did at the
    // largest text sizes.
    final page = scrollableOf(WorkoutPage).first;
    // At larger text sizes the page is many screens long.
    final maxDrags = largerText(tester) ? 400 : 50;
    for (var i = 0; withRir.evaluate().isEmpty && i < maxDrags; i++) {
      final before = tester.state<ScrollableState>(page).position.pixels;
      await tester.drag(page, const Offset(0, -200));
      await tester.pump();
      // At the end of the list a drag moves nothing: no row is left to build.
      if (tester.state<ScrollableState>(page).position.pixels == before) break;
    }
    expect(
      withRir,
      findsWidgets,
      reason: 'no row with "(RIR 2, rest 60 sec)" in the whole plan',
    );
    await tester.ensureVisible(withRir.first);
    await tester.pumpAndSettle();
    await dragToTop(tester, scrollableOf(WorkoutPage));

    // Decision Q11: the prayer first. A tap outside its box does nothing.
    await showAndTap(tester, startWorkoutButton);
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    await tester.tapAt(const Offset(6, 120));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    expect(await sessionOn(tester, day), isNull);
    await showAndTap(tester, prayerAmenButton);
    await pumpUntilFound(tester, workoutClock);
    await pumpUntilFound(tester, repsField(0, 0));

    // Reps with no weight, on a lift that needs one: Finish is held up.
    await typeNumber(tester, repsField(0, 0), '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    final fix = find.byKey(const ValueKey<String>('fs-finish-fix'));
    await pumpUntilFound(tester, fix);
    expect(dialogTitle(tester), 'Fix this set first');
    expect(
      find.text(
        'A set with reps needs its weight before you finish. The sets to '
        'fix are outlined in red.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('fs-finish-anyway')),
      findsNothing,
    );
    await showAndTap(tester, fix);
    expect(find.byType(FsDialog), findsNothing);
    expect(lockedSummary, findsNothing);
    expect((await sessionOn(tester, day))!.finished, isFalse);

    // Fix it brings this required field into view on the phone. Do not
    // let the typing helper scroll to it before checking the landing.
    await tester.pumpAndSettle();
    expect(weightField(0, 0).hitTestable(), findsOneWidget);
    await dragToTop(tester, scrollableOf(WorkoutPage));
    await typeNumber(tester, weightField(0, 0), '135');
    await typeNumber(tester, weightField(0, 1), '140');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    // Now he is told which sets will not be counted, and may go back.
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    final back = find.byKey(const ValueKey<String>('fs-finish-back'));
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    await pumpUntilFound(tester, anyway);
    expect(dialogTitle(tester), 'Some sets will not be counted');
    expect(find.textContaining('a weight but no reps'), findsWidgets);
    // At larger text sizes the dialog's buttons can be below its fold.
    await showAndTap(tester, back);
    expect(find.byType(FsDialog), findsNothing);
    expect(lockedSummary, findsNothing);
    expect((await sessionOn(tester, day))!.finished, isFalse);

    // Review the second set, leaving both entered weights alone.
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, anyway);
    await showAndTap(tester, find.textContaining('a weight but no reps').first);
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
    expect(repsField(0, 1).hitTestable(), findsOneWidget);
    final reviewing = (await sessionOn(tester, day))!;
    expect(reviewing.finished, isFalse);
    expect(reviewing.exercises.first.sets[1].weightLb, 140);
    expect(reviewing.exercises.first.sets[1].reps, isNull);

    // Finish without them.
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, anyway);
    await showAndTap(tester, anyway);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, lockedSummary);

    // The summary: the set that counted, the one that did not and why,
    // and nothing left to type in.
    expect(find.byType(FsNumberField), findsNothing);
    expect(find.text('5 reps × 135 lb'), findsOneWidget);
    expect(find.text('Not counted: 140 lb, no reps'), findsOneWidget);
    expect(finishWorkoutButton, findsNothing);
    final finished = (await sessionOn(tester, day))!;
    expect(finished.finished, isTrue);
    expect(await itemStored(tester, day, DayItems.workout), isTrue);

    // Train says the day is done, and opens the same locked summary.
    await backFrom(tester, WorkoutPage);
    expect(find.byType(TrainPage), findsOneWidget);
    await pumpUntilFound(tester, status);
    await waitFor(
      tester,
      () => tester.widget<FsLabelCaps>(status).text == 'Workout complete',
      what: 'Train to say "Workout complete"',
    );
    expect(trainTodaySubtitle(tester), contains('Finished · Tap to view'));
    await showAndTap(tester, trainTodayRow);
    await pumpUntilFound(tester, lockedSummary);
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(find.byType(FsNumberField), findsNothing);
    expect(startWorkoutButton, findsNothing);

    // The Workout box on Today has checked itself.
    await tester.tap(todayTab);
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);
    await tester.scrollUntilVisible(
      workoutBox,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    await tester.pumpAndSettle();
    final box = tester.widget<FsBoxRow>(workoutBox);
    expect(box.checked, isTrue);
    expect(box.subtitle, 'Finished in Train');
    // The ring and the Body line count it; the other two lines do not.
    expect(await ringDone(tester), 1);
    expect(await panelCount(tester, 'Body'), '1 of 4');
    expect(await panelCount(tester, 'Spirit'), '0 of 2');
    expect(await panelCount(tester, 'Brotherhood'), '0 of 1');
    await tester.scrollUntilVisible(
      workoutBox,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    await tester.pumpAndSettle();

    // A tap on the box does not uncheck it: it opens Train.
    await tester.tap(workoutBox);
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(TodayPage), findsNothing);
    expect(await itemStored(tester, day, DayItems.workout), isTrue);
  });
}

/// The title of the dialog on screen.
String dialogTitle(WidgetTester tester) =>
    tester.widget<FsDialog>(find.byType(FsDialog)).title;
