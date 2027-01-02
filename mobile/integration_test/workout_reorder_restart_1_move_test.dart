import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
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
/// Logs the first set, drags the first lift down, moves the superset up
/// through the Move button, and moves the third lift down with a screen
/// reader action. The test runner then stops the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('move rows by drag, the Move picker, and a screen reader', (
    tester,
  ) async {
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
    await typeNumber(tester, repsField(0, 0), enteredSets.first.$1);
    await typeNumber(tester, weightField(0, 0), enteredSets.first.$2);
    FocusManager.instance.primaryFocus?.unfocus();
    final list = tester.state<ScrollableState>(scrollableOf(WorkoutPage).first);
    list.position.jumpTo(0);
    await tester.pumpAndSettle();

    // "Reorder" stands above the first exercise.
    await reachOnWorkoutPage(
      tester,
      reorderButton,
      what: 'Reorder',
      fromTop: true,
    );
    await showOnWorkoutPage(tester, reorderButton);
    await tester.tap(reorderButton);
    await pumpUntilFound(tester, reorderDone);
    // At larger text sizes the line that says how to move an exercise can
    // fill the list's window, with the short rows below it, off the screen:
    // the list is moved until the first is on it. At the default size
    // nothing is moved, and the row is waited for as before.
    await reachOnWorkoutPage(tester, orderBlock(0), what: 'the first row');
    await pumpUntilFound(tester, orderBlock(0));

    // The first row whole at the top of the list's window, so the drag
    // does not start against its edge, where the list scrolls back.
    await Scrollable.ensureVisible(tester.element(orderBlock(0)));
    await tester.pumpAndSettle();
    expect(orderBlock(1), findsOneWidget);
    // Drop before the bottom of the taller rows can scroll the list.
    final step = tester.getSize(orderBlock(1)).height * 0.6;
    await tester.drag(orderHandle(0), Offset(0, step));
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

    // The superset, the last row, goes up one place through its Move picker.
    final move = find.descendant(
      of: orderBlock(5),
      matching: find.widgetWithText(FsButton, 'MOVE'),
    );
    await reachOnWorkoutPage(tester, move, what: "the superset's Move button");
    await showOnWorkoutPage(tester, move);
    await tester.tap(move);
    final moveUp = find.widgetWithText(FsButton, 'MOVE UP');
    await pumpUntilFound(tester, moveUp);
    await tester.ensureVisible(moveUp);
    await tester.pumpAndSettle();
    await tester.tap(moveUp);
    await tester.pumpAndSettle();
    for (var i = 0; i < 100; i++) {
      final stored = await storedSession(tester, clock);
      if (listEquals(stored!.superset, <int>[4, 5])) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect((await storedSession(tester, clock))!.superset, <int>[4, 5]);

    await reachOnWorkoutPage(
      tester,
      orderBlock(2),
      what: 'the third row',
      fromTop: true,
    );
    await showOnWorkoutPage(tester, orderBlock(2));
    await screenReaderAction(tester, orderBlock(2), 'Move down');
    for (var i = 0; i < 100; i++) {
      final stored = await storedSession(tester, clock);
      if (stored!.exercises[2].name == plan[3]) break;
      await tester.pump(const Duration(milliseconds: 100));
    }

    // All of it is in the database file already.
    final moved = (await storedSession(tester, clock))!;
    expect(<String>[
      for (final e in moved.exercises) e.name,
    ], reorderedPlan(plan));
    final originalFirst = moved.exercises[1];
    expect(originalFirst.id, started.exercises.first.id);
    expect(originalFirst.sets.first.id, started.exercises.first.sets.first.id);
    expect(
      (originalFirst.sets.first.reps, originalFirst.sets.first.weightLb),
      (5, 135.0),
    );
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
      'DEVICE TEST: lifts moved by drag and screen reader, and the superset moved with the picker.',
    );
  });
}
