import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_section_head.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'last_time_restart_1_this_week_test.dart' show lastTime;
import 'workout_restart_support.dart';

/// Second half of the "last time" restart test. Run it after
/// `last_time_restart_1_this_week_test` has finished a workout and the
/// app's process has been stopped, on the same real day.
///
/// The app starts seven days later, on the same weekday of the plan's next
/// week, which holds the same lift with another prescription. Last week's
/// values stand beside the same sets, found by the movement (review
/// finding U3): the set he left empty has nothing beside it. Last week's
/// finished workout does not check this week's Workout box.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a week later: last week’s values stand beside the same '
      'sets of the same lift', (tester) async {
    final clock = LaterDayClock(daysLater: 7);
    await startAppOn(tester, clock);
    final today = LocalDate.of(clock.now());
    final lastWeek = today.addDays(-7);

    final before = await sessionOn(tester, lastWeek);
    expect(
      before,
      isNotNull,
      reason:
          'No workout is stored for seven days before. Run '
          'last_time_restart_1_this_week_test first, with --no-uninstall, '
          'on the same real day.',
    );
    expect(before!.finished, isTrue);

    // A new day: the Workout box is today's, and unchecked.
    expect(await itemStored(tester, today, DayItems.workout), isFalse);
    await tester.scrollUntilVisible(
      workoutBox,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FsBoxRow>(workoutBox).checked, isFalse);

    // Train: this week, Monday to Sunday, and today's session is the same
    // workout as last week's, not yet started.
    await openTrain(tester);
    final monday = today.addDays(1 - today.weekday);
    final weekRows = tester
        .widgetList<FsChevronRow>(
          find.byWidgetPredicate((Widget widget) {
            final key = widget.key;
            return widget is FsChevronRow &&
                key is ValueKey<String> &&
                key.value.startsWith('fs-week-');
          }),
        )
        .toList();
    // Seven rows, Monday first and Sunday last, each named for its day.
    expect(
      weekRows.map((FsChevronRow row) => (row.key! as ValueKey<String>).value),
      <String>[for (var i = 0; i < 7; i++) 'fs-week-${monday.addDays(i).iso}'],
    );
    var above = double.negativeInfinity;
    for (var i = 0; i < 7; i++) {
      final date = monday.addDays(i);
      expect(weekRows[i].semanticLabel, startsWith('${heroDateLine(date)}: '));
      final top = tester
          .getTopLeft(find.byKey(ValueKey<String>('fs-week-${date.iso}')))
          .dy;
      expect(top, greaterThan(above), reason: 'the row for ${date.iso}');
      above = top;
    }
    // Under the heading "Your week", each row shows its weekday and its
    // day of the month.
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is FsSectionHead && widget.title == 'Your week',
      ),
      findsOneWidget,
    );
    const weekdays = <String>['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    for (var i = 0; i < 7; i++) {
      final date = monday.addDays(i);
      final row = find.byKey(ValueKey<String>('fs-week-${date.iso}'));
      expect(
        find.descendant(of: row, matching: find.text(weekdays[i])),
        findsOneWidget,
        reason: 'the weekday on the row for ${date.iso}',
      );
      expect(
        find.descendant(of: row, matching: find.text('${date.day}')),
        findsOneWidget,
        reason: 'the day of the month on the row for ${date.iso}',
      );
    }
    expect(tester.widget<FsChevronRow>(trainTodayRow).title, before.title);
    expect(trainTodaySubtitle(tester), contains('Tap to open'));

    // Start it. The first lift is the same movement as last week's.
    await tester.tap(trainTodayRow);
    await tester.pumpAndSettle();
    // At larger text sizes the page's top can fill the screen, and the list
    // has not built the button below it: brought onto the screen first, as
    // openTodaysWorkout does. At the default size this does nothing.
    await reachStartAtLargerText(tester);
    await pumpUntilFound(tester, startWorkoutButton);
    await showAndTap(tester, startWorkoutButton);
    await showAndTap(tester, prayerAmenButton);
    await pumpUntilFound(tester, workoutClock);
    await pumpUntilFound(tester, repsField(0, 0));
    final session = (await sessionOn(tester, today))!;
    expect(
      session.exercises.first.movementId,
      before.exercises.first.movementId,
    );

    // Last week's weight and reps under each set's number; nothing under
    // the set he left empty.
    await showOnWorkoutPage(tester, lastTime(0, 0));
    expect(tester.widget<Text>(lastTime(0, 0)).data, '135×5');
    expect(tester.widget<Text>(lastTime(0, 1)).data, '137.5×4');
    expect(lastTime(0, 2), findsNothing);
    // A screen reader hears what it is.
    expect(
      tester.widget<Text>(lastTime(0, 0)).semanticsLabel,
      startsWith('Last time '),
    );

    // This week's boxes are empty: last week's values are not typed in.
    expect(shownIn(tester, repsField(0, 0)), '');
    expect(shownIn(tester, weightField(0, 0)), '');
  });
}
