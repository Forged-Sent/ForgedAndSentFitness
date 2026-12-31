import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show CustomSemanticsAction, SemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';

/// Shared by the two halves of the device test for reordering the
/// exercises of a workout (record `2026-12-05-reorder-exercises`, choice
/// A): `workout_reorder_restart_1_move_test.dart` and
/// `workout_reorder_restart_2_verify_test.dart`. Run like the workout
/// restart test (see `workout_restart_support.dart`).

/// "Reorder", above the exercises of a workout in progress.
final Finder reorderButton = find.byKey(
  const ValueKey<String>('fs-reorder-exercises'),
);

/// "Done", which ends the reordering.
final Finder reorderDone = find.byKey(
  const ValueKey<String>('fs-reorder-done'),
);

/// One row of the list he reorders, by the place it stands at, from 0: an
/// exercise, or the two lifts of the superset together.
Finder orderBlock(int place) => find.byKey(ValueKey<String>('fs-order-$place'));

/// The handle he drags a row of that list by.
Finder orderHandle(int place) =>
    find.byKey(ValueKey<String>('fs-order-handle-$place'));

/// The card of the exercise that [field] is in, on a workout in progress.
Finder cardOf(Finder field) => find.ancestor(
  of: field,
  matching: find.byWidgetPredicate((Widget widget) {
    final key = widget.key;
    return key is ValueKey<String> &&
        key.value.startsWith('fs-workout-row-exercise-') &&
        !key.value.endsWith('-superset');
  }),
);

/// The plan's order of each workout a new member's plan can open on (plan
/// day 1 on a Monday, day 3 on a Wednesday, day 5 on a Friday), by the
/// workout's title: the names a full gym gives its seven movements, as
/// the bundled program lists them. Written out here and not read from the
/// app, so a plan the app changed, or read back changed after the restart,
/// fails the test.
const Map<String, List<String>> planOrderByTitle = <String, List<String>>{
  // Plan day 1.
  'Full Body A: Back Squat': <String>[
    'Barbell Back Squat',
    'Dumbbell Bench Press',
    'Barbell Bent-Over Row',
    'Barbell Romanian Deadlift',
    'Cable Face Pull',
    'Cable Curl',
    'Cable Overhead Triceps Extension',
  ],
  // Plan day 3.
  'Full Body B: Deadlift': <String>[
    'Barbell Deadlift',
    'Barbell Overhead Press',
    'Pull-Up',
    'Dumbbell Split Squat',
    'Cable Face Pull',
    'Incline Dumbbell Curl',
    'Cable Triceps Kickback',
  ],
  // Plan day 5.
  'Full Body C: Bench Press': <String>[
    'Barbell Bench Press',
    'Hack Squat Machine',
    'Barbell Pendlay Row',
    'Cable Lateral Raise',
    'Seated Leg Curl Machine',
    'Preacher Curl Machine',
    'Cable Triceps Pushdown',
  ],
};

/// The plan's order for the workout titled [title], from [planOrderByTitle].
List<String> fixedPlanOrder(String title) {
  final order = planOrderByTitle[title];
  expect(
    order,
    isNotNull,
    reason:
        '"$title" is not one of the three workouts a new plan opens on. '
        'Start with the app not installed.',
  );
  return order!;
}

/// The names of the plan's exercises for the day the clock shows, in the
/// plan's order, read from the app's own plan and program. The plan is
/// never changed by a reorder, so this is the order next week brings back.
Future<List<String>> planOrder(WidgetTester tester, Clock clock) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  final library = await container.read(workoutLibraryProvider.future);
  final plan = await container.read(workoutPlanProvider.future);
  final day = library.dayFor(plan, LocalDate.of(clock.now()));
  return <String>[
    for (final exercise in day.workout!.exercises)
      library.nameFor(exercise.movementId, plan.equipment),
  ];
}

/// The order the first half leaves the workout in, from the plan's order
/// of a day a new plan opens on: seven exercises, the superset at places
/// 5 and 6 (see `supersetPairByTitle`). The first lift is dragged down one
/// place, then the superset is moved up one place through the Move picker.
/// A screen reader's "Move down" moves the third lift down one place.
List<String> reorderedPlan(List<String> plan) => <String>[
  plan[1],
  plan[0],
  plan[3],
  plan[2],
  plan[5],
  plan[6],
  plan[4],
];

/// Does what a screen reader does when he picks the action named [label]
/// on [finder]. The test must have turned the semantics tree on.
Future<void> screenReaderAction(
  WidgetTester tester,
  Finder finder,
  String label,
) async {
  final node = tester.getSemantics(finder);
  final id = CustomSemanticsAction.getIdentifier(
    CustomSemanticsAction(label: label),
  );
  expect(
    node.getSemanticsData().customSemanticsActionIds,
    contains(id),
    reason: 'A screen reader is offered "$label".',
  );
  node.owner!.performAction(node.id, SemanticsAction.customAction, id);
  await tester.pumpAndSettle();
}
