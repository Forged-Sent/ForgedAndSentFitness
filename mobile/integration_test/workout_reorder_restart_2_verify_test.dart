import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'workout_reorder_support.dart';
import 'workout_restart_support.dart';

/// Second half of the device test for reordering the exercises of a
/// workout, run after the app's process has been stopped. See
/// `workout_reorder_restart_1_move_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the app was killed and started again, the exercises '
      'stand in the order he gave them, the superset still one group', (
    tester,
  ) async {
    final clock = await startAppOnLiftingDay(tester);

    // The new process finds the order he left.
    final found = await storedSession(tester, clock);
    expect(
      found,
      isNotNull,
      reason:
          'No workout is stored for this day. Run '
          'workout_reorder_restart_1_move_test first, with --no-uninstall, '
          'on the same day.',
    );
    // The order the first half saw, written out, not read again here.
    final plan = fixedPlanOrder(found!.title);
    final expected = reorderedPlan(plan);
    expect(<String>[for (final e in found.exercises) e.name], expected);
    final originalFirst = found.exercises[1].sets.first;
    expect((originalFirst.reps, originalFirst.weightLb), (5, 135.0));
    expect(found.superset, <int>[4, 5]);
    expect(
      <int>[for (final e in found.exercises) e.position],
      <int>[0, 1, 2, 3, 4, 5, 6],
    );

    // The page draws them in that order.
    await openTodaysWorkout(tester);
    await pumpUntilFound(tester, workoutClock);
    for (var place = 0; place < expected.length; place++) {
      await reachOnWorkoutPage(
        tester,
        repsField(place, 0),
        what: 'the first set of exercise ${place + 1}',
      );
      await showOnWorkoutPage(tester, repsField(place, 0));
      expect(
        find.descendant(
          of: cardOf(repsField(place, 0)),
          matching: find.text(expected[place], skipOffstage: false),
          skipOffstage: false,
        ),
        findsOneWidget,
        reason: 'Exercise ${place + 1} is ${expected[place]}.',
      );
      if (place == 1) {
        expect(shownIn(tester, repsField(place, 0)), enteredSets.first.$1);
        expect(shownIn(tester, weightField(place, 0)), enteredSets.first.$2);
      }
      // Verify both names while the list has built their group. After the
      // final exercise a forward drag can no longer reach this earlier row.
      if (place == 4) {
        expect(supersetGroup, findsOneWidget);
        Finder inGroup(Finder what) =>
            find.descendant(of: supersetGroup, matching: what);
        expect(
          inGroup(find.text(expected[4], skipOffstage: false)),
          findsOneWidget,
        );
        expect(
          inGroup(find.text(expected[5], skipOffstage: false)),
          findsOneWidget,
        );
        expect(
          inGroup(find.text(expected[6], skipOffstage: false)),
          findsNothing,
        );
      }
    }
    // The plan is as it was: next week's workout comes in its order.
    expect(await planOrder(tester, clock), plan);
    debugPrint('DEVICE TEST: the new order survived the restart.');
  });
}
