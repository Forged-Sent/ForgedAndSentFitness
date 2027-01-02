import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/domain/personal_record.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import 'workout_repository_contract.dart' show nov13;

/// One lift with the sets [sets], as (reps or seconds, pounds).
SessionExercise lift(
  String movement,
  List<(int?, double?)> sets, {
  String? id,
  int position = 0,
  SetMeasure measure = SetMeasure.reps,
  WeightMode weightMode = WeightMode.required,
}) => SessionExercise(
  id: id ?? movement,
  position: position,
  movementId: movement,
  name: movement,
  prescription: '3 x 5 (RPE 7, rest 2 min)',
  measure: measure,
  weightMode: weightMode,
  restBaseSeconds: 120,
  sets: <SessionSet>[
    for (final (i, (reps, weight)) in sets.indexed)
      SessionSet(
        id: '${id ?? movement}-$i',
        position: i,
        target: '5',
        reps: reps,
        weightLb: weight,
      ),
  ],
);

WorkoutSession session(List<SessionExercise> exercises, {bool done = true}) =>
    WorkoutSession(
      id: 's',
      ownerId: 'local-a',
      day: nov13,
      program: 'Forged',
      planDay: 1,
      planWeek: 1,
      title: 'Full Body A: Back Squat',
      sessionType: 'Core',
      minutes: 45,
      startedAtUtc: DateTime.utc(2026, 11, 14, 1),
      startUtcOffset: const Duration(hours: -7),
      finishedAtUtc: done ? DateTime.utc(2026, 11, 14, 2) : null,
      finishUtcOffset: done ? const Duration(hours: -7) : null,
      finishEventId: 's-finish',
      exercises: exercises,
    );

/// The records of [exercises] against [earlier], as (new, old) by exercise.
Map<String, (double, double)> records(
  List<SessionExercise> exercises,
  Map<String, double> earlier, {
  bool done = true,
}) => <String, (double, double)>{
  for (final entry in personalRecords(
    session(exercises, done: done),
    RecordHistory(const [], nov13.iso)..heaviestBefore.addAll(earlier),
  ).entries)
    entry.key: (entry.value.weight!.now, entry.value.weight!.before),
};

void main() {
  test(
    'both records ignore a heavier warm-up and ties, including decimal ties',
    () {
      final history = RecordHistory([
        (day: '2026-11-09', movement: 'lift', weight: 100.0, volume: 501.3),
        (
          day: nov13.iso,
          movement: 'lift',
          weight: 100.0,
          volume: 501.3000000000001,
        ),
      ], nov13.iso);
      final e = lift('lift', [(5, 100)]);
      final warmed = e.withSets([
        const SessionSet(
          id: 'w',
          position: 0,
          target: '5',
          kind: SetKind.warmUp,
          reps: 10,
          weightLb: 500,
        ),
        ...e.sets,
      ]);
      expect(personalRecords(session([warmed]), history), isEmpty);
      expect(
        personalRecords(
          session([
            lift('lift', [(1, 110)]),
          ]),
          history,
        )['lift']!.weight!.now,
        110,
      );
    },
  );

  test('a lift repeated in one session shows its daily record only once', () {
    final history = RecordHistory([
      (day: '2026-11-09', movement: 'lift', weight: 150.0, volume: 500.0),
      (day: nov13.iso, movement: 'lift', weight: 130.0, volume: 750.0),
    ], nov13.iso);
    final rows = [
      lift('lift', [(3, 120)], id: 'a'),
      lift('lift', [(3, 130)], id: 'b'),
    ];
    final result = personalRecords(session(rows), history);
    expect(result.keys, ['b']);
    expect(result['b']!.weight, isNull);
    expect(result['b']!.volume, (now: 750.0, before: 500.0));
    expect(personalRecords(session(rows, done: false), history), isEmpty);
  });

  group('a personal record (choice B of the accepted record '
      '2026-12-06-workout-personal-records)', () {
    test('is a heaviest working set that beats every earlier day, with the '
        'new and the old weight', () {
      expect(
        records(
          <SessionExercise>[
            lift('Back Squat', <(int?, double?)>[(5, 135), (3, 145), (5, 140)]),
            lift('Barbell Row', <(int?, double?)>[(8, 95)]),
          ],
          <String, double>{'Back Squat': 140, 'Barbell Row': 100},
        ),
        <String, (double, double)>{'Back Squat': (145, 140)},
      );
    });

    test('is not the same weight again, however many reps or sets', () {
      expect(
        records(
          <SessionExercise>[
            lift('Back Squat', <(int?, double?)>[
              (12, 140),
              (12, 140),
              (12, 140),
              (12, 140),
            ]),
          ],
          <String, double>{'Back Squat': 140},
        ),
        isEmpty,
      );
    });

    test('is not the first time he does a lift: there is nothing to beat', () {
      expect(
        records(<SessionExercise>[
          lift('Back Squat', <(int?, double?)>[(5, 135)]),
        ], const <String, double>{}),
        isEmpty,
      );
    });

    test('is never made by a set entered halfway, a timed set or a lift with '
        'no weight', () {
      expect(
        records(
          <SessionExercise>[
            lift('Back Squat', <(int?, double?)>[(5, 135), (null, 300)]),
            lift('Front Squat', <(int?, double?)>[(0, 300)]),
            lift('Farmer Carry', <(int?, double?)>[
              (40, 100),
            ], measure: SetMeasure.seconds),
            lift('Push-Up', <(int?, double?)>[
              (30, null),
            ], weightMode: WeightMode.optional),
          ],
          <String, double>{
            'Back Squat': 135,
            'Front Squat': 95,
            'Farmer Carry': 50,
            'Push-Up': 10,
          },
        ),
        isEmpty,
      );
    });

    test('counts load added to a bodyweight lift', () {
      expect(
        records(
          <SessionExercise>[
            lift('Pull-Up', <(int?, double?)>[
              (5, 25),
            ], weightMode: WeightMode.optional),
          ],
          <String, double>{'Pull-Up': 20},
        ),
        <String, (double, double)>{'Pull-Up': (25, 20)},
      );
    });

    test('is marked once for a movement that stands twice, where the '
        'heaviest set is', () {
      expect(
        records(
          <SessionExercise>[
            lift('Back Squat', <(int?, double?)>[(5, 145)], id: 'first'),
            lift(
              'Back Squat',
              <(int?, double?)>[(5, 150)],
              id: 'second',
              position: 1,
            ),
          ],
          <String, double>{'Back Squat': 140},
        ),
        <String, (double, double)>{'second': (150, 140)},
      );
    });

    test('a workout in progress has none yet', () {
      expect(
        records(
          <SessionExercise>[
            lift('Back Squat', <(int?, double?)>[(5, 145)]),
          ],
          <String, double>{'Back Squat': 140},
          done: false,
        ),
        isEmpty,
      );
    });
  });
}
