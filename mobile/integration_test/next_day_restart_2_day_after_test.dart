import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_number_field.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_view_model.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart'
    show
        amenButton,
        devotionalBox,
        devotionalChecked,
        pumpUntil,
        readToTheEnd,
        showDevotionalBox;
import 'workout_restart_support.dart';

/// Second part of the next-day restart test. Run it after
/// `next_day_restart_1_first_day_test` has said Amen and left a workout in
/// progress, and the app's process has been stopped, on the same real day,
/// and with `--no-uninstall`, so that the third part finds what it leaves.
///
/// The app starts on the day after the first half's day. Today is a new,
/// unchecked day with the new date (decision Q9). Yesterday's Amen still
/// counts in the streak, and today's makes it two days (Q6). Train shows
/// the workout begun yesterday on its own card; it can still be logged and
/// finished, and finishing it checks the Workout box of the day it was
/// started on, not today's (review finding U2).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the day after: a new unchecked day, a streak that goes on, '
      'and yesterday’s workout finished from its card on Train', (
    tester,
  ) async {
    final clock = LaterDayClock(daysLater: 1);
    await startAppOn(tester, clock);
    final today = LocalDate.of(clock.now());
    final yesterday = today.addDays(-1);

    // The new process finds yesterday in the database file.
    final found = await sessionOn(tester, yesterday);
    expect(
      found,
      isNotNull,
      reason:
          'No workout is stored for the day before. Run '
          'next_day_restart_1_first_day_test first, with --no-uninstall, '
          'on the same real day.',
    );
    expect(found!.finished, isFalse);
    expect(await itemStored(tester, yesterday, DayItems.devotional), isTrue);

    // Decision Q9: a new day, with its own date, and nothing checked.
    expect(heroOf(tester).kicker, heroDateLine(today));
    expect(await itemStored(tester, today, DayItems.devotional), isFalse);
    await showDevotionalBox(tester);
    expect(devotionalChecked(tester), isFalse);
    // Decision Q6: a day that is not over does not break the streak.
    expect((await todaysHeader(tester)).note, streakLine(1));

    // Today's reading, and Amen: two days.
    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    await readToTheEnd(tester);
    await tester.tap(amenButton);
    await pumpUntil(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after Amen was saved',
    );
    // Where the day after is a rest day, Amen alone makes it a full day.
    await waitFor(
      tester,
      () =>
          ProviderScope.containerOf(
            tester.element(find.byType(MaterialApp)),
          ).read(todayViewModelProvider).value?.devotionalDone ??
          false,
      what: 'Today to know that the reading is done',
    );
    await closeFullDayDialog(tester);
    await showDevotionalBox(tester);
    await pumpUntil(
      tester,
      () => devotionalChecked(tester),
      what: 'the devotional box to be checked',
    );
    expect(await itemStored(tester, today, DayItems.devotional), isTrue);
    expect((await todaysHeader(tester)).note, streakLine(2));

    // Train: yesterday's workout has its own card, with the day it was
    // started on, and today is not "in progress".
    final carried = find.byKey(const ValueKey<String>('fs-train-carried-over'));
    await tester.tap(trainTab);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, carried);
    expect(find.byType(TrainPage), findsOneWidget);
    expect(
      find.text(
        'You started this on ${heroDateLine(yesterday)} and have not '
        'finished it.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<FsChevronRow>(carried).title, found.title);
    // Today's own day, by the default plan: the day after a Friday is the
    // optional fourth day, which is off; the day after a Monday or a
    // Wednesday has a session of its own, not started.
    if (today.weekday == DateTime.saturday) {
      expect(trainTodayRow, findsNothing);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('fs-train-message')),
            )
            .data,
        'Rest day. The optional 4th training day is off.',
      );
    } else {
      expect(trainTodayRow, findsOneWidget);
      expect(trainTodaySubtitle(tester), contains('Tap to open'));
      expect(trainTodaySubtitle(tester), isNot(contains('In progress')));
    }

    // The way back into it. It is yesterday's page, with what he typed.
    await tester.ensureVisible(carried);
    await tester.pumpAndSettle();
    await tester.tap(carried);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, workoutClock);
    expect(tester.widget<WorkoutPage>(find.byType(WorkoutPage)).day, yesterday);
    await showOnWorkoutPage(tester, repsField(0, 0));
    expect(shownIn(tester, repsField(0, 0)), enteredSets[0].$1);
    expect(shownIn(tester, weightField(0, 0)), enteredSets[0].$2);

    // The clock is the time since yesterday's Amen: about a day and more
    // (a day is 23 hours where the clocks went forward in it).
    expect(found.day, yesterday);
    // At larger text sizes the clock went up with the page's top when the
    // first set's box was shown. It is brought back before the time is
    // read, so the two are read together, as at the default size.
    await reachOnWorkoutPage(
      tester,
      workoutClock,
      what: 'the clock',
      fromTop: true,
    );
    final sinceStart = clock.now().toUtc().difference(found.startedAtUtc);
    final shown = clockSeconds(tester.widget<Text>(workoutClock).data!);
    expect(sinceStart.inHours, greaterThanOrEqualTo(23));
    expect((shown - sinceStart.inSeconds).abs(), lessThanOrEqualTo(5));

    // It can still be logged, past midnight, with no time limit.
    await typeNumber(tester, repsField(0, 1), enteredSets[1].$1);
    await typeNumber(tester, weightField(0, 1), enteredSets[1].$2);

    // Finish. The other sets are blank, so the app asks first.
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
    await expectNowhereOnWorkoutPage(
      tester,
      find.byType(FsNumberField),
      what: 'a number box',
    );
    expect(find.text('5 reps × 135 lb'), findsOneWidget);
    expect(find.text('4 reps × 137.5 lb'), findsOneWidget);

    // In the file: the session keeps the day it was started on, and that
    // day's Workout box is the one checked.
    final finished = (await sessionOn(tester, yesterday))!;
    expect(finished.finished, isTrue);
    expect(finished.id, found.id);
    expect(finished.day, yesterday);
    expect(await itemStored(tester, yesterday, DayItems.workout), isTrue);
    expect(await itemStored(tester, today, DayItems.workout), isFalse);
    expect(await sessionOn(tester, today), isNull);

    // Train no longer carries it over.
    await backFrom(tester, WorkoutPage);
    expect(find.byType(TrainPage), findsOneWidget);
    await pumpUntilGone(tester, carried);

    // Today's own Workout box is not checked by yesterday's workout.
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
    expect(box.checked, isFalse);
    expect(box.subtitle, isNot('Finished in Train'));
  });
}
