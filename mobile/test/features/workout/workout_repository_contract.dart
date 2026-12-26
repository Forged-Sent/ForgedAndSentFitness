import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/core/send_state.dart';
import 'package:forged_and_sent/src/features/today/data/day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/rule_r2.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import '../../support/event_ids.dart';

const String ownerA = 'local-a';
const String ownerB = 'local-b';

const LocalDate nov9 = LocalDate(2026, 11, 9);
const LocalDate nov11 = LocalDate(2026, 11, 11);
const LocalDate nov12 = LocalDate(2026, 11, 12);
const LocalDate nov13 = LocalDate(2026, 11, 13);

/// The two stores a workout touches: its own, and the day's boxes.
typedef WorkoutStores = ({WorkoutRepository workouts, DayRepository days});

/// One exercise for a session a test starts. Ids are made from [tag], so a
/// test can name its sets: `<tag>-s0`, `<tag>-s1`, ...
SessionExercise exercise(
  String tag, {
  required int position,
  required String movementId,
  String? name,
  String prescription = '3 x 5 (RPE 7, rest 2 min)',
  SetMeasure measure = SetMeasure.reps,
  WeightMode weightMode = WeightMode.required,
  int sets = 3,
}) => SessionExercise(
  id: tag,
  position: position,
  movementId: movementId,
  name: name ?? movementId,
  prescription: prescription,
  measure: measure,
  weightMode: weightMode,
  restBaseSeconds: restBaseFor(prescription),
  sets: <SessionSet>[
    for (var i = 0; i < sets; i++)
      SessionSet(id: '$tag-s$i', position: i, target: '5'),
  ],
);

/// A session about to be started at [at]. Its id is [id] and its finish
/// event is [eid] of `<id>-finish`.
NewSession newSession(
  String id,
  DateTime at, {
  String owner = ownerA,
  List<SessionExercise>? exercises,
  List<int> superset = const <int>[],
}) => NewSession(
  id: id,
  ownerId: owner,
  program: 'Forged',
  planDay: 1,
  planWeek: 1,
  title: 'Full Body A: Back Squat',
  sessionType: 'Core',
  minutes: 45,
  startedAt: at,
  finishEventId: eid('$id-finish'),
  superset: superset,
  exercises:
      exercises ??
      <SessionExercise>[
        exercise('$id-squat', position: 0, movementId: 'Back Squat'),
        exercise(
          '$id-plank',
          position: 1,
          movementId: 'Plank',
          prescription: '2 x 25 sec',
          measure: SetMeasure.seconds,
          weightMode: WeightMode.none,
          sets: 2,
        ),
      ],
);

/// The rules every store of workout plans and sessions must follow. Run
/// against the Drift store and the in-memory one, so the two cannot drift
/// apart.
void workoutRepositoryContract(Future<WorkoutStores> Function() create) {
  late WorkoutRepository workouts;
  late DayRepository days;

  setUp(() async {
    final stores = await create();
    workouts = stores.workouts;
    days = stores.days;
  });

  Future<WorkoutSession?> session(LocalDate day, {String owner = ownerA}) =>
      workouts.watchSession(owner, day).first;

  Future<bool> workoutBox(LocalDate day, {String owner = ownerA}) async =>
      (await days.watchDay(owner, day).first).isDone(DayItems.workout);

  group('the plan', () {
    test('a new member has none', () async {
      expect(await workouts.watchPlan(ownerA).first, isNull);
    });

    test('is made once and never replaced by asking again', () async {
      final first = await workouts.ensurePlan(
        ownerA,
        () => WorkoutPlan.startingFor(nov12),
      );
      final again = await workouts.ensurePlan(
        ownerA,
        () => WorkoutPlan.startingFor(const LocalDate(2027, 1, 1)),
      );

      expect(first.start, nov9);
      expect(again, first);
      expect(await workouts.watchPlan(ownerA).first, first);
    });

    test('comes back as it was saved', () async {
      final plan = WorkoutPlan(
        program: 'Forged',
        equipment: 'Dumbbells Only',
        restWeekday: DateTime.saturday,
        liftWeekdays: const <int>[7, 2, 4],
        fourthDay: true,
        start: const LocalDate(2026, 11, 8),
      );
      await workouts.savePlan(ownerA, plan);

      expect(await workouts.watchPlan(ownerA).first, plan);
    });

    test('belongs to one owner', () async {
      await workouts.ensurePlan(ownerA, () => WorkoutPlan.startingFor(nov12));

      expect(await workouts.watchPlan(ownerB).first, isNull);
    });
  });

  group('starting a session', () {
    test('a day with no session has none', () async {
      expect(await session(nov12), isNull);
      expect(await workouts.watchOpenSession(ownerA).first, isNull);
    });

    test('stores every exercise with its movement id and prescription '
        '(review finding U3)', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );

      final stored = (await session(nov12))!;
      expect(stored.id, 's1');
      expect(stored.day, nov12);
      expect(stored.title, 'Full Body A: Back Squat');
      expect(stored.finished, isFalse);
      expect(stored.finishEventId, eid('s1-finish'));
      expect(stored.startedAtUtc, DateTime(2026, 11, 12, 18, 10).toUtc());
      expect(
        stored.startUtcOffset,
        DateTime(2026, 11, 12, 18, 10).timeZoneOffset,
      );
      expect(stored.exercises.map((e) => e.movementId), <String>[
        'Back Squat',
        'Plank',
      ]);
      expect(stored.exercises.map((e) => e.prescription), <String>[
        '3 x 5 (RPE 7, rest 2 min)',
        '2 x 25 sec',
      ]);
      expect(stored.exercises.first.measure, SetMeasure.reps);
      expect(stored.exercises.first.weightMode, WeightMode.required);
      expect(stored.exercises.first.restBaseSeconds, 120);
      expect(stored.exercises.last.measure, SetMeasure.seconds);
      expect(stored.exercises.first.sets.map((s) => s.id), <String>[
        's1-squat-s0',
        's1-squat-s1',
        's1-squat-s2',
      ]);
      expect(stored.exercises.first.sets.every((s) => s.reps == null), isTrue);
    });

    test('a session keeps the superset mark it was started with, and one '
        'started without a mark has none', () async {
      await workouts.startSession(
        newSession(
          'marked',
          DateTime(2026, 11, 12, 18, 10),
          superset: <int>[0, 1],
        ),
      );
      await workouts.startSession(
        newSession('plain', DateTime(2026, 11, 13, 18, 10)),
      );

      final marked = (await session(nov12))!;
      expect(marked.superset, <int>[0, 1]);
      expect(marked.supersetLabels, <String?>['A1', 'A2']);
      expect((await workouts.readSession(ownerA, nov12))!.superset, <int>[
        0,
        1,
      ]);
      final plain = (await session(nov13))!;
      expect(plain.superset, isEmpty);
      expect(plain.supersetLabels, <String?>[null, null]);
    });

    test('the mark stays with the session through every later change, and '
        'when it is finished', () async {
      await workouts.startSession(
        newSession(
          'marked',
          DateTime(2026, 11, 12, 18, 10),
          superset: <int>[0, 1],
        ),
      );

      await workouts.setReps('marked-squat-s0', 5);
      await workouts.setWeight('marked-squat-s0', 135);
      await workouts.addSet('marked-squat', setId: 'extra');
      await workouts.setRest('marked-squat', baseSeconds: 105);
      expect((await session(nov12))!.superset, <int>[0, 1]);

      await workouts.finishSession('marked', DateTime(2026, 11, 12, 19));
      final finished = (await session(nov12))!;
      expect(finished.finished, isTrue);
      expect(finished.superset, <int>[0, 1]);
    });

    test('a second start on the same day starts nothing new', () async {
      final first = await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      final second = await workouts.startSession(
        newSession('s2', DateTime(2026, 11, 12, 18, 11)),
      );

      expect(first.id, 's1');
      expect(second.id, 's1');
      expect((await session(nov12))!.id, 's1');
      expect(
        (await session(nov12))!.startedAtUtc,
        DateTime(2026, 11, 12, 18, 10).toUtc(),
      );
    });

    test('one owner never sees another owner\'s session', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );

      expect(await session(nov12, owner: ownerB), isNull);
      expect(await workouts.watchOpenSession(ownerB).first, isNull);
    });
  });

  group('logging', () {
    setUp(
      () => workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      ),
    );

    test('what is entered for a set is stored, and can be cleared', () async {
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 132.5);
      await workouts.setReps('s1-squat-s1', 4);

      var squat = (await session(nov12))!.exercises.first;
      expect(squat.sets[0].reps, 5);
      expect(squat.sets[0].weightLb, 132.5);
      expect(squat.sets[1].reps, 4);
      expect(squat.sets[1].weightLb, isNull);
      expect(squat.isLogged(squat.sets[0]), isTrue);
      expect(squat.isLogged(squat.sets[1]), isFalse);

      await workouts.setReps('s1-squat-s0', null);
      await workouts.setWeight('s1-squat-s0', null);
      squat = (await session(nov12))!.exercises.first;
      expect(squat.sets[0].reps, isNull);
      expect(squat.sets[0].weightLb, isNull);
    });

    test('a tick is stored and can be taken back', () async {
      await workouts.setTicked('s1-plank-s0', ticked: true);
      expect((await session(nov12))!.exercises.last.sets[0].ticked, isTrue);

      await workouts.setTicked('s1-plank-s0', ticked: false);
      expect((await session(nov12))!.exercises.last.sets[0].ticked, isFalse);
    });

    test('one read gives the session as it is stored at that moment', () async {
      expect(await workouts.readSession(ownerA, nov9), isNull);
      expect(await workouts.readSession(ownerB, nov12), isNull);
      final before = (await workouts.readSession(ownerA, nov12))!;
      expect(before.id, 's1');
      expect(before.exercises.map((e) => e.movementId), <String>[
        'Back Squat',
        'Plank',
      ]);
      expect(before.exercises.first.sets[0].reps, isNull);
      expect(before.finished, isFalse);

      // Straight after each change is stored, with nobody watching.
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 135);
      await workouts.setTicked('s1-plank-s0', ticked: true);
      var stored = (await workouts.readSession(ownerA, nov12))!;
      expect(stored.exercises.first.sets[0].reps, 5);
      expect(stored.exercises.first.sets[0].weightLb, 135);
      expect(stored.exercises.last.sets[0].ticked, isTrue);

      await workouts.finishSession('s1', DateTime(2026, 11, 12, 19));
      stored = (await workouts.readSession(ownerA, nov12))!;
      expect(stored.finished, isTrue);
      expect(stored.finishedAtUtc, DateTime(2026, 11, 12, 19).toUtc());
    });

    test('every change reaches whoever is watching the session', () async {
      final seen = <int?>[];
      final watching = workouts
          .watchSession(ownerA, nov12)
          .listen((s) => seen.add(s?.exercises.first.sets[0].reps));
      addTearDown(watching.cancel);
      await pumpEventQueue();

      await workouts.setReps('s1-squat-s0', 5);
      await pumpEventQueue();
      await workouts.setReps('s1-squat-s0', 6);
      await pumpEventQueue();

      expect(seen.first, isNull);
      expect(seen.last, 6);
      expect(seen, contains(5));
    });

    test(
      'the rest timer is stored as an instant, a remainder, or neither',
      () async {
        final endsAt = DateTime.utc(2026, 11, 13, 0, 12, 30);

        await workouts.setRest('s1-squat', baseSeconds: 135, endsAtUtc: endsAt);
        var squat = (await session(nov12))!.exercises.first;
        expect(squat.restBaseSeconds, 135);
        expect(squat.restEndsAtUtc, endsAt);
        expect(squat.restPausedSeconds, isNull);
        expect(
          squat.restAt(endsAt.subtract(const Duration(seconds: 40))).left,
          40,
        );

        await workouts.setRest('s1-squat', baseSeconds: 135, pausedSeconds: 40);
        squat = (await session(nov12))!.exercises.first;
        expect(squat.restEndsAtUtc, isNull);
        expect(squat.restPausedSeconds, 40);
        expect(squat.restAt(endsAt).paused, isTrue);

        await workouts.setRest('s1-squat', baseSeconds: 135);
        squat = (await session(nov12))!.exercises.first;
        expect(squat.restEndsAtUtc, isNull);
        expect(squat.restPausedSeconds, isNull);
        expect(squat.restAt(endsAt).left, 135);
      },
    );
  });

  group('the rests that are running (what the alert follows)', () {
    final endsAt = DateTime.utc(2026, 11, 13, 1, 12, 30);

    setUp(() async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
    });

    test('none before a rest is started', () async {
      expect(await workouts.restEnds(ownerA), isEmpty);
    });

    test('a started rest is there with the instant it was stored with, in '
        'UTC, also once that instant has passed', () async {
      await workouts.setRest('s1-squat', baseSeconds: 120, endsAtUtc: endsAt);

      final ends = await workouts.restEnds(ownerA);
      expect(ends, <String, DateTime>{'s1-squat': endsAt});
      expect(ends.values.single.isUtc, isTrue);
    });

    test('each exercise has its own', () async {
      final later = endsAt.add(const Duration(seconds: 45));
      await workouts.setRest('s1-squat', baseSeconds: 120, endsAtUtc: endsAt);
      await workouts.setRest('s1-plank', baseSeconds: 60, endsAtUtc: later);

      expect(await workouts.restEnds(ownerA), <String, DateTime>{
        's1-squat': endsAt,
        's1-plank': later,
      });
    });

    test('a paused rest and one put back are not there', () async {
      await workouts.setRest('s1-squat', baseSeconds: 120, endsAtUtc: endsAt);
      await workouts.setRest('s1-squat', baseSeconds: 120, pausedSeconds: 40);
      expect(await workouts.restEnds(ownerA), isEmpty);

      await workouts.setRest('s1-squat', baseSeconds: 120, endsAtUtc: endsAt);
      await workouts.setRest('s1-squat', baseSeconds: 120);
      expect(await workouts.restEnds(ownerA), isEmpty);
    });

    test('a rest left running is gone once its workout is finished', () async {
      await workouts.setRest('s1-squat', baseSeconds: 120, endsAtUtc: endsAt);

      await workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));

      expect(await workouts.restEnds(ownerA), isEmpty);
    });

    test('one owner never gets another owner\'s', () async {
      await workouts.startSession(
        newSession('s2', DateTime(2026, 11, 12, 19), owner: ownerB),
      );
      await workouts.setRest('s2-squat', baseSeconds: 120, endsAtUtc: endsAt);

      expect(await workouts.restEnds(ownerA), isEmpty);
      expect(await workouts.restEnds(ownerB), <String, DateTime>{
        's2-squat': endsAt,
      });
    });

    test('an unfinished workout of an earlier day still counts', () async {
      await workouts.setRest('s1-squat', baseSeconds: 120, endsAtUtc: endsAt);
      await workouts.startSession(
        newSession('s3', DateTime(2026, 11, 13, 18, 10)),
      );

      expect(await workouts.restEnds(ownerA), <String, DateTime>{
        's1-squat': endsAt,
      });
    });
  });

  group('adding and removing a set', () {
    setUp(
      () => workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      ),
    );

    Future<List<SessionSet>> squatSets() async =>
        (await session(nov12))!.exercises.first.sets;

    List<(String, int)> placed(List<SessionSet> sets) => <(String, int)>[
      for (final set in sets) (set.id, set.position),
    ];

    test('an added set is one more row at the end, with the target of the '
        'set before it and nothing entered', () async {
      expect(await workouts.addSet('s1-squat', setId: 'extra-1'), isTrue);

      final sets = await squatSets();
      expect(placed(sets), <(String, int)>[
        ('s1-squat-s0', 0),
        ('s1-squat-s1', 1),
        ('s1-squat-s2', 2),
        ('extra-1', 3),
      ]);
      expect(sets.last.target, '5');
      expect(sets.last.isBlank, isTrue);
      // The other exercise keeps its two rows.
      expect((await session(nov12))!.exercises.last.sets, hasLength(2));
    });

    test('an added set is logged like any other', () async {
      await workouts.addSet('s1-squat', setId: 'extra-1');
      await workouts.setReps('extra-1', 5);
      await workouts.setWeight('extra-1', 150);

      final squat = (await session(nov12))!.exercises.first;
      expect(squat.sets.last.reps, 5);
      expect(squat.sets.last.weightLb, 150);
      expect(squat.isLogged(squat.sets.last), isTrue);
      expect(squat.isAdded(squat.sets.last), isTrue);
      expect(squat.isAdded(squat.sets[2]), isFalse);
    });

    test('the twelfth row is the last: nothing more is added', () async {
      for (var i = 0; i < maxSets - 3; i++) {
        expect(await workouts.addSet('s1-squat', setId: 'extra-$i'), isTrue);
      }
      expect(await squatSets(), hasLength(maxSets));

      expect(await workouts.addSet('s1-squat', setId: 'one-too-many'), isFalse);
      final sets = await squatSets();
      expect(sets, hasLength(maxSets));
      expect(
        sets.map((s) => s.position),
        List<int>.generate(maxSets, (i) => i),
      );
    });

    test('an id a set already has is not used twice: nothing is added, and '
        'the set that has it keeps what it holds', () async {
      await workouts.addSet('s1-squat', setId: 'extra-1');
      await workouts.setReps('extra-1', 5);

      // The same add asked for again, the same id for another exercise,
      // and the id of a row from the plan.
      expect(await workouts.addSet('s1-squat', setId: 'extra-1'), isFalse);
      expect(await workouts.addSet('s1-plank', setId: 'extra-1'), isFalse);
      expect(await workouts.addSet('s1-squat', setId: 's1-squat-s0'), isFalse);

      final sets = await squatSets();
      expect(sets, hasLength(4));
      expect(sets.last.id, 'extra-1');
      expect(sets.last.reps, 5);
      expect((await session(nov12))!.exercises.last.sets, hasLength(2));
      // And it is still removed as one row, once he clears it.
      await workouts.setReps('extra-1', null);
      expect(await workouts.removeSet('extra-1'), isTrue);
      expect(await squatSets(), hasLength(3));
    });

    test('nothing is added to an exercise that is only marked done, or to '
        'one that does not exist', () async {
      await workouts.startSession(
        newSession(
          'rec',
          DateTime(2026, 11, 13, 7),
          exercises: <SessionExercise>[
            exercise(
              'rec-walk',
              position: 0,
              movementId: 'Zone 2 Cardio',
              prescription: '12 min easy, conversational pace',
              measure: SetMeasure.tick,
              weightMode: WeightMode.none,
              sets: 1,
            ),
          ],
        ),
      );

      expect(await workouts.addSet('rec-walk', setId: 'extra-1'), isFalse);
      expect(await workouts.addSet('no-such-exercise', setId: 'x'), isFalse);
      expect((await session(nov13))!.exercises.single.sets, hasLength(1));
    });

    test('a set he added can be removed while it is empty, and the rows '
        'after it move up with what they hold', () async {
      await workouts.addSet('s1-squat', setId: 'extra-1');
      await workouts.addSet('s1-squat', setId: 'extra-2');
      await workouts.setReps('extra-2', 6);
      await workouts.setWeight('extra-2', 100);

      expect(await workouts.removeSet('extra-1'), isTrue);

      final sets = await squatSets();
      expect(placed(sets), <(String, int)>[
        ('s1-squat-s0', 0),
        ('s1-squat-s1', 1),
        ('s1-squat-s2', 2),
        ('extra-2', 3),
      ]);
      expect(sets.last.reps, 6);
      expect(sets.last.weightLb, 100);
    });

    test('a row from the plan is never removed, empty or not', () async {
      expect(await workouts.removeSet('s1-squat-s2'), isFalse);
      expect(await workouts.removeSet('s1-plank-s1'), isFalse);
      // Not even once rows stand after it.
      await workouts.addSet('s1-squat', setId: 'extra-1');
      expect(await workouts.removeSet('s1-squat-s0'), isFalse);

      expect(await squatSets(), hasLength(4));
      expect((await session(nov12))!.exercises.last.sets, hasLength(2));
    });

    test('a set he added is not removed while anything is entered in it: he '
        'clears it first', () async {
      await workouts.addSet('s1-squat', setId: 'extra-1');

      await workouts.setReps('extra-1', 5);
      expect(await workouts.removeSet('extra-1'), isFalse);
      // A zero is something he typed.
      await workouts.setReps('extra-1', 0);
      expect(await workouts.removeSet('extra-1'), isFalse);
      await workouts.setReps('extra-1', null);
      await workouts.setWeight('extra-1', 45);
      expect(await workouts.removeSet('extra-1'), isFalse);
      expect(await squatSets(), hasLength(4));

      await workouts.setWeight('extra-1', null);
      expect(await workouts.removeSet('extra-1'), isTrue);
      expect(await squatSets(), hasLength(3));
    });

    test('a set that does not exist is not removed', () async {
      expect(await workouts.removeSet('no-such-set'), isFalse);
      expect(await squatSets(), hasLength(3));
    });

    test(
      'in a finished session nothing is added and nothing removed',
      () async {
        await workouts.addSet('s1-squat', setId: 'extra-1');
        await workouts.finishSession('s1', DateTime(2026, 11, 12, 19));

        expect(await workouts.addSet('s1-squat', setId: 'extra-2'), isFalse);
        expect(await workouts.removeSet('extra-1'), isFalse);
        expect(await squatSets(), hasLength(4));
      },
    );

    test('whoever is watching the session hears of a set added and of a '
        'set removed', () async {
      final seen = <int>[];
      final watching = workouts
          .watchSession(ownerA, nov12)
          .listen((s) => seen.add(s!.exercises.first.sets.length));
      addTearDown(watching.cancel);
      await pumpEventQueue();

      await workouts.addSet('s1-squat', setId: 'extra-1');
      await pumpEventQueue();
      await workouts.removeSet('extra-1');
      await pumpEventQueue();

      expect(seen.first, 3);
      expect(seen, contains(4));
      expect(seen.last, 3);
    });

    test('"last time" gives an added set at its own place, and at the place '
        'it moved up to when a row before it was removed', () async {
      await workouts.addSet('s1-squat', setId: 'extra-1');
      await workouts.addSet('s1-squat', setId: 'extra-2');
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 135);
      await workouts.setReps('extra-2', 3);
      await workouts.setWeight('extra-2', 150);

      var last = (await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: <String>['Back Squat'],
      ))['Back Squat']!;
      expect(last.at(0)!.weightLb, 135);
      expect(last.at(3), isNull);
      expect(last.at(4)!.reps, 3);
      expect(last.at(4)!.weightLb, 150);

      await workouts.removeSet('extra-1');
      last = (await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: <String>['Back Squat'],
      ))['Back Squat']!;
      expect(last.at(3)!.reps, 3);
      expect(last.at(3)!.weightLb, 150);
      expect(last.at(4), isNull);
    });
  });

  group('finishing', () {
    test('finishes the session and checks the day\'s Workout box', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      expect(await workoutBox(nov12), isFalse);

      final outcome = await workouts.finishSession(
        's1',
        DateTime(2026, 11, 12, 18, 52),
      );

      expect(outcome, FinishOutcome.finished);
      final stored = (await session(nov12))!;
      expect(stored.finished, isTrue);
      expect(stored.finishedAtUtc, DateTime(2026, 11, 12, 18, 52).toUtc());
      expect(
        stored.elapsedAt(DateTime(2030, 1, 1)),
        const Duration(minutes: 42),
      );
      expect(await workoutBox(nov12), isTrue);
      expect(await workouts.watchOpenSession(ownerA).first, isNull);
    });

    test('twice records one completion (P07 acceptance 2)', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );

      final first = await workouts.finishSession(
        's1',
        DateTime(2026, 11, 12, 18, 52),
      );
      final second = await workouts.finishSession(
        's1',
        DateTime(2026, 11, 12, 19, 30),
      );

      expect(first, FinishOutcome.finished);
      expect(second, FinishOutcome.alreadyFinished);
      final events = await days.eventsFor(ownerA, nov12, DayItems.workout);
      expect(events, hasLength(1));
      expect(events.single.id, eid('s1-finish'));
      expect(events.single.done, isTrue);
      // The first finish stands.
      expect(
        (await session(nov12))!.finishedAtUtc,
        DateTime(2026, 11, 12, 18, 52).toUtc(),
      );
      expect(await workoutBox(nov12), isTrue);
    });

    test('two finishes asked for at the same moment record one '
        'completion, and one finish time stands', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      final times = <DateTime>[
        DateTime(2026, 11, 12, 18, 52),
        DateTime(2026, 11, 12, 18, 53),
      ];

      // Neither waits for the other, as two quick taps would not.
      final outcomes = await Future.wait(<Future<FinishOutcome>>[
        workouts.finishSession('s1', times[0]),
        workouts.finishSession('s1', times[1]),
      ]);

      expect(
        outcomes,
        unorderedEquals(<FinishOutcome>[
          FinishOutcome.finished,
          FinishOutcome.alreadyFinished,
        ]),
      );
      expect(
        await days.eventsFor(ownerA, nov12, DayItems.workout),
        hasLength(1),
      );
      // The time that stands is the time of the finish that finished it.
      final winner = times[outcomes.indexOf(FinishOutcome.finished)];
      expect((await session(nov12))!.finishedAtUtc, winner.toUtc());
      expect(await workoutBox(nov12), isTrue);
    });

    test('a session started at 23:50 can be finished at 00:10, and it '
        'belongs to the day it started on (P07 acceptance 3)', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 23, 50)),
      );
      await workouts.setReps('s1-squat-s0', 5);

      // Past midnight it is still open, and still logs.
      expect((await workouts.watchOpenSession(ownerA).first)!.id, 's1');
      await workouts.setWeight('s1-squat-s0', 135);

      final outcome = await workouts.finishSession(
        's1',
        DateTime(2026, 11, 13, 0, 10),
      );

      expect(outcome, FinishOutcome.finished);
      final stored = (await session(nov12))!;
      expect(stored.day, nov12);
      expect(stored.finished, isTrue);
      expect(
        stored.elapsedAt(DateTime(2026, 11, 13, 9)),
        const Duration(minutes: 20),
      );
      expect(stored.exercises.first.sets[0].weightLb, 135);
      // The box of the day it started on, not of the day it ended on.
      expect(await workoutBox(nov12), isTrue);
      expect(await workoutBox(nov13), isFalse);
      expect(await session(nov13), isNull);
      final event = (await days.eventsFor(
        ownerA,
        nov12,
        DayItems.workout,
      )).single;
      expect(event.day, nov12);
      expect(event.tapLocalDate, nov13);
    });

    test('a finished session is locked: nothing in it can change', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 135);
      await workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));

      await workouts.setReps('s1-squat-s0', 99);
      await workouts.setWeight('s1-squat-s0', 999);
      await workouts.setTicked('s1-plank-s0', ticked: true);
      await workouts.setRest(
        's1-squat',
        baseSeconds: 15,
        endsAtUtc: DateTime.utc(2030),
      );

      final stored = (await session(nov12))!;
      expect(stored.exercises.first.sets[0].reps, 5);
      expect(stored.exercises.first.sets[0].weightLb, 135);
      expect(stored.exercises.last.sets[0].ticked, isFalse);
      expect(stored.exercises.first.restBaseSeconds, 120);
      expect(stored.exercises.first.restEndsAtUtc, isNull);
    });

    test('stops a rest timer that was left running', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      await workouts.setRest(
        's1-squat',
        baseSeconds: 120,
        endsAtUtc: DateTime.utc(2026, 11, 13, 3),
      );

      await workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));

      expect((await session(nov12))!.exercises.first.restEndsAtUtc, isNull);
    });

    test('changing the plan afterwards does not alter the finished session '
        '(P07 acceptance 4)', () async {
      final plan = await workouts.ensurePlan(
        ownerA,
        () => WorkoutPlan.startingFor(nov12),
      );
      await workouts.startSession(
        newSession(
          's1',
          DateTime(2026, 11, 12, 18, 10),
          exercises: <SessionExercise>[
            exercise(
              's1-squat',
              position: 0,
              movementId: 'Back Squat',
              name: 'Barbell Back Squat',
            ),
          ],
        ),
      );
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 135);
      await workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));
      final before = (await session(nov12))!;

      // Other equipment, another rest day, other lifting days, a later
      // start: everything a plan holds.
      await workouts.savePlan(
        ownerA,
        plan.copyWith(
          equipment: 'Bodyweight Only',
          restWeekday: DateTime.saturday,
          liftWeekdays: const <int>[7, 2, 4],
          fourthDay: true,
          start: const LocalDate(2026, 12, 6),
        ),
      );

      final after = (await session(nov12))!;
      expect(after.day, before.day);
      expect(after.title, before.title);
      expect(after.planDay, before.planDay);
      expect(after.planWeek, before.planWeek);
      expect(after.finishedAtUtc, before.finishedAtUtc);
      expect(after.exercises.single.movementId, 'Back Squat');
      expect(after.exercises.single.name, 'Barbell Back Squat');
      expect(after.exercises.single.prescription, '3 x 5 (RPE 7, rest 2 min)');
      expect(after.exercises.single.weightMode, WeightMode.required);
      expect(after.exercises.single.sets[0].reps, 5);
      expect(after.exercises.single.sets[0].weightLb, 135);
      expect(after.totals.volumeLb, 675);
      expect(await workoutBox(nov12), isTrue);
    });

    test('a session that does not exist cannot be finished', () async {
      await expectLater(
        workouts.finishSession('nothing', DateTime(2026, 11, 12, 18, 52)),
        throwsStateError,
      );
    });
  });

  group('discarding a workout in progress (record '
      '2026-12-05-workout-never-finished, choice A)', () {
    test('deletes the session with every exercise and set, and checks no '
        'box', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 135);
      await workouts.setReps('s1-plank-s0', 25);
      expect(await workouts.addSet('s1-squat', setId: 'extra-1'), isTrue);

      expect(await workouts.discardSession('s1'), isTrue);

      expect(await session(nov12), isNull);
      expect(await workouts.readSession(ownerA, nov12), isNull);
      expect(await workouts.watchOpenSession(ownerA).first, isNull);
      expect(await workoutBox(nov12), isFalse);
      expect(await days.eventsFor(ownerA, nov12, DayItems.workout), isEmpty);
      // Nothing he logged in it is "last time" any more.
      expect(
        await workouts.lastTimes(
          ownerA,
          before: nov13,
          movementIds: <String>['Back Squat'],
        ),
        isEmpty,
      );
      // A change that comes for one of its sets afterwards finds nothing.
      await workouts.setReps('s1-squat-s1', 4);
      expect(await session(nov12), isNull);
    });

    test(
      'the open session is then the one started before it, or none',
      () async {
        await workouts.startSession(
          newSession('s1', DateTime(2026, 11, 11, 18, 10)),
        );
        await workouts.startSession(
          newSession('s2', DateTime(2026, 11, 12, 18, 10)),
        );

        expect(await workouts.discardSession('s2'), isTrue);
        expect((await workouts.watchOpenSession(ownerA).first)!.id, 's1');
        expect(
          (await workouts.watchOpenSession(ownerA, before: nov13).first)!.id,
          's1',
        );

        expect(await workouts.discardSession('s1'), isTrue);
        expect(await workouts.watchOpenSession(ownerA).first, isNull);
      },
    );

    test(
      'a finished workout is never discarded: it and its box are kept',
      () async {
        await workouts.startSession(
          newSession('s1', DateTime(2026, 11, 12, 18, 10)),
        );
        await workouts.setReps('s1-squat-s0', 5);
        await workouts.setWeight('s1-squat-s0', 135);
        await workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));

        expect(await workouts.discardSession('s1'), isFalse);

        final stored = (await session(nov12))!;
        expect(stored.finished, isTrue);
        expect(stored.exercises.first.sets[0].reps, 5);
        expect(stored.exercises.first.sets[0].weightLb, 135);
        expect(await workoutBox(nov12), isTrue);
        expect(
          await days.eventsFor(ownerA, nov12, DayItems.workout),
          hasLength(1),
        );
      },
    );

    test('a session that does not exist is not discarded, and asking twice '
        'deletes once', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );

      expect(await workouts.discardSession('nothing'), isFalse);
      expect((await session(nov12))!.id, 's1');

      expect(await workouts.discardSession('s1'), isTrue);
      expect(await workouts.discardSession('s1'), isFalse);
    });

    test('only that session goes: another day\'s and another owner\'s are '
        'kept, with their sets', () async {
      await workouts.startSession(
        newSession('s11', DateTime(2026, 11, 11, 18, 10)),
      );
      await workouts.setReps('s11-squat-s0', 6);
      await workouts.startSession(
        newSession('s12', DateTime(2026, 11, 12, 18, 10)),
      );
      await workouts.startSession(
        newSession('b12', DateTime(2026, 11, 12, 18, 10), owner: ownerB),
      );
      await workouts.setReps('b12-squat-s0', 7);

      expect(await workouts.discardSession('s12'), isTrue);

      expect(await session(nov12), isNull);
      final kept = (await session(nov11))!;
      expect(kept.id, 's11');
      expect(kept.exercises.first.sets[0].reps, 6);
      expect(kept.exercises.map((e) => e.sets.length), <int>[3, 2]);
      final other = (await session(nov12, owner: ownerB))!;
      expect(other.id, 'b12');
      expect(other.exercises.first.sets[0].reps, 7);
    });

    test(
      'a rest left running goes with it, so no alert waits for it',
      () async {
        await workouts.startSession(
          newSession('s1', DateTime(2026, 11, 12, 18, 10)),
        );
        await workouts.setRest(
          's1-squat',
          baseSeconds: 120,
          endsAtUtc: DateTime.utc(2026, 11, 13, 1, 30),
        );
        expect(await workouts.restEnds(ownerA), hasLength(1));

        await workouts.discardSession('s1');

        expect(await workouts.restEnds(ownerA), isEmpty);
      },
    );

    test('whoever is watching the session hears that it is gone', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      final heard = <String?>[];
      final listening = workouts
          .watchSession(ownerA, nov12)
          .listen((s) => heard.add(s?.id));
      addTearDown(listening.cancel);
      await pumpEventQueue();
      expect(heard, <String?>['s1']);

      await workouts.discardSession('s1');
      await pumpEventQueue();

      expect(heard.last, isNull);
    });
  });

  group('the open session', () {
    test('is the one most recently started and not finished', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 11, 18, 10)),
      );
      await workouts.startSession(
        newSession('s2', DateTime(2026, 11, 12, 18, 10)),
      );
      expect((await workouts.watchOpenSession(ownerA).first)!.id, 's2');

      await workouts.finishSession('s2', DateTime(2026, 11, 12, 19));
      expect((await workouts.watchOpenSession(ownerA).first)!.id, 's1');

      await workouts.finishSession('s1', DateTime(2026, 11, 12, 19, 5));
      expect(await workouts.watchOpenSession(ownerA).first, isNull);
    });

    test(
      'asked for before a day, is the newest one of an earlier day',
      () async {
        await workouts.startSession(
          newSession('s9', DateTime(2026, 11, 9, 18, 10)),
        );
        await workouts.startSession(
          newSession('s11', DateTime(2026, 11, 11, 18, 10)),
        );
        await workouts.startSession(
          newSession('s13', DateTime(2026, 11, 13, 18, 10)),
        );
        await workouts.startSession(
          newSession('other', DateTime(2026, 11, 10, 18, 10), owner: ownerB),
        );
        Future<String?> openBefore(LocalDate day) async =>
            (await workouts.watchOpenSession(ownerA, before: day).first)?.id;

        // The 13th has its own session open; the one before it is the 11th's.
        expect(await openBefore(nov13), 's11');
        expect(await openBefore(nov11), 's9');
        expect(await openBefore(nov9), isNull);
        // A day with no session of its own, later than all three.
        expect(await openBefore(nov13.addDays(3)), 's13');

        await workouts.finishSession('s11', DateTime(2026, 11, 11, 19));
        expect(await openBefore(nov13), 's9');
      },
    );
  });

  group('last time (review finding U3)', () {
    test('is found by movement id, wherever the exercise stood', () async {
      // Monday: squat first, row second.
      await workouts.startSession(
        newSession(
          'mon',
          DateTime(2026, 11, 9, 18),
          exercises: <SessionExercise>[
            exercise('mon-squat', position: 0, movementId: 'Back Squat'),
            exercise('mon-row', position: 1, movementId: 'Barbell Row'),
          ],
        ),
      );
      await workouts.setReps('mon-squat-s0', 5);
      await workouts.setWeight('mon-squat-s0', 135);
      await workouts.setReps('mon-squat-s1', 4);
      await workouts.setWeight('mon-squat-s1', 140);
      await workouts.setReps('mon-row-s0', 8);
      await workouts.setWeight('mon-row-s0', 95);

      // Friday's plan has the row first and the squat second.
      final last = await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: <String>['Barbell Row', 'Back Squat', 'Deadlift'],
      );

      expect(last.keys.toSet(), <String>{'Barbell Row', 'Back Squat'});
      expect(last['Back Squat']!.day, nov9);
      expect(
        last['Back Squat']!.sets.map((s) => (s.reps, s.weightLb)),
        <(int, double?)>[(5, 135), (4, 140)],
      );
      expect(last['Barbell Row']!.sets.single.reps, 8);
      expect(last['Barbell Row']!.sets.single.weightLb, 95);
    });

    test('is the most recent earlier day, never today or later', () async {
      for (final (id, at, reps) in <(String, DateTime, int)>[
        ('mon', DateTime(2026, 11, 9, 18), 5),
        ('wed', DateTime(2026, 11, 11, 18), 6),
        ('fri', DateTime(2026, 11, 13, 18), 7),
      ]) {
        await workouts.startSession(
          newSession(
            id,
            at,
            exercises: <SessionExercise>[
              exercise('$id-squat', position: 0, movementId: 'Back Squat'),
            ],
          ),
        );
        await workouts.setReps('$id-squat-s0', reps);
        await workouts.setWeight('$id-squat-s0', 135);
      }

      final forFriday = await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: <String>['Back Squat'],
      );
      final forWednesday = await workouts.lastTimes(
        ownerA,
        before: nov11,
        movementIds: <String>['Back Squat'],
      );
      final forMonday = await workouts.lastTimes(
        ownerA,
        before: nov9,
        movementIds: <String>['Back Squat'],
      );

      expect(forFriday['Back Squat']!.day, nov11);
      expect(forFriday['Back Squat']!.sets.single.reps, 6);
      expect(forWednesday['Back Squat']!.day, nov9);
      expect(forMonday, isEmpty);
    });

    test('keeps each set at the position it was logged in', () async {
      await workouts.startSession(
        newSession(
          'mon',
          DateTime(2026, 11, 9, 18),
          exercises: <SessionExercise>[
            exercise('mon-squat', position: 0, movementId: 'Back Squat'),
            exercise('mon-row', position: 1, movementId: 'Barbell Row'),
          ],
        ),
      );
      // The squat: set 1 left empty, sets 2 and 3 logged.
      await workouts.setReps('mon-squat-s1', 4);
      await workouts.setWeight('mon-squat-s1', 140);
      await workouts.setReps('mon-squat-s2', 3);
      await workouts.setWeight('mon-squat-s2', 145);
      // The row: only set 1 logged.
      await workouts.setReps('mon-row-s0', 8);

      final last = await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: <String>['Back Squat', 'Barbell Row'],
      );

      final squat = last['Back Squat']!;
      expect(
        squat.sets.map((s) => (s.position, s.reps, s.weightLb)),
        <(int, int, double?)>[(1, 4, 140), (2, 3, 145)],
      );
      expect(squat.at(0), isNull);
      expect(squat.at(1)!.reps, 4);
      expect(squat.at(1)!.weightLb, 140);
      expect(squat.at(2)!.reps, 3);
      expect(squat.at(3), isNull);

      final row = last['Barbell Row']!;
      expect(row.at(0)!.reps, 8);
      expect(row.at(1), isNull);
    });

    test('leaves out sets with no reps, timed sets and other owners', () async {
      await workouts.startSession(newSession('mon', DateTime(2026, 11, 9, 18)));
      await workouts.setWeight('mon-squat-s0', 135); // a weight, no reps
      await workouts.setReps('mon-plank-s0', 25); // seconds, not reps
      await workouts.startSession(
        newSession('other', DateTime(2026, 11, 9, 18), owner: ownerB),
      );
      await workouts.setReps('other-squat-s0', 5);

      final last = await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: <String>['Back Squat', 'Plank'],
      );

      expect(last, isEmpty);
    });
  });
  group('a day with more than one workout (S4a slice 4, W1)', () {
    /// A workout of [day] from elsewhere, as adoption or download will hand
    /// it over: started at [start], finished at [finish] if given.
    WorkoutSession other(
      String id,
      DateTime start, {
      DateTime? finish,
      SendState? sendState,
      String? refusalReason,
    }) {
      final made = newSession(id, start);
      return WorkoutSession(
        id: id,
        ownerId: ownerA,
        day: LocalDate.of(start),
        program: made.program,
        planDay: made.planDay,
        planWeek: made.planWeek,
        title: 'Other $id',
        sessionType: made.sessionType,
        minutes: made.minutes,
        startedAtUtc: start.toUtc(),
        startUtcOffset: start.timeZoneOffset,
        finishedAtUtc: finish?.toUtc(),
        finishUtcOffset: finish?.timeZoneOffset,
        finishEventId: eid('$id-finish'),
        exercises: <SessionExercise>[
          for (final e in made.exercises)
            SessionExercise(
              id: e.id,
              position: e.position,
              movementId: e.movementId,
              name: e.name,
              prescription: e.prescription,
              measure: e.measure,
              weightMode: e.weightMode,
              restBaseSeconds: e.restBaseSeconds,
              sets: <SessionSet>[
                for (final s in e.sets)
                  SessionSet(
                    id: s.id,
                    position: s.position,
                    target: s.target,
                    reps: 5,
                    weightLb: 135,
                  ),
              ],
            ),
        ],
        sendState: sendState,
        refusalReason: refusalReason,
      );
    }

    test(
      'every workout before a day, oldest day first and in the order '
      'they were started, his own only and not that day\'s (F39, D12)',
      () async {
        await workouts.storeOtherWorkout(
          other(
            'b2',
            DateTime(2026, 11, 10, 17),
            finish: DateTime(2026, 11, 10, 17, 40),
          ),
        );
        await workouts.storeOtherWorkout(
          other(
            'b1',
            DateTime(2026, 11, 10, 6),
            finish: DateTime(2026, 11, 10, 6, 40),
          ),
        );
        await workouts.storeOtherWorkout(
          other(
            'a1',
            DateTime(2026, 11, 9, 6),
            finish: DateTime(2026, 11, 9, 6, 40),
          ),
        );
        // On the day itself: not before it.
        await workouts.storeOtherWorkout(
          other('c1', DateTime(2026, 11, 12, 6)),
        );
        // Another owner's.
        await workouts.startSession(
          newSession('x1', DateTime(2026, 11, 9, 7), owner: ownerB),
        );
        final before = await workouts.watchSummariesBefore(ownerA, nov12).first;
        expect(before.map((s) => s.id), <String>['a1', 'b1', 'b2']);
        // What Train lists, and nothing of the exercises and sets.
        expect(
          before.map((s) => (s.title, s.day, s.finished)),
          <(String, LocalDate, bool)>[
            ('Other a1', const LocalDate(2026, 11, 9), true),
            ('Other b1', const LocalDate(2026, 11, 10), true),
            ('Other b2', const LocalDate(2026, 11, 10), true),
          ],
        );
        expect(
          (
            before.first.startedAtWallClock.hour,
            before.first.startedAtWallClock.minute,
          ),
          (6, 0),
        );
        expect(
          await workouts
              .watchSummariesBefore(ownerA, const LocalDate(2026, 11, 9))
              .first,
          isEmpty,
        );
      },
    );

    test('every workout after a day, oldest day first and in the order '
        'they were started, his own only and not that day\'s (D12)', () async {
      await workouts.storeOtherWorkout(other('l2', DateTime(2026, 11, 20, 18)));
      await workouts.storeOtherWorkout(
        other(
          'l1',
          DateTime(2026, 11, 20, 6),
          finish: DateTime(2026, 11, 20, 6, 40),
        ),
      );
      await workouts.storeOtherWorkout(other('k1', DateTime(2026, 11, 13, 6)));
      await workouts.storeOtherWorkout(other('c1', DateTime(2026, 11, 12, 6)));
      await workouts.startSession(
        newSession('x1', DateTime(2026, 11, 20, 7), owner: ownerB),
      );
      final after = await workouts.watchSummariesAfter(ownerA, nov12).first;
      expect(after.map((s) => s.id), <String>['k1', 'l1', 'l2']);
      expect(after.map((s) => s.finished), <bool>[false, true, false]);
      expect(
        await workouts
            .watchSummariesAfter(ownerA, const LocalDate(2026, 11, 20))
            .first,
        isEmpty,
      );
    });

    test('"last time" on a date with two workouts of the same movement '
        'takes the sets of the one started last, never a mix', () async {
      // The earlier workout of that day lifted 95 lb, the later one 135.
      final early = other(
        'm1',
        DateTime(2026, 11, 10, 6),
        finish: DateTime(2026, 11, 10, 6, 40),
      );
      await workouts.storeOtherWorkout(
        WorkoutSession(
          id: early.id,
          ownerId: early.ownerId,
          day: early.day,
          program: early.program,
          planDay: early.planDay,
          planWeek: early.planWeek,
          title: early.title,
          sessionType: early.sessionType,
          minutes: early.minutes,
          startedAtUtc: early.startedAtUtc,
          startUtcOffset: early.startUtcOffset,
          finishedAtUtc: early.finishedAtUtc,
          finishUtcOffset: early.finishUtcOffset,
          finishEventId: early.finishEventId,
          exercises: <SessionExercise>[
            for (final e in early.exercises)
              SessionExercise(
                id: e.id,
                position: e.position,
                movementId: e.movementId,
                name: e.name,
                prescription: e.prescription,
                measure: e.measure,
                weightMode: e.weightMode,
                restBaseSeconds: e.restBaseSeconds,
                sets: <SessionSet>[
                  for (final s in e.sets)
                    SessionSet(
                      id: s.id,
                      position: s.position,
                      target: s.target,
                      reps: s.reps,
                      weightLb: 95,
                    ),
                ],
              ),
          ],
        ),
      );
      await workouts.storeOtherWorkout(
        other(
          'm2',
          DateTime(2026, 11, 10, 17),
          finish: DateTime(2026, 11, 10, 17, 40),
        ),
      );
      final m2 = (await workouts.readSessionById('m2'))!;
      final movement = m2.exercises.first.movementId;
      final last = await workouts.lastTimes(
        ownerA,
        before: nov12,
        movementIds: <String>[movement],
      );
      expect(last[movement]!.day, const LocalDate(2026, 11, 10));
      expect(last[movement]!.sets.map((s) => s.weightLb), everyElement(135.0));
      expect(last[movement]!.sets.map((s) => s.position).toList(), <int>[
        for (final s in m2.exercises.first.sets) s.position,
      ]);
    });

    test('a refused workout from elsewhere is kept with its reason', () async {
      await workouts.storeOtherWorkout(
        other(
          'r9',
          DateTime(2026, 11, 10, 6),
          finish: DateTime(2026, 11, 10, 6, 40),
          sendState: SendState.refused,
          refusalReason: 'too-large',
        ),
      );
      final stored = (await workouts.readSessionById('r9'))!;
      expect(
        (stored.sendState, stored.refusalReason),
        (SendState.refused, 'too-large'),
      );
    });

    test('a workout from elsewhere with an exercise id twice, or a set id '
        'twice, is refused whole; an exercise id that a set already has is '
        'not a clash', () async {
      final base = other(
        'd1',
        DateTime(2026, 11, 10, 6),
        finish: DateTime(2026, 11, 10, 6, 40),
      );
      WorkoutSession withExercises(String id, List<SessionExercise> list) =>
          WorkoutSession(
            id: id,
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
            finishedAtUtc: base.finishedAtUtc,
            finishUtcOffset: base.finishUtcOffset,
            finishEventId: eid('$id-finish'),
            exercises: list,
          );
      SessionExercise renamed(
        SessionExercise e,
        String id, {
        int? position,
        String? setPrefix,
      }) => SessionExercise(
        id: id,
        position: position ?? e.position,
        movementId: e.movementId,
        name: e.name,
        prescription: e.prescription,
        measure: e.measure,
        weightMode: e.weightMode,
        restBaseSeconds: e.restBaseSeconds,
        sets: <SessionSet>[
          for (final s in e.sets)
            SessionSet(
              id: '${setPrefix ?? id}-${s.position}',
              position: s.position,
              target: s.target,
              reps: s.reps,
              weightLb: s.weightLb,
            ),
        ],
      );
      final e0 = base.exercises[0];
      // The same exercise id twice in one workout.
      await expectLater(
        workouts.storeOtherWorkout(
          withExercises('dup-e', <SessionExercise>[
            renamed(e0, 'x-a', position: 0, setPrefix: 'x-a0'),
            renamed(e0, 'x-a', position: 1, setPrefix: 'x-a1'),
          ]),
        ),
        throwsA(anything),
      );
      expect(await workouts.readSessionById('dup-e'), isNull);
      // The same set id under two exercises of one workout.
      await expectLater(
        workouts.storeOtherWorkout(
          withExercises('dup-s', <SessionExercise>[
            renamed(e0, 'y-a', position: 0, setPrefix: 'same'),
            renamed(e0, 'y-b', position: 1, setPrefix: 'same'),
          ]),
        ),
        throwsA(anything),
      );
      expect(await workouts.readSessionById('dup-s'), isNull);
      // An exercise whose id is a set id already stored: two tables, no
      // clash, as SQLite's keys have it.
      await workouts.storeOtherWorkout(
        withExercises('ok-1', <SessionExercise>[renamed(e0, 'z-a')]),
      );
      await workouts.storeOtherWorkout(
        withExercises('ok-2', <SessionExercise>[
          renamed(e0, 'z-a-0', setPrefix: 'w'),
        ]),
      );
      expect(await workouts.readSessionById('ok-2'), isNotNull);
    });

    test('two workouts of one day are both kept, each opens by its id, in '
        'the order they were started', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 12, 6)));
      await workouts.storeOtherWorkout(
        other(
          'o1',
          DateTime(2026, 11, 12, 5),
          finish: DateTime(2026, 11, 12, 5, 50),
        ),
      );
      final all = await workouts.watchSessionsOn(ownerA, nov12).first;
      expect(all.map((s) => s.id), <String>['o1', 's1']);
      expect((await workouts.readSessionById('o1'))!.title, 'Other o1');
      expect(
        (await workouts.watchSessionById('o1').first)!
            .exercises
            .first
            .sets
            .first
            .reps,
        5,
      );
      expect(await workouts.readSessionById('nope'), isNull);
    });

    test('the day shows the one in progress, the one started last if more '
        'than one is; or else the one finished last', () async {
      // The one finished last, whichever was stored first.
      await workouts.storeOtherWorkout(
        other(
          'b',
          DateTime(2026, 11, 12, 7),
          finish: DateTime(2026, 11, 12, 8),
        ),
      );
      await workouts.storeOtherWorkout(
        other(
          'a',
          DateTime(2026, 11, 12, 6),
          finish: DateTime(2026, 11, 12, 9),
        ),
      );
      await workouts.storeOtherWorkout(
        other(
          'z',
          DateTime(2026, 11, 12, 3),
          finish: DateTime(2026, 11, 12, 4),
        ),
      );
      expect((await session(nov12))!.id, 'a');

      // The one in progress started last, whichever was stored first.
      await workouts.storeOtherWorkout(other('d', DateTime(2026, 11, 12, 4)));
      expect((await session(nov12))!.id, 'd');
      await workouts.storeOtherWorkout(other('c', DateTime(2026, 11, 12, 5)));
      expect((await session(nov12))!.id, 'c');
      await workouts.storeOtherWorkout(other('y', DateTime(2026, 11, 12, 2)));
      expect((await session(nov12))!.id, 'c');
      expect((await workouts.readSession(ownerA, nov12))!.id, 'c');
    });

    test('a finish whose event cannot be stored, its id being in use already, '
        'fails and leaves the workout in progress: none is locked without its '
        'own event', () async {
      await workouts.storeOtherWorkout(other('o1', DateTime(2026, 11, 12, 6)));
      final id = (await workouts.readSessionById('o1'))!.finishEventId;
      await days.record(
        CompletionEvent.complete(
          id: id,
          ownerId: ownerA,
          item: DayItems.devotional,
          tappedAt: DateTime(2026, 11, 12, 5),
        ),
      );
      await expectLater(
        workouts.finishSession('o1', DateTime(2026, 11, 12, 8)),
        throwsStateError,
      );
      expect((await workouts.readSessionById('o1'))!.finished, isFalse);
      expect(await workoutBox(nov12), isFalse);
    });

    test('finishing both workouts of one day stores the finish event of each, '
        'so each can be sent; the box stays checked', () async {
      await workouts.storeOtherWorkout(other('o1', DateTime(2026, 11, 12, 6)));
      await workouts.storeOtherWorkout(other('o2', DateTime(2026, 11, 12, 7)));
      final ids = <String>[
        for (final id in <String>['o1', 'o2'])
          (await workouts.readSessionById(id))!.finishEventId,
      ];
      expect(
        await workouts.finishSession('o1', DateTime(2026, 11, 12, 8)),
        FinishOutcome.finished,
      );
      expect(
        await workouts.finishSession('o2', DateTime(2026, 11, 12, 9)),
        FinishOutcome.finished,
      );
      final events = await days.eventsFor(ownerA, nov12, DayItems.workout);
      expect(events.map((e) => e.id), unorderedEquals(ids));
      expect(events.every((e) => e.done), isTrue);
      expect(await workoutBox(nov12), isTrue);
      // Rule R2 confirms both, whichever of them another phone gets first.
      final byId = <String, CompletionEvent>{for (final e in events) e.id: e};
      expect(
        standingsOf(events, (String id) => byId[id]).values,
        everyElement(EventStanding.confirmed),
      );
      for (final event in events) {
        expect(standingsOf(<CompletionEvent>[event], (_) => null).values, [
          EventStanding.confirmed,
        ]);
      }

      // Finishing either again stores nothing more.
      expect(
        await workouts.finishSession('o1', DateTime(2026, 11, 12, 10)),
        FinishOutcome.alreadyFinished,
      );
      expect(
        await days.eventsFor(ownerA, nov12, DayItems.workout),
        hasLength(2),
      );
    });

    test('a second start that day is still refused: the one the day shows is '
        'returned and nothing is stored', () async {
      await workouts.storeOtherWorkout(
        other(
          'o1',
          DateTime(2026, 11, 12, 5),
          finish: DateTime(2026, 11, 12, 6),
        ),
      );
      final started = await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 7)),
      );
      expect(started.id, 'o1');
      expect(await workouts.watchSessionsOn(ownerA, nov12).first, hasLength(1));
    });

    test('a workout in progress from elsewhere keeps its rest timers as '
        'they stand', () async {
      final o = other('r1', DateTime(2026, 11, 12, 5));
      final ends = DateTime.utc(2026, 11, 12, 12, 30);
      final withRests = WorkoutSession(
        id: o.id,
        ownerId: o.ownerId,
        day: o.day,
        program: o.program,
        planDay: o.planDay,
        planWeek: o.planWeek,
        title: o.title,
        sessionType: o.sessionType,
        minutes: o.minutes,
        startedAtUtc: o.startedAtUtc,
        startUtcOffset: o.startUtcOffset,
        finishEventId: o.finishEventId,
        exercises: <SessionExercise>[
          for (final (i, e) in o.exercises.indexed)
            SessionExercise(
              id: e.id,
              position: e.position,
              movementId: e.movementId,
              name: e.name,
              prescription: e.prescription,
              measure: e.measure,
              weightMode: e.weightMode,
              restBaseSeconds: e.restBaseSeconds,
              restEndsAtUtc: i == 0 ? ends : null,
              restPausedSeconds: i == 1 ? 17 : null,
              sets: e.sets,
            ),
        ],
      );
      await workouts.storeOtherWorkout(withRests);
      final stored = (await workouts.readSessionById('r1'))!;
      expect(stored.exercises[0].restEndsAtUtc, ends);
      expect(stored.exercises[1].restPausedSeconds, 17);
      expect(
        stored.exercises.first.sets.map((s) => (s.reps, s.weightLb)),
        everyElement((5, 135.0)),
      );
    });

    test('a workout from elsewhere whose exercise ids are already held is '
        'refused, and nothing of it is stored', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 12, 6)));
      // The same exercise and set ids as s1's.
      final clash = other('s1x', DateTime(2026, 11, 12, 5));
      final reused = WorkoutSession(
        id: 'o9',
        ownerId: clash.ownerId,
        day: clash.day,
        program: clash.program,
        planDay: clash.planDay,
        planWeek: clash.planWeek,
        title: clash.title,
        sessionType: clash.sessionType,
        minutes: clash.minutes,
        startedAtUtc: clash.startedAtUtc,
        startUtcOffset: clash.startUtcOffset,
        finishEventId: clash.finishEventId,
        // A fresh first exercise, then s1's own exercises: the clash comes
        // after something new, which must not be left behind.
        exercises: <SessionExercise>[
          clash.exercises.first,
          ...newSession('s1', DateTime(2026, 11, 12, 6)).exercises.skip(1),
        ],
      );
      final before = (await workouts.readSessionById('s1'))!;
      await expectLater(workouts.storeOtherWorkout(reused), throwsA(anything));
      expect(await workouts.readSessionById('o9'), isNull);
      final after = (await workouts.readSessionById('s1'))!;
      expect(
        after.exercises.map((e) => (e.id, e.sets.length)),
        before.exercises.map((e) => (e.id, e.sets.length)),
      );
      // The fresh exercise of the refused workout was not kept either:
      // another workout may use its id.
      await workouts.storeOtherWorkout(other('s1x', DateTime(2026, 11, 11, 6)));
      expect(await workouts.readSessionById('s1x'), isNotNull);
    });

    test('storing the same workout again stores nothing', () async {
      final o = other('o1', DateTime(2026, 11, 12, 5));
      await workouts.storeOtherWorkout(o);
      await workouts.storeOtherWorkout(o);
      expect(await workouts.watchSessionsOn(ownerA, nov12).first, hasLength(1));
    });

    test('a workout stored again under its id with other contents changes '
        'nothing: the first one stands as it was', () async {
      final start = DateTime(2026, 11, 12, 5);
      await workouts.storeOtherWorkout(other('o2', start));
      await workouts.storeOtherWorkout(
        other(
          'o2',
          start,
          finish: DateTime(2026, 11, 12, 6),
          sendState: SendState.refused,
          refusalReason: 'replayed',
        ),
      );
      final stored = (await workouts.readSessionById('o2'))!;
      expect(stored.finished, isFalse);
      expect(stored.sendState, isNull);
      expect(stored.refusalReason, isNull);
      expect(await workouts.watchSessionsOn(ownerA, nov12).first, hasLength(1));
    });

    test('a workout in progress has no send state; its finish puts it in '
        'the outbox, pending, with the finish', () async {
      final s = await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 6)),
      );
      expect(s.sendState, isNull);
      await workouts.finishSession('s1', DateTime(2026, 11, 12, 7));
      expect(
        (await workouts.readSessionById('s1'))!.sendState,
        SendState.pending,
      );
    });

    test('a finished workout from elsewhere keeps the send state it carries, '
        'or is pending; one in progress has none', () async {
      await workouts.storeOtherWorkout(
        other(
          'u1',
          DateTime(2026, 11, 12, 5),
          finish: DateTime(2026, 11, 12, 6),
          sendState: SendState.uploaded,
        ),
      );
      await workouts.storeOtherWorkout(
        other(
          'p1',
          DateTime(2026, 11, 13, 5),
          finish: DateTime(2026, 11, 13, 6),
        ),
      );
      await workouts.storeOtherWorkout(other('i1', DateTime(2026, 11, 11, 5)));
      expect(
        (await workouts.readSessionById('u1'))!.sendState,
        SendState.uploaded,
      );
      expect(
        (await workouts.readSessionById('p1'))!.sendState,
        SendState.pending,
      );
      expect((await workouts.readSessionById('i1'))!.sendState, isNull);
    });
  });
}
