import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/exercise_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import 'workout_repository_contract.dart' show exercise;

/// A session of five exercises, `a` to `e`, with its superset at [superset]
/// (the places of `c` and `d` by default). `c` is written as the first of
/// the superset and `d` as the second, as the program writes them.
WorkoutSession _session({List<int> superset = const <int>[2, 3]}) =>
    WorkoutSession(
      id: 'w',
      ownerId: 'local-a',
      day: const LocalDate(2026, 11, 9),
      program: 'Forged',
      planDay: 1,
      planWeek: 1,
      title: 'Full Body A: Back Squat',
      sessionType: 'Core',
      minutes: 45,
      startedAtUtc: DateTime.utc(2026, 11, 10, 1),
      startUtcOffset: const Duration(hours: -7),
      finishEventId: 'w-finish',
      superset: superset,
      exercises: <SessionExercise>[
        exercise('a', position: 0, movementId: 'Back Squat'),
        exercise('b', position: 1, movementId: 'Dumbbell Bench Press'),
        exercise(
          'c',
          position: 2,
          movementId: 'Cable Curl',
          prescription: 'Superset A1: 3 x 12 (RIR 3). Go straight to A2',
        ),
        exercise(
          'd',
          position: 3,
          movementId: 'Overhead Triceps Extension',
          prescription: 'Superset A2: 3 x 12 (RIR 3). Rest 45 to 60 sec',
        ),
        exercise('e', position: 4, movementId: 'Face Pull'),
      ],
    );

List<String> _ids(Iterable<SessionExercise> exercises) => <String>[
  for (final exercise in exercises) exercise.id,
];

List<List<String>> _blocks(WorkoutSession session) => <List<String>>[
  for (final block in exerciseBlocks(session)) _ids(block),
];

void main() {
  group('the blocks he moves (decision 2026-12-05-reorder-exercises, A)', () {
    test('each exercise on its own, and the superset as one block', () {
      expect(_blocks(_session()), <List<String>>[
        <String>['a'],
        <String>['b'],
        <String>['c', 'd'],
        <String>['e'],
      ]);
    });

    test('a session that holds no mark, or one that does not fit, has no '
        'superset: each exercise is a block of its own', () {
      final each = <List<String>>[
        <String>['a'],
        <String>['b'],
        <String>['c'],
        <String>['d'],
        <String>['e'],
      ];
      expect(_blocks(_session(superset: const <int>[])), each);
      expect(_blocks(_session(superset: const <int>[2, 4])), each);
      expect(_blocks(_session(superset: const <int>[4, 5])), each);
    });
  });

  group('moving a block', () {
    test('an exercise moves down and up by one place', () {
      expect(orderWithBlockMoved(_session(), 0, 1), <String>[
        'b',
        'a',
        'c',
        'd',
        'e',
      ]);
      expect(orderWithBlockMoved(_session(), 1, 0), <String>[
        'b',
        'a',
        'c',
        'd',
        'e',
      ]);
    });

    test('the superset moves as one block, in its own order', () {
      expect(orderWithBlockMoved(_session(), 2, 0), <String>[
        'c',
        'd',
        'a',
        'b',
        'e',
      ]);
      expect(orderWithBlockMoved(_session(), 2, 3), <String>[
        'a',
        'b',
        'e',
        'c',
        'd',
      ]);
    });

    test('an exercise moved past the superset goes past both its lifts', () {
      expect(orderWithBlockMoved(_session(), 1, 2), <String>[
        'a',
        'c',
        'd',
        'b',
        'e',
      ]);
      expect(orderWithBlockMoved(_session(), 3, 2), <String>[
        'a',
        'b',
        'e',
        'c',
        'd',
      ]);
    });

    test('to a far place, and nowhere when a place is outside the blocks', () {
      expect(orderWithBlockMoved(_session(), 0, 3), <String>[
        'b',
        'c',
        'd',
        'e',
        'a',
      ]);
      final asItIs = <String>['a', 'b', 'c', 'd', 'e'];
      expect(orderWithBlockMoved(_session(), 0, 0), asItIs);
      expect(orderWithBlockMoved(_session(), 0, 4), asItIs);
      expect(orderWithBlockMoved(_session(), -1, 0), asItIs);
      expect(orderWithBlockMoved(_session(), 3, -1), asItIs);
    });
  });

  group('an order he can give', () {
    test('each exercise once, the superset together in its own order', () {
      final session = _session();
      expect(isExerciseOrder(session, <String>['a', 'b', 'c', 'd', 'e']), true);
      expect(isExerciseOrder(session, <String>['e', 'c', 'd', 'b', 'a']), true);
    });

    test('not one that splits the superset or turns it around', () {
      final session = _session();
      expect(
        isExerciseOrder(session, <String>['c', 'a', 'd', 'b', 'e']),
        false,
      );
      expect(
        isExerciseOrder(session, <String>['a', 'b', 'd', 'c', 'e']),
        false,
      );
    });

    test('not one that leaves an exercise out, names one twice, or names '
        'one the session does not have', () {
      final session = _session();
      expect(isExerciseOrder(session, <String>['a', 'b', 'c', 'd']), false);
      expect(
        isExerciseOrder(session, <String>['a', 'a', 'c', 'd', 'e']),
        false,
      );
      expect(
        isExerciseOrder(session, <String>['a', 'b', 'c', 'd', 'e', 'x']),
        false,
      );
      expect(
        isExerciseOrder(session, <String>['a', 'b', 'c', 'd', 'x']),
        false,
      );
    });

    test('with no superset, any order of its exercises', () {
      final session = _session(superset: const <int>[]);
      expect(isExerciseOrder(session, <String>['d', 'a', 'c', 'b', 'e']), true);
    });
  });

  group('the session in its new order', () {
    test('each exercise stands at its new place, and the superset mark '
        'names the places its lifts now stand at', () {
      final moved = sessionInOrder(_session(), <String>[
        'c',
        'd',
        'a',
        'b',
        'e',
      ]);
      expect(_ids(moved.exercises), <String>['c', 'd', 'a', 'b', 'e']);
      expect(
        <int>[for (final e in moved.exercises) e.position],
        <int>[0, 1, 2, 3, 4],
      );
      expect(moved.superset, <int>[0, 1]);
      expect(moved.supersetLabels, <String?>['A1', 'A2', null, null, null]);
    });

    test('the rest timer rule is as before: the first of the superset has '
        'no timer and the second has one, wherever they stand', () {
      final moved = sessionInOrder(_session(), <String>[
        'a',
        'b',
        'e',
        'c',
        'd',
      ]);
      expect(moved.exercises[3].id, 'c');
      expect(moved.exercises[3].hasRestTimer, isFalse);
      expect(moved.exercises[4].id, 'd');
      expect(moved.exercises[4].hasRestTimer, isTrue);
      expect(
        moved.exercises[4].restBaseSeconds,
        _session().exercises[3].restBaseSeconds,
      );
    });

    test('nothing else changes: the sets, what is entered in them, the rest '
        'timers, the movement each exercise is', () {
      final running = DateTime.utc(2026, 11, 10, 1, 20);
      final base = _session();
      final logged = WorkoutSession(
        id: base.id,
        ownerId: base.ownerId,
        day: base.day,
        program: base.program,
        planDay: base.planDay,
        planWeek: base.planWeek,
        title: base.title,
        sessionType: base.sessionType,
        minutes: base.minutes,
        startedAtUtc: base.startedAtUtc,
        startUtcOffset: base.startUtcOffset,
        finishEventId: base.finishEventId,
        superset: base.superset,
        exercises: <SessionExercise>[
          SessionExercise(
            id: 'a',
            position: 0,
            movementId: 'Back Squat',
            name: 'Barbell Back Squat',
            prescription: '3 x 5 (RPE 7, rest 2 min)',
            measure: SetMeasure.reps,
            weightMode: WeightMode.required,
            restBaseSeconds: 105,
            restEndsAtUtc: running,
            sets: const <SessionSet>[
              SessionSet(
                id: 'a-s0',
                position: 0,
                target: '5',
                reps: 5,
                weightLb: 135,
              ),
              SessionSet(id: 'a-s1', position: 1, target: '5'),
            ],
          ),
          ...base.exercises.skip(1),
        ],
      );

      final moved = sessionInOrder(logged, <String>['b', 'c', 'd', 'e', 'a']);
      final squat = moved.exercises.last;
      expect(squat.id, 'a');
      expect(squat.position, 4);
      expect(squat.movementId, 'Back Squat');
      expect(squat.name, 'Barbell Back Squat');
      expect(squat.restBaseSeconds, 105);
      expect(squat.restEndsAtUtc, running);
      expect(
        <(String, int, int?, double?)>[
          for (final set in squat.sets)
            (set.id, set.position, set.reps, set.weightLb),
        ],
        <(String, int, int?, double?)>[
          ('a-s0', 0, 5, 135),
          ('a-s1', 1, null, null),
        ],
      );
      expect(moved.id, logged.id);
      expect(moved.day, logged.day);
      expect(moved.startedAtUtc, logged.startedAtUtc);
      expect(moved.finishEventId, logged.finishEventId);
    });

    test('a session that holds no mark, or one that does not fit, keeps '
        'the mark it holds', () {
      final order = <String>['e', 'd', 'c', 'b', 'a'];
      expect(
        sessionInOrder(_session(superset: const <int>[]), order).superset,
        isEmpty,
      );
      expect(
        sessionInOrder(_session(superset: const <int>[2, 4]), order).superset,
        <int>[2, 4],
      );
    });
  });
}
