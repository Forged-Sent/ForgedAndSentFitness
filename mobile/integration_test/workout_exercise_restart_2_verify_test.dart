import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'workout_exercise_restart_support.dart';
import 'workout_restart_support.dart';

/// Second half of the device test for adding and removing an exercise, run
/// after the app's process has been stopped. See
/// `workout_exercise_restart_1_add_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the app was killed and started again, the exercise he '
      'added is there, marked as his, with the set he logged, and can be '
      'removed once it is empty', (tester) async {
    final clock = await startAppOnLiftingDay(tester);

    final found = await storedSession(tester, clock);
    expect(
      found,
      isNotNull,
      reason:
          'No workout is stored for this day. Run '
          'workout_exercise_restart_1_add_test first, with --no-uninstall, '
          'on the same day.',
    );
    final place = found!.exercises.length - 1;
    expect(found.exercises.last.name, keptExercise);
    expect(found.exercises.last.movementId, 'Goblet Squat');
    expect(found.exercises.last.prescription, '3 x 10 (rest 90 sec)');
    expect(found.exercises.last.added, isTrue);
    expect(
      found.exercises.last.isLogged(found.exercises.last.sets.first),
      isTrue,
    );

    await openTodaysWorkout(tester);
    await pumpUntilFound(tester, workoutClock);
    await showOnWorkoutPage(tester, repsField(place, 0));
    expect(shownIn(tester, repsField(place, 0)), loggedReps);
    expect(shownIn(tester, weightField(place, 0)), loggedWeight);
    expect(addedByYou(place), findsOneWidget);
    expect(removeExerciseButton(place), findsNothing);

    // He clears the set; only then can the exercise be removed.
    await typeNumber(tester, repsField(place, 0), '');
    await typeNumber(tester, weightField(place, 0), '');
    await pumpUntilFound(tester, removeExerciseButton(place));
    await showOnWorkoutPage(tester, removeExerciseButton(place));
    await tester.tap(removeExerciseButton(place));
    await pumpUntilGone(tester, addedByYou(place));

    final left = (await storedSession(tester, clock))!.exercises;
    expect(left, hasLength(place));
    expect(left.where((e) => e.added), isEmpty);
    debugPrint(
      'DEVICE TEST: the added exercise survived the restart and was removed.',
    );
  });
}
