import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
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

/// First part of the next-day restart test: what one day leaves for the
/// days after it (decisions Q9 and Q6, review finding U2, and the rest
/// day rule of 2026-11-21). Three parts, each a new process:
///
///     flutter test integration_test/next_day_restart_1_first_day_test.dart -d <device> --no-uninstall
///     flutter test integration_test/next_day_restart_2_day_after_test.dart -d <device> --no-uninstall
///     flutter test integration_test/next_day_restart_3_rest_day_test.dart -d <device>
///
/// Start with the app not installed, and run all three on the same real
/// day. The third part uninstalls the app. See `device_walk_support.dart`.
///
/// **The clock.** This part starts the app on the next lifting day, the
/// second on the day after that, and the third on the Sunday of that
/// week. No device's date is moved.
///
/// On the first day he reads the reading and says Amen. He opens today's
/// workout: "Not now" on the prayer starts nothing, Amen starts it, and he
/// logs one set. The test runner then stops the app's process with the
/// workout in progress.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the first day: Amen on the reading, and a workout started '
      'and left in progress', (tester) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());

    // Today shows the day the app's clock is on.
    expect(heroOf(tester).kicker, heroDateLine(day));
    expect(
      await sessionOn(tester, day),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'and run both halves again.',
    );

    // The reading, to its end, and Amen.
    await showDevotionalBox(tester);
    expect(devotionalChecked(tester), isFalse);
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
    await showDevotionalBox(tester);
    await pumpUntil(
      tester,
      () => devotionalChecked(tester),
      what: 'the devotional box to be checked',
    );
    expect(await itemStored(tester, day, DayItems.devotional), isTrue);
    expect((await todaysHeader(tester)).note, streakLine(1));

    // Today's workout. Decision Q11: the prayer first, and "Not now"
    // closes it and starts nothing.
    await openTodaysWorkout(tester);
    expect(startWorkoutButton, findsOneWidget);
    await showAndTap(tester, startWorkoutButton);
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    final notNow = find.byKey(const ValueKey<String>('fs-prayer-not-now'));
    await showAndTap(tester, notNow);
    expect(find.byType(WorkoutPrayerDialog), findsNothing);
    expect(await sessionOn(tester, day), isNull);
    expect(startWorkoutButton, findsOneWidget);
    expect(workoutClock, findsNothing);

    // Amen starts it, and the start that is stored is the moment of the
    // tap: the clock on the page, here and after a restart, counts from it.
    await showAndTap(tester, startWorkoutButton);
    // He reads the prayer for a few seconds, so that the moment it opened
    // and the moment of Amen can be told apart.
    await tester.pump(const Duration(seconds: 4));
    final beforeAmen = clock.now().toUtc();
    await showAndTap(tester, prayerAmenButton);
    expect(find.byType(WorkoutPrayerDialog), findsNothing);
    await pumpUntilFound(tester, workoutClock);
    final afterAmen = clock.now().toUtc();
    await pumpUntilFound(tester, repsField(0, 0));
    final startedAt = (await sessionOn(tester, day))!.startedAtUtc;
    expect(
      startedAt.isBefore(beforeAmen.subtract(const Duration(seconds: 1))),
      isFalse,
      reason: 'stored start $startedAt, Amen tapped after $beforeAmen',
    );
    expect(
      startedAt.isAfter(afterAmen.add(const Duration(seconds: 1))),
      isFalse,
      reason: 'stored start $startedAt, clock shown by $afterAmen',
    );

    // The clock on the page runs: three real seconds later it shows
    // about three seconds more.
    final shownFirst = clockSeconds(tester.widget<Text>(workoutClock).data!);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    final shownLater = clockSeconds(tester.widget<Text>(workoutClock).data!);
    expect(shownLater - shownFirst, inInclusiveRange(2, 5));

    // One set of the first lift, and the workout is left in progress.
    await typeNumber(tester, repsField(0, 0), enteredSets[0].$1);
    await typeNumber(tester, weightField(0, 0), enteredSets[0].$2);
    final session = (await sessionOn(tester, day))!;
    expect(session.finished, isFalse);
    expect(session.day, day);
    expect(session.exercises.first.sets.first.reps, 5);
    expect(session.exercises.first.sets.first.weightLb, 135);
    expect(await itemStored(tester, day, DayItems.workout), isFalse);
    expect(find.byType(WorkoutPage), findsOneWidget);
  });
}
