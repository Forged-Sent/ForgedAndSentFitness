import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the two halves of the device test for adding an exercise share,
/// beside `workout_restart_support.dart`.

Finder _key(String key) => find.byKey(ValueKey<String>(key));

/// "+ Add exercise", under the last exercise.
final Finder addExerciseButton = _key('fs-add-exercise');

final Finder addExerciseSheet = _key('fs-add-exercise-sheet');
final Finder addExerciseSearch = _key('fs-add-exercise-search');
final Finder addExerciseAdd = _key('fs-add-exercise-add');

/// "Remove exercise", on one he added while nothing is entered in it.
Finder removeExerciseButton(int exercise) =>
    _key('fs-remove-exercise-$exercise');

/// "Added by you", on one he added.
Finder addedByYou(int exercise) => _key('fs-added-by-you-$exercise');

/// Two names as the list shows them for a full gym, which no workout of
/// the program's first lifting days has.
const String removedExercise = 'Barbell Curl';
const String keptExercise = 'Dumbbell Goblet Squat';

/// What he logs in the first set of [keptExercise].
const String loggedReps = '9';
const String loggedWeight = '40';
