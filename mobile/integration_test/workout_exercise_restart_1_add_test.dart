import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:integration_test/integration_test.dart';

import 'workout_exercise_restart_support.dart';
import 'workout_restart_support.dart';

/// First half of the device test for adding and removing an exercise. Run
/// like the workout restart test (see `workout_restart_support.dart`), with
/// the app not installed when it starts:
///
///     flutter test integration_test/workout_exercise_restart_1_add_test.dart -d <device> --no-uninstall
///     flutter test integration_test/workout_exercise_restart_2_verify_test.dart -d <device>
///
/// Starts today's workout, adds two exercises from the library with the
/// phone's own keyboard in the search box, logs a set of the second and
/// removes the first, which is empty. The test runner then stops the app's
/// process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('add two exercises, log a set of the second, remove the empty '
      'first', (tester) async {
    final clock = await startAppOnLiftingDay(tester);
    await openTodaysWorkout(tester);
    expect(
      await storedSession(tester, clock),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'from the emulator and run both halves again.',
    );

    await pumpUntilFound(tester, startWorkoutButton);
    await tester.tap(startWorkoutButton);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    await tester.ensureVisible(prayerAmenButton);
    await tester.pumpAndSettle();
    await tester.tap(prayerAmenButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, workoutClock);

    final planned = (await storedSession(tester, clock))!.exercises.length;

    await addFromLibrary(tester, removedExercise);
    await pumpUntilFound(tester, removeExerciseButton(planned));
    await addFromLibrary(tester, keptExercise);
    await pumpUntilFound(tester, removeExerciseButton(planned + 1));

    // A set of the second is logged; then it has no "Remove exercise".
    await showOnWorkoutPage(tester, repsField(planned + 1, 0));
    await typeNumber(tester, repsField(planned + 1, 0), loggedReps);
    await typeNumber(tester, weightField(planned + 1, 0), loggedWeight);
    await pumpUntilGone(tester, removeExerciseButton(planned + 1));

    // The empty first one is removed, and the second takes its place.
    // It stands above, so the list goes up to it.
    await tester.scrollUntilVisible(
      removeExerciseButton(planned),
      -200,
      scrollable: scrollableOf(WorkoutPage).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(removeExerciseButton(planned));
    await pumpUntilGone(tester, find.text(removedExercise));

    final stored = (await storedSession(tester, clock))!.exercises;
    expect(stored, hasLength(planned + 1));
    expect(stored.last.name, keptExercise);
    expect(stored.last.added, isTrue);
    expect(stored.last.prescription, '3 x 10 (rest 90 sec)');
    expect(stored.last.sets, hasLength(3));
    expect(stored.last.sets.first.reps, int.parse(loggedReps));
    expect(stored.last.sets.first.weightLb, double.parse(loggedWeight));
    expect(stored.last.isLogged(stored.last.sets.first), isTrue);
    expect(stored.where((e) => e.added), hasLength(1));
    debugPrint(
      'DEVICE TEST: two exercises added, one logged, the empty one removed.',
    );
  });
}

/// Opens the sheet, searches for [name], picks it and adds it with the
/// numbers the boxes start with.
Future<void> addFromLibrary(WidgetTester tester, String name) async {
  await showOnWorkoutPage(tester, addExerciseButton);
  await tester.tap(addExerciseButton);
  await pumpUntilFound(tester, addExerciseSearch);
  await tester.tap(addExerciseSearch);
  await tester.pumpAndSettle();
  if (name == keptExercise) {
    await tester.enterText(addExerciseSearch, 'unlisted example');
    await tester.pumpAndSettle();
    final clear = find.byTooltip('Clear exercise search');
    await tester.ensureVisible(clear);
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(addExerciseSearch).controller!.text,
      isEmpty,
    );
    expect(clear, findsNothing);
    await tester.enterText(addExerciseSearch, 'dumbbell goblet-squat');
  } else {
    await tester.enterText(addExerciseSearch, name);
  }
  await tester.pumpAndSettle();
  final row = find.descendant(
    of: find.byKey(const ValueKey<String>('fs-add-exercise-list')),
    matching: find.text(name),
  );
  // An exact query also occurs in the text field. Pick the result row.
  await tester.ensureVisible(row.last);
  await tester.pumpAndSettle();
  await tester.tap(row.last);
  await pumpUntilFound(tester, addExerciseAdd);
  await tester.ensureVisible(addExerciseAdd);
  await tester.pumpAndSettle();
  await tester.tap(addExerciseAdd);
  await pumpUntilGone(tester, addExerciseSheet);
}
