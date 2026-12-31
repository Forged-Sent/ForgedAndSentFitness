import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/rest_alerts.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'rest_restart_support.dart';
import 'workout_restart_support.dart';

/// Second half of the rest restart test. Run it after
/// `rest_restart_1_start_test` has left a rest of ten minutes running and
/// the app's process has been stopped, within those ten minutes. See
/// `rest_restart_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the app was killed and started again, the rest is '
      'still running and counts down to the same stored moment', (
    tester,
  ) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());

    // The new process finds the running rest in the database file.
    final found = await sessionOn(tester, day);
    expect(
      found,
      isNotNull,
      reason:
          'No workout is stored for this day. Run rest_restart_1_start_test '
          'first, with --no-uninstall, on the same day.',
    );
    final ends = found!.exercises.first.restEndsAtUtc;
    expect(
      ends,
      isNotNull,
      reason: 'No rest is stored as running. Run the first half again.',
    );
    // It is the moment the first half stored, to the millisecond: starting
    // the app again did not start the rest again or move its end.
    final note = await restEndNote();
    expect(
      note.existsSync(),
      isTrue,
      reason:
          'The first half left no note of when its rest ends. Run '
          'rest_restart_1_start_test first, with --no-uninstall.',
    );
    expect(ends, DateTime.parse(await note.readAsString()));
    final leftByStore = ends!.difference(clock.now().toUtc()).inSeconds;
    expect(
      leftByStore,
      greaterThan(20),
      reason:
          'The rest has run out, or nearly. Run both halves again, the '
          'second within ten minutes of the first.',
    );

    // The page shows it running, with the time the stored moment leaves:
    // the real time since the first half, the kill and the relaunch
    // included.
    await openTodaysWorkout(tester);
    await pumpUntilFound(tester, workoutClock);
    // The timer in Go to lift uses that same end. Jumping to it must
    // neither reset it nor change how the phone alerts him.
    if (found.exercises.length > 1) {
      await showAndTap(tester, find.byKey(const ValueKey('fs-go-to-lift')));
      final timer = find.byKey(
        ValueKey('fs-jump-rest-${found.exercises.first.id}'),
      );
      await pumpUntilFound(tester, timer);
      await showAndTap(tester, timer);
      expect(restTime.hitTestable(), findsOneWidget);
      expect(
        (await sessionOn(tester, day))!.exercises.first.restEndsAtUtc,
        ends,
      );
    }
    await showOnWorkoutPage(tester, restTime);
    expect(restGoLabel(tester), 'Pause');
    final shown = restLeft(tester);
    final byStore = ends.difference(clock.now().toUtc()).inSeconds;
    expect((shown - byStore).abs(), lessThanOrEqualTo(3));

    // It is counting down, in real seconds.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(shown - restLeft(tester), inInclusiveRange(3, 7));

    // Opening the app again did not move the stored moment.
    expect((await sessionOn(tester, day))!.exercises.first.restEndsAtUtc, ends);

    // That he was asked, at the first rest, is in the file, which is what
    // keeps the app from asking again; this test cannot see the phone's
    // prompt, so it does not prove that none is shown. Whether the app may
    // alert him is the phone's to say, and the page says "Rest alerts are
    // off" exactly when it may not. (On a simulator nobody answered the
    // first half's prompt, so it may not.)
    expect(await storeOf(tester).settings.restAlertAsked(), isTrue);
    final allowed = await ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(restAlertsProvider).allowed();
    await dragToTop(tester, scrollableOf(WorkoutPage));
    final off = find.byKey(const ValueKey<String>('fs-rest-alerts-off'));
    // At larger text sizes the page's top can fill the screen even with the
    // page at its top, and the list has not built the rows below it. The
    // list is moved until the line "Started ..." is on the screen: the line
    // about rest alerts, when the page shows it, stands directly below it.
    // At the default size this does nothing.
    final started = find.byKey(
      const ValueKey<String>('fs-workout-row-started'),
    );
    await reachOnWorkoutPage(
      tester,
      started,
      what: 'the line "Started ..."',
      fromTop: true,
    );
    if (largerText(tester)) {
      // "Started ..." at the top of the list's window, so the row after it
      // is on the screen and built: on the iPhone SE at 3.12 times the
      // window is about 236 points tall, and with "Started ..." at its foot
      // the list had not built the next row at all.
      await Scrollable.ensureVisible(tester.element(started));
      await tester.pumpAndSettle();
    }
    await waitFor(
      tester,
      () => off.evaluate().isNotEmpty == !allowed,
      what:
          'the page to ${allowed ? 'drop' : 'show'} the line "Rest alerts '
          'are off" (the phone ${allowed ? 'allows' : 'does not allow'} '
          'notifications)',
    );
    if (!allowed) {
      expect(
        find.descendant(of: off, matching: find.text(restAlertsOffNotice)),
        findsOneWidget,
      );
      if (largerText(tester)) {
        // Found where it belongs: the row right after "Started ...".
        expect(
          tester.getRect(off).top,
          closeTo(tester.getRect(started).bottom, 0.5),
          reason: 'the line "Rest alerts are off" directly below "Started"',
        );
      }
    } else if (largerText(tester)) {
      // Where the list is taller than the screen, not finding the line
      // where the list stands is not enough: it must be nowhere on it,
      // under its key or in its words.
      await expectNowhereOnWorkoutPage(
        tester,
        find.byWidgetPredicate(
          (Widget widget) =>
              widget.key == const ValueKey<String>('fs-rest-alerts-off') ||
              (widget is Text && widget.data == restAlertsOffNotice),
        ),
        what: 'the line "Rest alerts are off"',
      );
    }
    // ignore: avoid_print
    print(
      'DEVICE NOTE: the phone ${allowed ? 'allows' : 'does not allow'} '
      'notifications; the line "Rest alerts are off" is '
      '${allowed ? 'not shown' : 'shown'} after the restart',
    );

    // Reset ends it.
    await pressRest(tester, restReset);
    await waitFor(
      tester,
      () => restGoLabel(tester) == 'Start',
      what: 'a reset rest',
    );
    expect(
      (await sessionOn(tester, day))!.exercises.first.restEndsAtUtc,
      isNull,
    );
  });
}
