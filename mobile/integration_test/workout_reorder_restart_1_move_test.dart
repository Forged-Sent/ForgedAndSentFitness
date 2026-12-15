import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:integration_test/integration_test.dart';

import 'workout_reorder_support.dart';
import 'workout_restart_support.dart';

/// First half of the device test for reordering the exercises of a
/// workout (record `2026-12-05-reorder-exercises`, choice A). Run like the
/// workout restart test (see `workout_restart_support.dart`), with the app
/// not installed when it starts:
///
///     flutter test integration_test/workout_reorder_restart_1_move_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_reorder_restart_2_verify_test.dart -d <device>
///
/// Starts today's workout, taps "Reorder", drags the first lift down one
/// place by its handle, and moves the superset up one place with a screen
/// reader's "Move up". The test runner then stops the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('drag the first lift down one place, and move the superset up '
      'one place with a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final clock = await startAppOnLiftingDay(tester);
    await openTodaysWorkout(tester);
    expect(
      await storedSession(tester, clock),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'from the device and run both halves again.',
    );

    await tester.tap(startWorkoutButton);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    await tester.ensureVisible(prayerAmenButton);
    await tester.pumpAndSettle();
    await tester.tap(prayerAmenButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, workoutClock);

    // The workout starts in the plan's order, with its superset last.
    final started = (await storedSession(tester, clock))!;
    final plan = fixedPlanOrder(started.title);
    expect(await planOrder(tester, clock), plan);
    expect(<String>[for (final e in started.exercises) e.name], plan);
    expect(started.superset, <int>[5, 6]);

    // "Reorder" stands above the first exercise.
    await reachOnWorkoutPage(tester, reorderButton, what: 'Reorder');
    await showOnWorkoutPage(tester, reorderButton);
    await tester.tap(reorderButton);
    await pumpUntilFound(tester, reorderDone);
    // At larger text sizes the line that says how to move an exercise can
    // fill the list's window, and the short rows below it are not built
    // yet: the list is moved until the first is on the screen. At the
    // default size this does nothing, and the row is waited for as before.
    await reachOnWorkoutPage(tester, orderBlock(0), what: 'the first row');
    await pumpUntilFound(tester, orderBlock(0));

    // The first row whole at the top of the list's window, so the drag
    // does not start against its edge, where the list scrolls back.
    await Scrollable.ensureVisible(tester.element(orderBlock(0)));
    await tester.pumpAndSettle();
    expect(orderBlock(1), findsOneWidget);
    // Far enough that the row he drags ends inside the second half of the
    // next row: it then goes after it.
    final step = tester.getSize(orderBlock(1)).height * 0.75;
    await tester.timedDrag(
      orderHandle(0),
      Offset(0, step),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 100; i++) {
      final stored = await storedSession(tester, clock);
      if (stored!.exercises.first.name == plan[1]) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      <String>[
        for (final e in (await storedSession(tester, clock))!.exercises) e.name,
      ],
      <String>[plan[1], plan[0], ...plan.skip(2)],
    );

    // The superset, the last row, goes up one place with "Move up".
    await reachOnWorkoutPage(tester, orderBlock(5), what: 'the superset row');
    await showOnWorkoutPage(tester, orderBlock(5));
    await screenReaderAction(tester, orderBlock(5), 'Move up');
    for (var i = 0; i < 100; i++) {
      final stored = await storedSession(tester, clock);
      if (listEquals(stored!.superset, <int>[4, 5])) break;
      await tester.pump(const Duration(milliseconds: 100));
    }

    // All of it is in the database file already.
    final moved = (await storedSession(tester, clock))!;
    expect(<String>[
      for (final e in moved.exercises) e.name,
    ], reorderedPlan(plan));
    expect(moved.superset, <int>[4, 5]);
    expect(moved.supersetLabels, <String?>[
      null,
      null,
      null,
      null,
      'A1',
      'A2',
      null,
    ]);
    // The plan itself is as it was: the order holds for this session only.
    expect(await planOrder(tester, clock), plan);

    await reachOnWorkoutPage(tester, reorderDone, what: 'Done', fromTop: true);
    await showOnWorkoutPage(tester, reorderDone);
    await tester.tap(reorderDone);
    await pumpUntilGone(tester, orderBlock(0));
    semantics.dispose();
    debugPrint(
      'DEVICE TEST: the first lift dragged down, the superset moved up.',
    );
  });
}
