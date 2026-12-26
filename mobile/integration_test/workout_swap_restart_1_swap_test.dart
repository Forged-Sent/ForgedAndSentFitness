import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:integration_test/integration_test.dart';

import 'workout_restart_support.dart';

/// "Alt", beside "Add set" on the first lift.
final Finder altButton = find.byKey(const ValueKey<String>('fs-swap-0'));

/// The first lift in the list "Alt" opens.
final Finder firstAlternate = find.byKey(
  const ValueKey<String>('fs-swap-option-0-0'),
);

/// First half of the device test for swapping a lift for one session (built
/// on choice A of the decided record `2026-12-06-workout-swaps`). Run like the
/// workout restart test (see `workout_restart_support.dart`), with the app
/// not installed when it starts:
///
///     flutter test integration_test/workout_swap_restart_1_swap_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_swap_restart_2_verify_test.dart -d <device>
///
/// Starts today's workout, opens "Alt" on the first lift, picks the first
/// alternate and logs a set of it. The test runner then stops the app's
/// process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('swap the first lift and log a set of the new one', (
    tester,
  ) async {
    final clock = await startAppOnLiftingDay(tester);
    await openTodaysWorkout(tester);
    expect(
      await storedSession(tester, clock),
      isNull,
      reason: 'Uninstall the app from the device and run both halves again.',
    );
    await tester.tap(startWorkoutButton);
    await tester.pumpAndSettle();
    await tester.ensureVisible(prayerAmenButton);
    await tester.pumpAndSettle();
    await tester.tap(prayerAmenButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, workoutClock);
    final planned = (await storedSession(tester, clock))!;

    await reachOnWorkoutPage(tester, altButton, what: '"Alt"');
    await showOnWorkoutPage(tester, altButton);
    // ignore: avoid_print
    print('DEVICE SHOT: swap-1-alt');
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(altButton);
    await pumpUntilFound(tester, firstAlternate);
    // ignore: avoid_print
    print('DEVICE SHOT: swap-2-list');
    await tester.pump(const Duration(seconds: 2));
    await tester.ensureVisible(firstAlternate);
    await tester.pumpAndSettle();
    await tester.tap(firstAlternate);
    await pumpUntilGone(tester, firstAlternate);
    for (var i = 0; i < 100; i++) {
      final stored = (await storedSession(tester, clock))!;
      if (stored.exercises.first.movementId !=
          planned.exercises.first.movementId) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 100));
    }

    final swapped = (await storedSession(tester, clock))!;
    expect(
      swapped.exercises.first.movementId,
      isNot(planned.exercises.first.movementId),
    );
    expect(
      swapped.exercises.skip(1).map((e) => e.movementId),
      planned.exercises.skip(1).map((e) => e.movementId),
    );
    expect(
      swapped.exercises.first.prescription,
      planned.exercises.first.prescription,
    );

    await reachOnWorkoutPage(
      tester,
      repsField(0, 0),
      what: 'the first set',
      fromTop: true,
    );
    await typeNumber(tester, repsField(0, 0), '8');
    await pumpUntilGone(tester, altButton);
    // A set of most lifts is logged only with its weight.
    if (swapped.exercises.first.weightMode == WeightMode.required) {
      await typeNumber(tester, weightField(0, 0), '40');
    }
    final lift = (await storedSession(tester, clock))!.exercises.first;
    expect(lift.sets.first.reps, 8);
    expect(lift.isLogged(lift.sets.first), isTrue);
  });
}
