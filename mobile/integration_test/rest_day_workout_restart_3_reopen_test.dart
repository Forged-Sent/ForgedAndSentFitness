import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'rest_day_workout_support.dart';
import 'workout_restart_support.dart';

/// Third part of the rest-day workout test. See
/// `rest_day_workout_support.dart` for the three parts and how they are
/// run; this one is run last, without `--no-uninstall`, and uninstalls the
/// app.
///
/// The app was killed after the second part finished the fourth day's
/// workout. A new process, on the same Saturday, finds the workout
/// finished, with the set the second part logged, and the Workout box
/// still not checked: Today reads "Rest day" and counts six boxes, Train's
/// card says "Rest day" and leads to the finished workout, whose locked
/// summary shows the set, and Saturday's row in "Your week" has no check.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after a kill and reopen the fourth day\'s workout is '
      'finished, and Today\'s Workout box still reads "Rest day" and is '
      'not checked', (tester) async {
    final clock = saturdayClock();
    await startAppOn(tester, clock);
    final saturday = LocalDate.of(clock.now());
    expect(saturday.weekday, DateTime.saturday);

    final finished = await sessionOn(tester, saturday);
    expect(
      finished,
      isNotNull,
      reason:
          'No workout is stored for Saturday. Run the first two parts '
          'first, each with --no-uninstall, on the same real day.',
    );
    expect(finished!.finished, isTrue);
    expect(finished.title, optionalTitle);
    // The set he logged in the second part is in the file.
    final kept = finished.exercises.first.sets.first;
    expect((kept.reps, kept.weightLb), (8, 35.0));

    await expectRestDayBox(tester, saturday);

    await openTrainOnRestDay(tester);
    await pumpUntilFound(tester, trainTodayRow);
    expect(optionalWorkoutButton, findsNothing);
    expect(
      tester.widget<FsChevronRow>(trainTodayRow).subtitle,
      'Optional · 45 min · Finished · Tap to view',
    );
    expect(tester.widget<FsChevronRow>(trainTodayRow).mark, FsRowMark.chevron);

    final row = find.byKey(ValueKey<String>('fs-week-${saturday.iso}'));
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: scrollableOf(TrainPage).first,
    );
    await tester.pumpAndSettle();
    final week = tester.widget<FsChevronRow>(row);
    expect(week.title, 'Rest day');
    expect(week.mark, FsRowMark.none);
    expect(week.onTap, isNull);

    // Reading Saturday's row scrolled the card above the viewport.
    // Bring it back before opening the finished workout on its summary.
    await tester.ensureVisible(trainTodayRow);
    await tester.pumpAndSettle();
    expect(trainTodayRow.hitTestable(), findsOneWidget);
    await openTodaysWorkout(tester);
    await reachOnWorkoutPage(
      tester,
      lockedSummary,
      what: 'the locked summary',
      fromTop: true,
    );
    await pumpUntilFound(tester, lockedSummary);
    expect(find.text(loggedSetLine), findsOneWidget);
    expect(find.byType(WorkoutPage), findsOneWidget);
  });
}
