import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/data/seed_alternates.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';
import 'package:integration_test/integration_test.dart';

import 'workout_restart_support.dart';

/// Second half, after the app's process was stopped: the lift he swapped in
/// is still in its place with the set he logged, and the plan still holds
/// its own lift, for this day and for the same day next week. See
/// `workout_swap_restart_1_swap_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the swapped lift and its set are kept, and the plan is as it '
      'was', (tester) async {
    final clock = await startAppOnLiftingDay(tester);
    final stored = await storedSession(tester, clock);
    expect(stored, isNotNull, reason: 'Run the first half first.');
    final lift = stored!.exercises.first;
    expect(lift.sets.first.reps, 8);
    if (lift.weightMode == WeightMode.required) {
      expect(lift.sets.first.weightLb, 40);
    }
    expect(lift.isLogged(lift.sets.first), isTrue);

    await openTodaysWorkout(tester);
    final name = find.text(lift.name);
    await reachOnWorkoutPage(tester, name, what: 'the swapped lift');
    await pumpUntilFound(tester, name);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final library = await container.read(workoutLibraryProvider.future);
    final plan = await container.read(workoutPlanProvider.future);
    final today = LocalDate.of(clock.now());
    // The lift that stands first is the first one the seed lists for the
    // plan's own first lift, done in the plan's words.
    final own = library.dayFor(plan, today).workout!.exercises.first;
    final plannedToday = <String>{
      for (final e in library.dayFor(plan, today).workout!.exercises)
        e.movementId,
    };
    expect(
      lift.movementId,
      swapAlternates[own.movementId]!.values
          .expand((ids) => ids)
          .firstWhere((id) => !plannedToday.contains(id)),
    );
    expect(lift.prescription, own.prescription);
    // Next week the same day of the plan opens on the plan's own lift.
    final next = library.dayFor(plan, today.addDays(7)).workout!.exercises;
    expect(next.first.movementId, own.movementId);
  });
}
