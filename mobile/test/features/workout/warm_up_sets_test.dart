import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

/// The rules that keep warm-up sets apart (choice A of the open record
/// `2026-12-06-workout-warm-up-sets`). They are held here before any screen
/// or store has such a row: the database has no place for one yet.

SessionSet _set(
  String id,
  int position, {
  int? reps,
  double? lb,
  SetKind kind = SetKind.working,
}) => SessionSet(
  id: id,
  position: position,
  target: '5',
  reps: reps,
  weightLb: lb,
  kind: kind,
);

SessionSet _warm(String id, int position, {int? reps, double? lb}) =>
    _set(id, position, reps: reps, lb: lb, kind: SetKind.warmUp);

SessionExercise _squat(
  List<SessionSet> sets, {
  SetMeasure measure = SetMeasure.reps,
  WeightMode weightMode = WeightMode.required,
}) => SessionExercise(
  id: 'squat',
  position: 0,
  movementId: 'Back Squat',
  name: 'Barbell Back Squat',
  prescription: '3 x 5 (RPE 7, rest 2 min)',
  measure: measure,
  weightMode: weightMode,
  restBaseSeconds: 120,
  sets: sets,
);

WorkoutSession _session(SessionExercise exercise) => WorkoutSession(
  id: 's1',
  ownerId: 'owner',
  day: const LocalDate(2026, 11, 12),
  program: 'Forged',
  planDay: 1,
  planWeek: 1,
  title: 'Full Body A',
  sessionType: 'Core',
  minutes: 45,
  startedAtUtc: DateTime.utc(2026, 11, 13, 1),
  startUtcOffset: const Duration(hours: -7),
  finishEventId: 'finish',
  exercises: <SessionExercise>[exercise],
);

void main() {
  final working = <SessionSet>[
    _set('a', 0, reps: 5, lb: 200),
    _set('b', 1, reps: 5, lb: 200),
    _set('c', 2),
  ];
  final warmUps = <SessionSet>[
    _warm('w1', 0, reps: 8, lb: 45),
    _warm('w2', 1, reps: 5, lb: 135),
  ];
  final plain = _squat(working);
  final warmed = _squat(<SessionSet>[...warmUps, ...working]);

  test('pounds moved and sets logged are the same with and without them', () {
    expect(_session(plain).totals.volumeLb, 2000);
    expect(_session(plain).totals.loggedSets, 2);
    expect(_session(warmed).totals.volumeLb, 2000);
    expect(_session(warmed).totals.loggedSets, 2);
  });

  test('the sets a personal record is worked out from leave them out, also a '
      'warm-up set heavier than every working set', () {
    final exercise = _squat(<SessionSet>[
      _warm('w1', 0, reps: 1, lb: 500),
      ...working,
    ]);
    expect(exercise.countedSets.map((s) => s.id), <String>['a', 'b']);
  });

  test('"last time" leaves them out, and each working set keeps its place', () {
    expect(
      warmed.lastSets.map((s) => (s.position, s.reps, s.weightLb)),
      <(int, int, double?)>[(0, 5, 200), (1, 5, 200)],
    );
    expect(_squat(<SessionSet>[...warmUps, _set('a', 0)]).lastSets, isEmpty);
    // Also where he left a set in between empty: the place is the set's own,
    // not its number among the logged ones.
    final gap = _squat(<SessionSet>[
      ...warmUps,
      _set('a', 0, reps: 5, lb: 200),
      _set('b', 1),
      _set('c', 2, reps: 3, lb: 210),
    ]);
    expect(
      gap.lastSets.map((s) => (s.position, s.reps, s.weightLb)),
      <(int, int, double?)>[(0, 5, 200), (2, 3, 210)],
    );
  });

  test('they are called W1, W2 and the working sets stay Set 1, Set 2', () {
    expect(warmed.sets.map(warmed.labelOf), <String>[
      'W1',
      'W2',
      'Set 1',
      'Set 2',
      'Set 3',
    ]);
  });

  test('four at most, and they take nothing from the twelve working sets', () {
    expect(plain.canAddWarmUpSet, isTrue);
    final four = <SessionSet>[for (var i = 0; i < 4; i++) _warm('w$i', i)];
    expect(_squat(<SessionSet>[...four, ...working]).canAddWarmUpSet, isFalse);
    expect(
      _squat(<SessionSet>[...four.skip(1), ...working]).canAddWarmUpSet,
      isTrue,
    );

    final eleven = <SessionSet>[for (var i = 0; i < 11; i++) _set('s$i', i)];
    expect(_squat(<SessionSet>[...four, ...eleven]).canAddSet, isTrue);
    expect(
      _squat(<SessionSet>[...four, ...eleven, _set('s11', 11)]).canAddSet,
      isFalse,
    );
    // An exercise that is only marked done has no sets to warm up for.
    expect(_squat(working, measure: SetMeasure.tick).canAddWarmUpSet, isFalse);
  });

  test('one may be removed while it is empty, like a row he added; a working '
      'set of the plan never may', () {
    final empty = _warm('w3', 2);
    final exercise = _squat(<SessionSet>[...warmUps, empty, ...working]);
    expect(exercise.canRemove(empty), isTrue);
    expect(exercise.canRemove(warmUps.first), isFalse);
    expect(exercise.canRemove(working.last), isFalse);
  });

  group('the check before Finish', () {
    FinishCheck check(List<SessionSet> sets, {WeightMode? mode}) =>
        checkBeforeFinish(
          _session(_squat(sets, weightMode: mode ?? WeightMode.required)),
        );

    test('a whole warm-up set and an empty one are not mentioned', () {
      final done = working.take(2).toList();
      expect(
        check(<SessionSet>[...warmUps, _warm('w3', 2), ...done]).clear,
        isTrue,
      );
    });

    test('one entered halfway never holds Finish up: it is said to be not '
        'counted, by its own name', () {
      final found = check(<SessionSet>[
        _warm('w1', 0, reps: 8),
        _warm('w2', 1, lb: 95),
        working.first,
      ]);
      expect(found.fixes, isEmpty);
      expect(found.uncounted.map((i) => i.text), <String>[
        'Barbell Back Squat, W1: reps but no weight',
        'Barbell Back Squat, W2: a weight but no reps',
      ]);
      expect(found.onlyBlanks, isFalse);
    });

    test('a bodyweight warm-up set with reps is whole', () {
      expect(
        check(<SessionSet>[
          _warm('w1', 0, reps: 8),
          _set('a', 0, reps: 5),
        ], mode: WeightMode.optional).clear,
        isTrue,
      );
    });

    test('the working sets are checked as before, by their own numbers', () {
      final found = check(<SessionSet>[
        ...warmUps,
        _set('a', 0, reps: 5),
        _set('b', 1),
      ]);
      expect(
        found.fixes.single.text,
        'Barbell Back Squat, Set 1: add the weight',
      );
      expect(
        found.uncounted.single.text,
        'Barbell Back Squat, Set 2: nothing entered',
      );
    });
  });
}
