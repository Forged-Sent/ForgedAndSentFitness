import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/core/send_state.dart';
import 'package:forged_and_sent/src/features/today/data/day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/rule_r2.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_swap.dart';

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
  bool added = false,
}) => SessionExercise(
  id: tag,
  added: added,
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

/// What a store with no plan and no order of the week holds.
const WeekSeen nothingSeen = WeekSeen(null, null);

/// The first day of [newSession]'s plan.
final DateTime _planStart = DateTime.utc(2026, 11, 2);

/// A session about to be started at [at]. Its id is [id] and its finish
/// event is [eid] of `<id>-finish`. It is its day's own session of a plan that began
/// on 2026-11-02, so no two days hold the same one.
NewSession newSession(
  String id,
  DateTime at, {
  String owner = ownerA,
  List<SessionExercise>? exercises,
  List<int> superset = const <int>[],
  WeekSeen seen = nothingSeen,
  int? planDay,
}) => NewSession(
  id: id,
  ownerId: owner,
  program: 'Forged',
  planDay: planDay ?? _planDayOf(at),
  planWeek: ((planDay ?? _planDayOf(at)) - 1) ~/ 7 + 1,
  seen: seen,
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

int _planDayOf(DateTime at) =>
    DateTime.utc(at.year, at.month, at.day).difference(_planStart).inDays + 1;

/// What the tests ask a store for as the pages do: they read what it holds
/// and name it with the change.
extension AskedOfAWeek on WorkoutRepository {
  Future<WeekSeen> seen(String owner, LocalDate day) async => WeekSeen(
    await watchPlan(owner).first,
    await watchWeekOrder(owner, mondayOf(day)).first,
    started: startedDays(<WorkoutSession?>[
      for (var i = 0; i < 7; i++)
        await watchSession(owner, mondayOf(day).addDays(i)).first,
    ]),
  );

  Future<bool> orderWeek(
    String owner,
    LocalDate monday,
    WeekOrder? Function(WeekOrder? stored, Map<LocalDate, String> started)
    change,
  ) async =>
      changeWeekOrder(owner, monday, change, seen: await seen(owner, monday));

  /// Starts [session] as taken from whatever plan and order the store
  /// holds: for a test that only needs it to be there.
  Future<WorkoutSession> seedSession(NewSession session) async => startSession(
    NewSession(
      id: session.id,
      ownerId: session.ownerId,
      program: session.program,
      planDay: session.planDay,
      planWeek: session.planWeek,
      title: session.title,
      sessionType: session.sessionType,
      minutes: session.minutes,
      startedAt: session.startedAt,
      finishEventId: session.finishEventId,
      exercises: session.exercises,
      superset: session.superset,
      seen: await seen(session.ownerId, session.day),
    ),
  );

  Future<DiscardOutcome> discard(
    String sessionId, {
    String owner = ownerA,
    LocalDate day = nov12,
  }) async =>
      discardSession(sessionId, ownerId: owner, seen: await seen(owner, day));
}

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

  group('a private workout beside the plan', () {
    final at = DateTime(2026, 11, 12, 8);
    NewSession own(String id, {DateTime? startedAt, String owner = ownerA}) =>
        NewSession.own(
          id: id,
          ownerId: owner,
          name: '  My   session ',
          startedAt: startedAt ?? at,
          finishEventId: eid('$id-finish'),
        );

    test(
      'Train prefers an earlier open plan and falls back to personal',
      () async {
        await workouts.seedSession(
          newSession('plan', DateTime(2026, 11, 9, 8)),
        );
        await workouts.startSession(own('mine'));
        await workouts.seedSession(newSession('other', at, owner: ownerB));
        await workouts.seedSession(
          newSession('today', DateTime(2026, 11, 13, 7)),
        );

        Future<String?> carried() async =>
            (await workouts
                    .watchOpenSession(
                      ownerA,
                      before: nov13,
                      preferPlanned: true,
                    )
                    .first)
                ?.id;
        expect(await carried(), 'plan');
        expect(
          (await workouts.watchOpenSession(ownerA, before: nov13).first)?.id,
          'mine',
        );
        await workouts.finishSession('plan', DateTime(2026, 11, 13, 8));
        expect(await carried(), 'mine');
      },
    );

    test('adding an exercise requires the owner of the session', () async {
      final mine = await workouts.startSession(own('mine'));
      final lift = exercise('lift', position: 0, movementId: 'Back Squat');
      expect(
        await workouts.addExercise(mine.id, lift, ownerId: ownerB),
        isFalse,
      );
      expect((await workouts.readSessionById(mine.id))!.exercises, isEmpty);
      expect(
        await workouts.addExercise(mine.id, lift, ownerId: ownerA),
        isTrue,
      );
    });

    test(
      'the personal list shows today and unfinished sessions across dates',
      () async {
        final past = at.subtract(const Duration(days: 8));
        await workouts.startSession(own('old-open', startedAt: past));
        await workouts.startSession(own('old-finished', startedAt: past));
        await workouts.finishSession(
          'old-finished',
          past.add(const Duration(minutes: 1)),
        );
        await workouts.startSession(own('today-finished'));
        await workouts.finishSession(
          'today-finished',
          at.add(const Duration(minutes: 1)),
        );
        await workouts.startSession(
          own('today-open', startedAt: at.add(const Duration(hours: 1))),
        );
        await workouts.startSession(
          own('future-open', startedAt: at.add(const Duration(days: 8))),
        );
        await workouts.startSession(own('other-owner', owner: ownerB));
        await workouts.seedSession(newSession('planned', at));

        final personal = workouts.watchPersonalWorkouts(ownerA, nov12);
        expect((await personal.first).map((session) => session.id), [
          'old-open',
          'today-finished',
          'today-open',
          'future-open',
        ]);
        final afterDiscard = personal.firstWhere(
          (sessions) => sessions.every((session) => session.id != 'old-open'),
        );
        expect(
          await workouts.discardSession(
            'old-open',
            ownerId: ownerA,
            seen: null,
          ),
          DiscardOutcome.discarded,
        );
        expect((await afterDiscard).map((session) => session.id), [
          'today-finished',
          'today-open',
          'future-open',
        ]);
      },
    );

    test('a typed exercise name must already be normalized', () async {
      final mine = await workouts.startSession(own('mine'));
      const movementId = 'own:sled pull';
      final unnormalized = exercise(
        'typed',
        position: 0,
        movementId: movementId,
        name: '  Sled   pull ',
      );
      expect(
        await workouts.addExercise(mine.id, unnormalized, ownerId: ownerA),
        isFalse,
      );
      expect((await workouts.readSessionById(mine.id))!.exercises, isEmpty);

      final normalized = exercise(
        'typed',
        position: 0,
        movementId: movementId,
        name: 'Sled pull',
      );
      expect(
        await workouts.addExercise(mine.id, normalized, ownerId: ownerA),
        isTrue,
      );
      final stored = (await workouts.readSessionById(
        mine.id,
      ))!.exercises.single;
      expect(stored.movementId, movementId);
      expect(stored.name, 'Sled pull');
    });

    test(
      'a private workout leaves the plan startable and creates no completion or outbox item',
      () async {
        final mine = await workouts.startSession(own('mine'));
        expect(mine.title, 'My session');
        expect(mine.isOwn, isTrue);
        expect(await session(nov12), isNull);
        expect(await workouts.watchSessionsOn(ownerB, nov12).first, isEmpty);
        final planned = await workouts.startSession(newSession('plan', at));
        final typed = exercise(
          'typed',
          position: 0,
          movementId: privateMovementId('Sled pull'),
          name: 'Sled pull',
        );
        expect(
          await workouts.addExercise(planned.id, typed, ownerId: ownerA),
          isFalse,
        );
        expect(
          await workouts.addExercise(mine.id, typed, ownerId: ownerA),
          isTrue,
        );
        expect(
          await workouts.addSet(typed.id, setId: 'warm', warmUp: true),
          isTrue,
        );
        await workouts.setReps('warm', 5);
        await workouts.setWeight('warm', 20);
        await workouts.setReps('typed-s0', 6);
        await workouts.setWeight('typed-s0', 80);
        await workouts.finishSession(
          mine.id,
          at.add(const Duration(minutes: 15)),
        );
        final done = (await workouts.readSessionById(mine.id))!;
        expect(done.totals.volumeLb, 580);
        expect(done.exercises.single.added, isTrue);
        expect(done.exercises.single.warmUpSets.single.weightLb, 20);
        expect(done.sendState, isNull);
        expect(await workoutBox(nov12), isFalse);
        expect(
          await workouts.discardSession(mine.id, ownerId: ownerA, seen: null),
          DiscardOutcome.finished,
        );
        expect((await session(nov12))!.id, planned.id);
        expect(
          (await workouts.watchSessionsOn(ownerA, nov12).first),
          hasLength(2),
        );
        await workouts.finishSession(
          planned.id,
          at.add(const Duration(minutes: 30)),
        );
        expect(await workoutBox(nov12), isTrue);
        expect(
          (await workouts.readSessionById(planned.id))!.sendState,
          SendState.pending,
        );
      },
    );

    test(
      'Finish already in flight wins over a later discard, even across midnight',
      () async {
        final start = DateTime(2026, 11, 12, 23, 55);
        final end = start.add(const Duration(minutes: 10));
        final mine = await workouts.startSession(
          NewSession.own(
            id: 'overnight',
            ownerId: ownerA,
            name: 'Night workout',
            startedAt: start,
            finishEventId: eid('overnight-finish'),
          ),
        );
        await workouts.addExercise(
          mine.id,
          exercise('leg', position: 0, movementId: 'Back Squat'),
          ownerId: ownerA,
        );
        await workouts.setReps('leg-s0', 3);
        await workouts.setWeight('leg-s0', 100);
        final finish = workouts.finishSession(mine.id, end);
        final discard = workouts.discardSession(
          mine.id,
          ownerId: ownerA,
          seen: null,
        );
        expect(await finish, FinishOutcome.finished);
        expect(await discard, DiscardOutcome.finished);
        final locked = (await workouts.readSessionById(mine.id))!;
        expect(locked.elapsedAt(end), const Duration(minutes: 10));
        expect(locked.day, nov12);
        expect(locked.sendState, isNull);
        expect(locked.totals.volumeLb, 300);
        expect(await workouts.watchSessionsOn(ownerA, nov13).first, isEmpty);
        expect(await workoutBox(nov12), isFalse);
        expect(await workoutBox(nov13), isFalse);
      },
    );

    test('discard removes only the named unfinished session', () async {
      final planned = await workouts.startSession(newSession('plan', at));
      await workouts.startSession(own('mine'));
      await workouts.startSession(own('second'));
      expect(
        await workouts.discardSession('mine', ownerId: ownerA, seen: null),
        DiscardOutcome.discarded,
      );
      expect(await workouts.readSessionById('mine'), isNull);
      expect((await session(nov12))!.id, planned.id);
      expect((await workouts.readSessionById('second'))!.isOwn, isTrue);
      expect(await workoutBox(nov12), isFalse);
    });

    test('discarding requires the owner of the unfinished session', () async {
      final mine = await workouts.startSession(own('mine'));
      await workouts.addExercise(
        mine.id,
        exercise('lift', position: 0, movementId: 'Back Squat'),
        ownerId: ownerA,
      );
      await workouts.setReps('lift-s0', 3);
      await workouts.setWeight('lift-s0', 100);

      expect(
        await workouts.discardSession(mine.id, ownerId: ownerB, seen: null),
        DiscardOutcome.gone,
      );
      final kept = (await workouts.readSessionById(mine.id))!;
      expect(kept.ownerId, ownerA);
      expect(kept.finished, isFalse);
      final lift = kept.exercises.single;
      expect(lift.id, 'lift');
      expect(lift.sets.first.reps, 3);
      expect(lift.sets.first.weightLb, 100);

      expect(
        await workouts.discardSession(mine.id, ownerId: ownerA, seen: null),
        DiscardOutcome.discarded,
      );
      expect(await workouts.readSessionById(mine.id), isNull);
    });
  });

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

    test('one read gives the plan as it is stored, per owner, and makes '
        'none', () async {
      expect(await workouts.readPlan(ownerA), isNull);
      // Reading made no plan.
      expect(await workouts.watchPlan(ownerA).first, isNull);

      final made = await workouts.ensurePlan(
        ownerA,
        () => WorkoutPlan.startingFor(nov12),
      );
      expect(await workouts.readPlan(ownerA), made);
      expect(await workouts.readPlan(ownerB), isNull);

      final changed = made.copyWith(fourthDay: true);
      await workouts.savePlan(ownerA, changed);
      expect(await workouts.readPlan(ownerA), changed);
    });
  });

  group('starting a session', () {
    test('a day with no session has none', () async {
      expect(await session(nov12), isNull);
      expect(await workouts.watchOpenSession(ownerA).first, isNull);
    });

    test('stores every exercise with its movement id and prescription '
        '(review finding U3)', () async {
      await workouts.seedSession(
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
      await workouts.seedSession(
        newSession(
          'marked',
          DateTime(2026, 11, 12, 18, 10),
          superset: <int>[0, 1],
        ),
      );
      await workouts.seedSession(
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
      await workouts.seedSession(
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
      final first = await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      final second = await workouts.seedSession(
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
      await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );

      expect(await session(nov12, owner: ownerB), isNull);
      expect(await workouts.watchOpenSession(ownerB).first, isNull);
    });
  });

  group('logging', () {
    setUp(
      () => workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(
        newSession('s3', DateTime(2026, 11, 13, 18, 10)),
      );

      expect(await workouts.restEnds(ownerA), <String, DateTime>{
        's1-squat': endsAt,
      });
    });
  });

  test(
    'warm-ups have separate positions, limits and last-time history',
    () async {
      final started = DateTime(2026, 11, 12, 18, 10);
      await workouts.startSession(newSession('s1', started));
      Future<bool> add(String id) =>
          workouts.addSet('s1-squat', setId: id, warmUp: true);
      for (var i = 0; i < 4; i++) {
        expect(await add('warm-$i'), isTrue);
      }
      expect(await add('too-many'), isFalse);
      expect(await workouts.addSet('s1-squat', setId: 'extra'), isTrue);
      await workouts.setReps('warm-1', 8);
      await workouts.setWeight('warm-1', 45);
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 135);
      expect(await workouts.removeSet('warm-1'), isFalse);
      expect(await workouts.removeSet('warm-0'), isTrue);
      expect(await add('warm-1'), isFalse);
      final stored = (await session(nov12))!;
      final squat = stored.exercises.first;
      expect(squat.sets.first.id, 'warm-1');
      expect(squat.warmUpSets.map((s) => s.position), [0, 1, 2]);
      expect(squat.workingSets.first.position, 0);
      expect(squat.workingSets.last.id, 'extra');
      expect(stored.totals.volumeLb, 1035);
      expect(stored.totals.loggedSets, 2);
      await workouts.finishSession(
        's1',
        started.add(const Duration(minutes: 30)),
      );
      expect(await add('late'), isFalse);
      final last = (await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: ['Back Squat'],
      ))['Back Squat']!;
      expect(last.sets.single.weightLb, 135);
    },
  );

  test('what is stored is a copy: a row put in the list it was started with '
      'does not reach the store', () async {
    final squat = exercise('squat', position: 0, movementId: 'Back Squat');
    final sets = squat.sets.toList();
    final starting = workouts.startSession(
      newSession(
        's1',
        DateTime(2026, 11, 12, 18, 10),
        exercises: <SessionExercise>[squat.withSets(sets)],
      ),
    );
    const warmUp = SessionSet(
      id: 'w1',
      position: 0,
      target: '5',
      kind: SetKind.warmUp,
    );
    sets.insert(0, warmUp);
    await starting;
    sets.insert(0, warmUp);

    final stored = (await session(nov12))!;
    expect(
      stored.exercises.single.sets.map((set) => set.id),
      squat.sets.map((set) => set.id),
    );
  });

  group('the order of a week\'s days', () {
    final plan = WorkoutPlan.startingFor(nov12);
    final traded = WeekOrder.planned(
      nov12,
      plan,
    ).trade(nov12, nov12.addDays(2));

    Future<WeekOrder?> order(LocalDate monday, {String owner = ownerA}) =>
        workouts.watchWeekOrder(owner, monday).first;

    test('is none until he trades, and comes back as it was stored', () async {
      expect(await order(nov9), isNull);
      expect(
        await workouts.orderWeek(ownerA, nov9, (stored, started) {
          expect(stored, isNull);
          expect(started, isEmpty);
          return traded;
        }),
        isTrue,
      );
      expect(await order(nov9), traded);
      await workouts.orderWeek(ownerA, nov9, (stored, _) {
        expect(stored, traded);
        return stored;
      });
    });

    test('belongs to one week and one owner', () async {
      await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
      expect(await order(nov9.addDays(7)), isNull);
      expect(await order(nov9, owner: ownerB), isNull);
    });

    test('a change answered with null stores nothing and says so', () async {
      await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
      expect(await workouts.orderWeek(ownerA, nov9, (_, _) => null), isFalse);
      expect(await order(nov9), traded);
    });

    group('when his plan is replaced', () {
      final other = plan.copyWith(restWeekday: DateTime.tuesday);

      test('a trade with no workout on either day is gone for good: the '
          'old plan put back does not bring it back', () async {
        await workouts.savePlan(ownerA, plan);
        await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
        await workouts.savePlan(ownerA, other);
        expect(await order(nov9), isNull);
        await workouts.savePlan(ownerA, plan);
        expect(await order(nov9), isNull);
      });

      test(
        'other equipment alone clears a trade even with a personal workout',
        () async {
          await workouts.savePlan(ownerA, plan);
          await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
          await workouts.startSession(
            NewSession.own(
              id: 'personal',
              ownerId: ownerA,
              name: 'Garage',
              startedAt: DateTime(2026, 11, 12, 8),
              finishEventId: eid('own-finish'),
            ),
          );
          expect(await order(nov9), traded);
          await workouts.savePlan(
            ownerA,
            plan.copyWith(equipment: 'Bodyweight Only'),
          );
          expect(await order(nov9), isNull);
          expect((await workouts.readSessionById('personal'))!.isOwn, isTrue);
        },
      );

      test('in every week of his, and in no other man\'s', () async {
        final later = WeekOrder.planned(
          nov9.addDays(7),
          plan,
        ).trade(nov9.addDays(7), nov9.addDays(9));
        await workouts.savePlan(ownerA, plan);
        await workouts.savePlan(ownerB, plan);
        await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
        await workouts.orderWeek(ownerA, nov9.addDays(7), (_, _) => later);
        await workouts.orderWeek(ownerB, nov9, (_, _) => traded);
        await workouts.savePlan(ownerA, other);
        expect(await order(nov9), isNull);
        expect(await order(nov9.addDays(7)), isNull);
        expect(await order(nov9, owner: ownerB), traded);
      });

      test('a day with a workout on it, started or finished, keeps the '
          'session it shows; a trade of two other days goes', () async {
        await workouts.savePlan(ownerA, plan);
        await workouts.startSession(
          newSession(
            's1',
            DateTime(2026, 11, 12, 18),
            seen: WeekSeen(plan, null),
          ),
        );
        final both = traded.trade(nov9.addDays(1), nov9.addDays(2));
        await workouts.orderWeek(ownerA, nov9, (_, _) => both);
        await workouts.savePlan(ownerA, other);
        final kept = (await order(nov9))!;
        expect(kept.trades, <(LocalDate, LocalDate)>[
          (nov12, nov12.addDays(2)),
        ]);
        expect(kept.sourceOf(nov12), nov12.addDays(2));
        expect(kept.sourceOf(nov9.addDays(1)), nov9.addDays(1));
      });

      test('a workout started under a trade, finished or not, is the '
          'same workout after the plan is replaced and put back, and its '
          'day still shows the session it holds', () async {
        await workouts.savePlan(ownerA, plan);
        // Thursday, the week's fourth session, and Friday, its fifth.
        final friday = nov12.addDays(1);
        final traded = WeekOrder.planned(nov12, plan).trade(nov12, friday);
        await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
        // Thursday holds Friday's session, and is finished.
        await workouts.startSession(
          newSession(
            's1',
            DateTime(2026, 11, 12, 18),
            planDay: 5,
            seen: WeekSeen(plan, traded),
          ),
        );
        await workouts.setReps('s1-squat-s0', 5);
        await workouts.finishSession('s1', DateTime(2026, 11, 12, 19));
        // Next week: Monday and Wednesday traded, Monday started only, with
        // Wednesday's session, the plan's tenth.
        final next = nov9.addDays(7);
        final nextTraded = WeekOrder.planned(
          next,
          plan,
        ).trade(next, next.addDays(2));
        await workouts.orderWeek(ownerA, next, (_, _) => nextTraded);
        await workouts.startSession(
          newSession(
            's2',
            DateTime(2026, 11, 16, 18),
            planDay: 10,
            seen: WeekSeen(plan, nextTraded),
          ),
        );

        await workouts.savePlan(ownerA, other);
        await workouts.savePlan(ownerA, plan);

        final finished = (await session(nov12))!;
        expect(finished.planDay, 5);
        expect(finished.finished, isTrue);
        final open = (await session(next))!;
        expect(open.planDay, 10);
        expect(open.finished, isFalse);
        expect((await order(nov9))!.sourceOf(nov12), friday);
        expect((await order(nov9))!.sourceOf(friday), nov12);
        expect((await order(next))!.sourceOf(next), next.addDays(2));
        expect((await order(next))!.sourceOf(next.addDays(2)), next);
      });

      test('a day with a workout keeps no trade of two other days, though '
          'each trade he made passed through it', () async {
        await workouts.savePlan(ownerA, plan);
        final wednesday = nov9.addDays(2);
        final friday = nov9.addDays(4);
        // Monday shows its own session again, and the other two are
        // changed over.
        final round = WeekOrder.planned(
          nov9,
          plan,
        ).trade(nov9, wednesday).trade(nov9, friday).trade(nov9, wednesday);
        expect(round.sourceOf(nov9), nov9);
        expect(round.sourceOf(wednesday), friday);
        await workouts.orderWeek(ownerA, nov9, (_, _) => round);
        await workouts.startSession(
          newSession(
            's1',
            DateTime(2026, 11, 9, 18),
            seen: WeekSeen(plan, round),
          ),
        );
        await workouts.savePlan(
          ownerA,
          plan.copyWith(equipment: 'Bodyweight Only'),
        );
        expect(await order(nov9), isNull);
        expect((await session(nov9))?.id, 's1');
      });

      test('the same plan saved again clears nothing', () async {
        await workouts.savePlan(ownerA, plan);
        await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
        await workouts.savePlan(ownerA, plan);
        expect(await order(nov9), traded);
      });

      test('a first plan, where none was stored, clears nothing', () async {
        await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
        await workouts.savePlan(ownerA, plan);
        expect(await order(nov9), traded);
      });

      test('the week\'s order is told to those watching it', () async {
        await workouts.savePlan(ownerA, plan);
        await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
        final seen = <WeekOrder?>[];
        final watching = workouts.watchWeekOrder(ownerA, nov9).listen(seen.add);
        await pumpEventQueue();
        await workouts.savePlan(ownerA, other);
        await pumpEventQueue();
        await watching.cancel();
        expect(seen.first, traded);
        expect(seen.last, isNull);
      });
    });

    test('back in the plan\'s order, nothing is kept', () async {
      await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
      await workouts.orderWeek(
        ownerA,
        nov9,
        (_, _) => WeekOrder.planned(nov9, plan),
      );
      expect(await order(nov9), isNull);
    });

    test('the change is told each day of that week with a workout on it, '
        'started or finished, and no other', () async {
      await workouts.seedSession(newSession('s0', DateTime(2026, 11, 8, 18)));
      await workouts.seedSession(newSession('s1', DateTime(2026, 11, 9, 18)));
      await workouts.finishSession('s1', DateTime(2026, 11, 9, 19));
      await workouts.seedSession(newSession('s2', DateTime(2026, 11, 12, 18)));
      await workouts.seedSession(
        newSession('s3', DateTime(2026, 11, 11, 18), owner: ownerB),
      );
      late Map<LocalDate, String> told;
      await workouts.orderWeek(ownerA, nov9, (_, started) {
        told = started;
        return null;
      });
      expect(told, <LocalDate, String>{nov9: 's1', nov12: 's2'});
    });

    test('a start, a trade and a discard are each refused, and change '
        'nothing, where the store holds another order than the one they were '
        'made from: a trade made since, one put back since, and one that '
        'names the same day for it', () async {
      final wednesday = nov12.addDays(-1);
      final friday = nov12.addDays(1);
      final one = WeekOrder.planned(nov9, plan).trade(wednesday, friday);
      // Wednesday and Friday changed over as in [one], and two more days.
      final two = one.trade(nov9.addDays(1), nov9.addDays(5));
      expect(two.sourceOf(wednesday), one.sourceOf(wednesday));
      await workouts.startSession(newSession('mon', DateTime(2026, 11, 9, 18)));

      for (final (made, held) in <(WeekOrder?, WeekOrder?)>[
        (null, one),
        (one, null),
        (one, two),
        (two, one),
      ]) {
        await workouts.orderWeek(
          ownerA,
          nov9,
          (_, _) => held ?? WeekOrder.planned(nov9, plan),
        );
        final seen = WeekSeen(
          null,
          made,
          started: <LocalDate, String>{nov9: 'mon'},
        );
        final reason = '${made?.encode()} then ${held?.encode()}';
        await expectLater(
          workouts.startSession(
            newSession('wed', DateTime(2026, 11, 11, 18), seen: seen),
          ),
          throwsA(isA<WeekChanged>()),
          reason: reason,
        );
        expect(await session(wednesday), isNull, reason: reason);
        var asked = false;
        expect(
          await workouts.changeWeekOrder(ownerA, nov9, (_, _) {
            asked = true;
            return traded;
          }, seen: seen),
          isFalse,
          reason: reason,
        );
        expect(asked, isFalse, reason: reason);
        expect(
          await workouts.discardSession('mon', ownerId: ownerA, seen: seen),
          DiscardOutcome.weekChanged,
          reason: reason,
        );
        expect((await session(nov9))?.id, 'mon', reason: reason);
        expect(await order(nov9), held, reason: reason);
      }

      // From what the store holds, each goes through.
      WeekSeen now(Map<LocalDate, String> started) =>
          WeekSeen(null, one, started: started);
      expect(
        (await workouts.startSession(
          newSession(
            'wed',
            DateTime(2026, 11, 11, 18),
            seen: now(<LocalDate, String>{nov9: 'mon'}),
          ),
        )).id,
        'wed',
      );
      expect(
        await workouts.discardSession(
          'mon',
          ownerId: ownerA,
          seen: now(<LocalDate, String>{nov9: 'mon', wednesday: 'wed'}),
        ),
        DiscardOutcome.discarded,
      );
      expect(
        await workouts.changeWeekOrder(
          ownerA,
          nov9,
          (_, _) => two,
          seen: now(<LocalDate, String>{wednesday: 'wed'}),
        ),
        isTrue,
      );
      expect(await order(nov9), two);
    });

    test(
      'a start, a trade and a discard are each refused, and change '
      'nothing, where the week holds other workouts than the ones they '
      'were made from: one more, one fewer, and another on the same day',
      () async {
        final wednesday = nov12.addDays(-1);
        await workouts.seedSession(
          newSession('mon', DateTime(2026, 11, 9, 18)),
        );
        await workouts.seedSession(
          newSession('thu', DateTime(2026, 11, 12, 18)),
        );
        for (final started in <Map<LocalDate, String>>[
          <LocalDate, String>{nov9: 'mon'},
          <LocalDate, String>{
            nov9: 'mon',
            nov12: 'thu',
            nov12.addDays(1): 'fri',
          },
          <LocalDate, String>{nov9: 'mon', nov12: 'another'},
          <LocalDate, String>{nov9: 'mon', nov12.addDays(1): 'thu'},
        ]) {
          final seen = WeekSeen(null, null, started: started);
          await expectLater(
            workouts.startSession(
              newSession('wed', DateTime(2026, 11, 11, 18), seen: seen),
            ),
            throwsA(isA<WeekChanged>()),
            reason: '$started',
          );
          var asked = false;
          expect(
            await workouts.changeWeekOrder(ownerA, nov9, (_, _) {
              asked = true;
              return traded;
            }, seen: seen),
            isFalse,
            reason: '$started',
          );
          expect(asked, isFalse, reason: '$started');
          expect(
            await workouts.discardSession('mon', ownerId: ownerA, seen: seen),
            DiscardOutcome.weekChanged,
            reason: '$started',
          );
        }
        expect(await session(wednesday), isNull);
        expect(await order(nov9), isNull);
        expect((await session(nov9))?.id, 'mon');
        // A workout of the week before, or another man's, is not of this week.
        await workouts.seedSession(
          newSession('sun', DateTime(2026, 11, 8, 18)),
        );
        await workouts.seedSession(
          newSession('his', DateTime(2026, 11, 10, 18), owner: ownerB),
        );
        expect(
          await workouts.discardSession(
            'mon',
            ownerId: ownerA,
            seen: WeekSeen(
              null,
              null,
              started: <LocalDate, String>{nov9: 'mon', nov12: 'thu'},
            ),
          ),
          DiscardOutcome.discarded,
        );
      },
    );

    test('a start asked for in the same moment as a trade, after it, does '
        'not start what the day showed before', () async {
      final trading = workouts.changeWeekOrder(
        ownerA,
        nov9,
        (_, _) => traded,
        seen: nothingSeen,
      );
      await expectLater(
        workouts.startSession(newSession('s1', DateTime(2026, 11, 12, 18))),
        throwsA(isA<WeekChanged>()),
      );
      expect(await trading, isTrue);
      expect(await session(nov12), isNull);
    });

    test(
      'a start, a trade and a discard are each refused, and change '
      'nothing, where the store holds another plan than the one they were '
      'made from, though the order of the week is the same (none stored)',
      () async {
        final replaced = plan.copyWith(
          restWeekday: DateTime.tuesday,
          liftWeekdays: const <int>[3, 5, 7],
        );
        await workouts.savePlan(ownerA, replaced);
        final now = WeekSeen(replaced, null);
        await workouts.startSession(
          newSession('mon', DateTime(2026, 11, 9, 18), seen: now),
        );
        expect(await order(nov9), isNull);
        // The plan before it, and none, as before any was stored.
        final started = <LocalDate, String>{nov9: 'mon'};
        for (final seen in <WeekSeen>[
          WeekSeen(plan, null, started: started),
          WeekSeen(null, null, started: started),
        ]) {
          await expectLater(
            workouts.startSession(
              newSession('thu', DateTime(2026, 11, 12, 18), seen: seen),
            ),
            throwsA(isA<WeekChanged>()),
          );
          expect(
            await workouts.changeWeekOrder(
              ownerA,
              nov9,
              (_, _) => traded,
              seen: seen,
            ),
            isFalse,
          );
          expect(
            await workouts.discardSession('mon', ownerId: ownerA, seen: seen),
            DiscardOutcome.weekChanged,
          );
        }
        expect(await session(nov12), isNull);
        expect(await order(nov9), isNull);
        expect((await session(nov9))?.id, 'mon');
        expect(
          (await workouts.startSession(
            newSession(
              'thu',
              DateTime(2026, 11, 12, 18),
              seen: WeekSeen(replaced, null, started: started),
            ),
          )).id,
          'thu',
        );
      },
    );

    test('a session of the plan that a workout on another day of the week '
        'already holds is not started a second time, also where that day '
        'is one the plan does not let him trade; another session of the '
        'plan, and the same one in another week, are', () async {
      await workouts.savePlan(ownerA, plan);
      // Sunday, his weekly rest day, holds Friday's session, the plan's
      // fifth.
      expect(nov9.addDays(6).weekday, plan.restWeekday);
      await workouts.startSession(
        newSession(
          'sun',
          DateTime(2026, 11, 15, 9),
          planDay: 5,
          seen: WeekSeen(plan, null),
        ),
      );
      await expectLater(
        workouts.startSession(
          newSession(
            'fri',
            DateTime(2026, 11, 13, 18),
            planDay: 5,
            seen: await workouts.seen(ownerA, nov12),
          ),
        ),
        throwsStateError,
      );
      expect(await session(nov9.addDays(4)), isNull);
      for (final (id, at, planDay) in <(String, DateTime, int)>[
        ('fri2', DateTime(2026, 11, 13, 18), 4),
        ('next', DateTime(2026, 11, 20, 18), 5),
      ]) {
        expect(
          (await workouts.seedSession(newSession(id, at, planDay: planDay))).id,
          id,
        );
      }
    });

    test('a trade asked for just after a start is told of it', () async {
      final starting = workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18)),
      );
      final trading = workouts.changeWeekOrder(
        ownerA,
        nov9,
        (_, started) => started.containsKey(nov12) ? null : traded,
        seen: nothingSeen,
      );
      await starting;
      expect(await trading, isFalse);
      expect(await order(nov9), isNull);
    });

    test('whoever listens hears of a change', () async {
      final heard = <WeekOrder?>[];
      final listening = workouts.watchWeekOrder(ownerA, nov9).listen(heard.add);
      addTearDown(listening.cancel);
      await pumpEventQueue();
      await workouts.orderWeek(ownerA, nov9, (_, _) => traded);
      await pumpEventQueue();
      expect(heard, <WeekOrder?>[null, traded]);
    });
  });

  group('adding and removing a set', () {
    setUp(
      () => workouts.seedSession(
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
      await workouts.seedSession(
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

  group('adding and removing an exercise', () {
    setUp(
      () => workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      ),
    );

    SessionExercise curl(String id, {int sets = 3}) => exercise(
      id,
      // Not read: the store gives an added exercise its place.
      position: 0,
      movementId: 'Barbell Curl',
      prescription: addedPrescription(sets: sets, reps: 10, restSeconds: 90),
      sets: sets,
    );

    test(
      'moving an added lift before a superset and removing it keeps the pair together',
      () async {
        await workouts.seedSession(
          newSession(
            'pair',
            DateTime(2026, 11, 13, 18),
            superset: const [0, 1],
          ),
        );
        expect(
          await workouts.addExercise('pair', curl('extra'), ownerId: ownerA),
          isTrue,
        );
        expect(
          await workouts.reorderExercises('pair', [
            'extra',
            'pair-squat',
            'pair-plank',
          ]),
          isTrue,
        );
        final moved = (await session(nov13))!;
        expect(moved.superset, [1, 2]);
        expect(moved.supersetLabels, [null, 'A1', 'A2']);
        expect(moved.exercises.first.added, isTrue);
        expect(await workouts.removeExercise('extra'), isTrue);
        final remaining = (await session(nov13))!;
        expect(remaining.superset, [0, 1]);
        expect(remaining.supersetLabels, ['A1', 'A2']);
        expect(remaining.exercises.map((e) => e.id), [
          'pair-squat',
          'pair-plank',
        ]);
      },
    );

    test('it stands after the last exercise, marked as added, with its own '
        'empty sets; the plan\'s exercises are not marked', () async {
      expect(
        await workouts.addExercise('s1', curl('curl'), ownerId: ownerA),
        isTrue,
      );

      final exercises = (await session(nov12))!.exercises;
      expect(exercises.map((e) => e.id), <String>[
        's1-squat',
        's1-plank',
        'curl',
      ]);
      expect(exercises.map((e) => e.position), <int>[0, 1, 2]);
      expect(exercises.map((e) => e.added), <bool>[false, false, true]);
      final added = exercises.last;
      expect(added.movementId, 'Barbell Curl');
      expect(added.prescription, '3 x 10 (rest 90 sec)');
      expect(added.restBaseSeconds, 90);
      expect(added.plannedSets, 3);
      expect(added.sets.map((s) => (s.id, s.position, s.isBlank)), [
        ('curl-s0', 0, true),
        ('curl-s1', 1, true),
        ('curl-s2', 2, true),
      ]);
      expect(added.canBeRemoved, isTrue);
      expect(exercises.first.canBeRemoved, isFalse);
    });

    test('it is logged, rested, given more sets and finished like any '
        'other, and stays marked', () async {
      await workouts.addExercise('s1', curl('curl'), ownerId: ownerA);
      await workouts.setReps('curl-s0', 10);
      await workouts.setWeight('curl-s0', 60);
      expect(await workouts.addSet('curl', setId: 'extra'), isTrue);
      final ends = DateTime.utc(2026, 11, 13, 1, 30);
      await workouts.setRest('curl', baseSeconds: 90, endsAtUtc: ends);
      expect(await workouts.restEnds(ownerA), <String, DateTime>{'curl': ends});

      await workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 50));

      final done = (await session(nov12))!;
      expect(done.exercises.last.added, isTrue);
      expect(done.exercises.last.sets, hasLength(4));
      expect(done.totals.loggedSets, 1);
      expect(done.totals.volumeLb, 600);
      // And "last time" finds it by its movement.
      final last = await workouts.lastTimes(
        ownerA,
        before: nov13,
        movementIds: <String>['Barbell Curl'],
      );
      expect(last['Barbell Curl']!.sets.single.weightLb, 60);
    });

    test('a movement already in the workout is not added again: a double '
        'tap adds one', () async {
      expect(
        await workouts.addExercise('s1', curl('curl'), ownerId: ownerA),
        isTrue,
      );
      expect(
        await workouts.addExercise('s1', curl('curl-again'), ownerId: ownerA),
        isFalse,
      );
      expect(
        await workouts.addExercise(
          's1',
          exercise('squat-2', position: 0, movementId: 'Back Squat'),
          ownerId: ownerA,
        ),
        isFalse,
      );
      expect((await session(nov12))!.exercises, hasLength(3));
    });

    test('two adds asked for at the same moment give one exercise', () async {
      final answers = await Future.wait(<Future<bool>>[
        workouts.addExercise('s1', curl('curl'), ownerId: ownerA),
        workouts.addExercise('s1', curl('curl-again'), ownerId: ownerA),
      ]);
      expect(answers, <bool>[true, false]);
      expect((await session(nov12))!.exercises, hasLength(3));
    });

    test('nothing is added with an id already in use, with no sets, with '
        'more than twelve, or to a session that is not there', () async {
      Future<bool> add(SessionExercise e, {String to = 's1'}) =>
          workouts.addExercise(to, e, ownerId: ownerA);
      expect(await add(curl('s1-squat')), isFalse);
      final base = curl('curl');
      expect(
        await add(
          SessionExercise(
            id: 'curl',
            position: 0,
            movementId: base.movementId,
            name: base.name,
            prescription: base.prescription,
            measure: base.measure,
            weightMode: base.weightMode,
            restBaseSeconds: base.restBaseSeconds,
            sets: const <SessionSet>[
              SessionSet(id: 's1-squat-s0', position: 0, target: '10'),
            ],
          ),
        ),
        isFalse,
      );
      expect(await add(curl('curl', sets: 0)), isFalse);
      expect(await add(curl('curl', sets: maxSets + 1)), isFalse);
      expect(await add(curl('curl'), to: 'no-such-session'), isFalse);
      final exercises = (await session(nov12))!.exercises;
      expect(exercises, hasLength(2));
      expect(exercises.first.sets, hasLength(3));
    });

    test('one he added is removed while nothing is entered in it, with its '
        'sets and its rest', () async {
      await workouts.addExercise('s1', curl('curl'), ownerId: ownerA);
      await workouts.addSet('curl', setId: 'extra');
      await workouts.setRest(
        'curl',
        baseSeconds: 90,
        endsAtUtc: DateTime.utc(2026, 11, 13, 1, 30),
      );

      expect(await workouts.removeExercise('curl'), isTrue);

      expect((await session(nov12))!.exercises, hasLength(2));
      expect(await workouts.restEnds(ownerA), isEmpty);
      expect(await workouts.removeExercise('curl'), isFalse);
      // Nothing of it is left behind: the same ids can be used again.
      expect(
        await workouts.addExercise('s1', curl('curl'), ownerId: ownerA),
        isTrue,
      );
      expect((await session(nov12))!.exercises.last.sets, hasLength(3));
    });

    test('it stays while anything is entered in it, also in a set he added '
        'to it', () async {
      await workouts.addExercise('s1', curl('curl'), ownerId: ownerA);
      await workouts.setWeight('curl-s1', 60);
      expect(await workouts.removeExercise('curl'), isFalse);
      await workouts.setWeight('curl-s1', null);
      await workouts.addSet('curl', setId: 'extra');
      await workouts.setReps('extra', 8);
      expect(await workouts.removeExercise('curl'), isFalse);
      expect((await session(nov12))!.exercises.last.sets.last.reps, 8);
      await workouts.setReps('extra', null);
      expect(await workouts.removeExercise('curl'), isTrue);
    });

    test('what a session is started with is the plan\'s, also if the caller '
        'says it was added', () async {
      final claimed = exercise(
        'claimed',
        position: 0,
        movementId: 'Barbell Curl',
        added: true,
      );
      expect(claimed.canBeRemoved, isTrue);
      await workouts.seedSession(
        newSession('s2', DateTime(2026, 11, 13, 18), exercises: [claimed]),
      );
      final stored = (await session(nov13))!.exercises.single;
      expect(stored.added, isFalse);
      expect(await workouts.removeExercise('claimed'), isFalse);
    });

    test('an exercise he adds does not make a superset mark fit that did '
        'not', () async {
      await workouts.seedSession(
        newSession(
          's2',
          DateTime(2026, 11, 13, 18),
          exercises: <SessionExercise>[
            exercise('a', position: 0, movementId: 'Back Squat'),
            exercise('b', position: 1, movementId: 'Barbell Row'),
          ],
          superset: const <int>[1, 2],
        ),
      );
      expect(
        await workouts.addExercise('s2', curl('curl'), ownerId: ownerA),
        isTrue,
      );
      expect((await session(nov13))!.supersetLabels, <String?>[
        null,
        null,
        null,
      ]);
      expect(await workouts.reorderExercises('s2', ['b', 'a', 'curl']), isTrue);
      expect((await session(nov13))!.superset, [1, 2]);
      expect(await workouts.reorderExercises('s2', ['curl', 'a', 'b']), isTrue);
      final moved = (await session(nov13))!;
      expect(moved.superset, isEmpty);
      expect(moved.supersetLabels, everyElement(isNull));
    });

    test('an exercise of the plan is never removed, empty or not', () async {
      expect(await workouts.removeExercise('s1-squat'), isFalse);
      expect(await workouts.removeExercise('no-such-exercise'), isFalse);
      await workouts.setReps('s1-squat-s0', 5);
      expect(await workouts.removeExercise('s1-squat'), isFalse);
      final exercises = (await session(nov12))!.exercises;
      expect(exercises, hasLength(2));
      expect(exercises.first.sets.first.reps, 5);
    });

    test('removing the first of two leaves the other in its place, and the '
        'next one added stands last', () async {
      await workouts.addExercise('s1', curl('curl'), ownerId: ownerA);
      await workouts.addExercise(
        's1',
        exercise('dips', position: 0, movementId: 'Dips'),
        ownerId: ownerA,
      );
      await workouts.setReps('dips-s0', 9);
      await workouts.removeExercise('curl');
      await workouts.addExercise('s1', curl('curl-2'), ownerId: ownerA);
      final exercises = (await session(nov12))!.exercises;
      expect(exercises.map((e) => e.id), <String>[
        's1-squat',
        's1-plank',
        'dips',
        'curl-2',
      ]);
      expect(exercises[2].sets.first.reps, 9);
      expect(exercises.map((e) => e.position), <int>[0, 1, 3, 4]);
    });

    test('a finished session takes no exercise and gives none up', () async {
      await workouts.addExercise('s1', curl('curl'), ownerId: ownerA);
      await workouts.finishSession('s1', DateTime(2026, 11, 12, 19));
      expect(await workouts.removeExercise('curl'), isFalse);
      expect(
        await workouts.addExercise(
          's1',
          exercise('dips', position: 0, movementId: 'Dips'),
          ownerId: ownerA,
        ),
        isFalse,
      );
      expect((await session(nov12))!.exercises, hasLength(3));
    });

    test('the superset mark still names the same exercises', () async {
      await workouts.seedSession(
        newSession(
          'ss',
          DateTime(2026, 11, 13, 7),
          superset: const <int>[0, 1],
        ),
      );
      await workouts.addExercise('ss', curl('curl'), ownerId: ownerA);
      expect((await session(nov13))!.supersetLabels, <String?>[
        'A1',
        'A2',
        null,
      ]);
    });

    test('whoever is watching hears of it', () async {
      final counts = <int>[];
      final watching = workouts
          .watchSession(ownerA, nov12)
          .listen((s) => counts.add(s!.exercises.length));
      addTearDown(watching.cancel);
      await pumpEventQueue();
      await workouts.addExercise('s1', curl('curl'), ownerId: ownerA);
      await pumpEventQueue();
      await workouts.removeExercise('curl');
      await pumpEventQueue();
      expect(counts.first, 2);
      expect(counts, contains(3));
      expect(counts.last, 2);
    });
  });

  group('reordering the exercises (decision 2026-12-05-reorder-exercises, '
      'A)', () {
    // Five exercises: the squat, the press, a superset of the curl and the
    // triceps extension, then the face pull, as the program writes them.
    List<SessionExercise> fiveWithASuperset(String id) => <SessionExercise>[
      exercise('$id-squat', position: 0, movementId: 'Back Squat'),
      exercise('$id-press', position: 1, movementId: 'Dumbbell Bench Press'),
      exercise(
        '$id-curl',
        position: 2,
        movementId: 'Cable Curl',
        prescription: 'Superset A1: 3 x 12 (RIR 3). Go straight to A2',
      ),
      exercise(
        '$id-triceps',
        position: 3,
        movementId: 'Overhead Triceps Extension',
        prescription: 'Superset A2: 3 x 12 (RIR 3). Rest 45 to 60 sec',
      ),
      exercise('$id-pull', position: 4, movementId: 'Face Pull'),
    ];

    setUp(
      () => workouts.startSession(
        newSession(
          'mon',
          DateTime(2026, 11, 9, 18),
          exercises: fiveWithASuperset('mon'),
          superset: <int>[2, 3],
        ),
      ),
    );

    List<(String, int)> placed(WorkoutSession session) => <(String, int)>[
      for (final exercise in session.exercises)
        (exercise.id, exercise.position),
    ];

    // The superset moved to the top: an order he can give.
    const supersetFirst = <String>[
      'mon-curl',
      'mon-triceps',
      'mon-squat',
      'mon-press',
      'mon-pull',
    ];
    const supersetFirstPlaced = <(String, int)>[
      ('mon-curl', 0),
      ('mon-triceps', 1),
      ('mon-squat', 2),
      ('mon-press', 3),
      ('mon-pull', 4),
    ];

    const asStarted = <(String, int)>[
      ('mon-squat', 0),
      ('mon-press', 1),
      ('mon-curl', 2),
      ('mon-triceps', 3),
      ('mon-pull', 4),
    ];

    test('a new order is stored, and the superset mark follows its two '
        'lifts', () async {
      expect(placed((await session(nov9))!), asStarted);
      final stored = await workouts.reorderExercises('mon', <String>[
        'mon-curl',
        'mon-triceps',
        'mon-squat',
        'mon-press',
        'mon-pull',
      ]);

      expect(stored, isTrue);
      final moved = (await session(nov9))!;
      expect(placed(moved), <(String, int)>[
        ('mon-curl', 0),
        ('mon-triceps', 1),
        ('mon-squat', 2),
        ('mon-press', 3),
        ('mon-pull', 4),
      ]);
      expect(moved.superset, <int>[0, 1]);
      expect(moved.supersetLabels, <String?>['A1', 'A2', null, null, null]);
      expect(
        placed((await workouts.readSession(ownerA, nov9))!),
        <(String, int)>[
          ('mon-curl', 0),
          ('mon-triceps', 1),
          ('mon-squat', 2),
          ('mon-press', 3),
          ('mon-pull', 4),
        ],
      );
    });

    test('nothing else changes: what is entered, the rest timers and the '
        'rest timer rule', () async {
      final endsAt = DateTime.utc(2026, 11, 10, 1, 12);
      await workouts.setReps('mon-squat-s0', 5);
      await workouts.setWeight('mon-squat-s0', 135);
      await workouts.setRest('mon-squat', baseSeconds: 120, endsAtUtc: endsAt);
      // A tick, and a rest that is paused with 42 seconds left.
      await workouts.setTicked('mon-press-s1', ticked: true);
      await workouts.setRest('mon-pull', baseSeconds: 75, pausedSeconds: 42);

      await workouts.reorderExercises('mon', <String>[
        'mon-press',
        'mon-pull',
        'mon-curl',
        'mon-triceps',
        'mon-squat',
      ]);

      final moved = (await session(nov9))!;
      final squat = moved.exercises.last;
      expect(squat.id, 'mon-squat');
      expect(squat.position, 4);
      expect(squat.movementId, 'Back Squat');
      expect(squat.sets.first.reps, 5);
      expect(squat.sets.first.weightLb, 135);
      expect(<int>[for (final set in squat.sets) set.position], <int>[0, 1, 2]);
      expect(squat.restEndsAtUtc, endsAt);
      expect(await workouts.restEnds(ownerA), <String, DateTime>{
        'mon-squat': endsAt,
      });
      final press = moved.exercises[0];
      expect(press.id, 'mon-press');
      expect(
        <bool>[for (final set in press.sets) set.ticked],
        <bool>[false, true, false],
      );
      final pull = moved.exercises[1];
      expect(pull.id, 'mon-pull');
      expect(pull.restBaseSeconds, 75);
      expect(pull.restPausedSeconds, 42);
      expect(pull.restEndsAtUtc, isNull);
      expect(pull.restAt(DateTime.utc(2026, 11, 10, 2)).paused, isTrue);
      // The first of the superset still has no timer; the second has one.
      expect(moved.exercises[2].id, 'mon-curl');
      expect(moved.exercises[2].hasRestTimer, isFalse);
      expect(moved.exercises[3].id, 'mon-triceps');
      expect(moved.exercises[3].hasRestTimer, isTrue);
      expect(moved.superset, <int>[2, 3]);
    });

    test('an order that splits the superset or turns it around is refused, '
        'and nothing changes', () async {
      expect(await workouts.reorderExercises('mon', supersetFirst), isTrue);
      for (final order in <List<String>>[
        <String>[
          'mon-curl',
          'mon-squat',
          'mon-triceps',
          'mon-press',
          'mon-pull',
        ],
        <String>[
          'mon-squat',
          'mon-press',
          'mon-triceps',
          'mon-curl',
          'mon-pull',
        ],
      ]) {
        expect(await workouts.reorderExercises('mon', order), isFalse);
        final stored = (await session(nov9))!;
        expect(placed(stored), supersetFirstPlaced);
        expect(stored.superset, <int>[0, 1]);
      }
    });

    test('an order that leaves an exercise out, names one twice or names '
        'one the session does not have is refused', () async {
      expect(await workouts.reorderExercises('mon', supersetFirst), isTrue);
      for (final order in <List<String>>[
        <String>['mon-squat', 'mon-press', 'mon-curl', 'mon-triceps'],
        <String>[
          'mon-squat',
          'mon-squat',
          'mon-curl',
          'mon-triceps',
          'mon-pull',
        ],
        <String>['mon-squat', 'mon-press', 'mon-curl', 'mon-triceps', 'x'],
      ]) {
        expect(await workouts.reorderExercises('mon', order), isFalse);
        expect(placed((await session(nov9))!), supersetFirstPlaced);
      }
    });

    test('a finished workout cannot be reordered, and a session that does '
        'not exist cannot either', () async {
      expect(await workouts.reorderExercises('mon', supersetFirst), isTrue);
      await workouts.finishSession('mon', DateTime(2026, 11, 9, 19));
      final order = <String>[
        'mon-pull',
        'mon-squat',
        'mon-press',
        'mon-curl',
        'mon-triceps',
      ];

      expect(await workouts.reorderExercises('mon', order), isFalse);
      expect(placed((await session(nov9))!), supersetFirstPlaced);
      expect((await session(nov9))!.superset, <int>[0, 1]);
      expect(await workouts.reorderExercises('nobody', order), isFalse);
    });

    test('whoever is watching the session hears of the new order', () async {
      final seen = <String?>[];
      final watching = workouts
          .watchSession(ownerA, nov9)
          .listen((s) => seen.add(s?.exercises.first.id));
      addTearDown(watching.cancel);
      await pumpEventQueue();

      await workouts.reorderExercises('mon', <String>[
        'mon-press',
        'mon-squat',
        'mon-curl',
        'mon-triceps',
        'mon-pull',
      ]);
      await pumpEventQueue();

      expect(seen.first, 'mon-squat');
      expect(seen.last, 'mon-press');
    });

    test('"last time" is still found by the movement, with each set at '
        'the place it was logged in', () async {
      final reordered = await workouts.reorderExercises('mon', <String>[
        'mon-pull',
        'mon-curl',
        'mon-triceps',
        'mon-press',
        'mon-squat',
      ]);
      expect(reordered, isTrue);
      await workouts.setReps('mon-squat-s1', 5);
      await workouts.setWeight('mon-squat-s1', 140);
      await workouts.setReps('mon-pull-s0', 12);
      await workouts.setWeight('mon-pull-s0', 40);
      await workouts.finishSession('mon', DateTime(2026, 11, 9, 19));

      final last = await workouts.lastTimes(
        ownerA,
        before: const LocalDate(2026, 11, 16),
        movementIds: <String>['Back Squat', 'Face Pull', 'Cable Curl'],
      );

      expect(last.keys.toSet(), <String>{'Back Squat', 'Face Pull'});
      expect(last['Back Squat']!.day, nov9);
      expect(last['Back Squat']!.at(0), isNull);
      expect(last['Back Squat']!.at(1)!.weightLb, 140);
      expect(last['Face Pull']!.at(0)!.reps, 12);
    });

    test('next week\'s workout is started in the order it is given, the '
        'plan\'s, whatever order the last one was left in', () async {
      final reordered = await workouts.reorderExercises('mon', <String>[
        'mon-pull',
        'mon-curl',
        'mon-triceps',
        'mon-press',
        'mon-squat',
      ]);
      expect(reordered, isTrue);
      await workouts.finishSession('mon', DateTime(2026, 11, 9, 19));

      await workouts.startSession(
        newSession(
          'next',
          DateTime(2026, 11, 16, 18),
          exercises: fiveWithASuperset('next'),
          superset: <int>[2, 3],
        ),
      );

      final next = (await session(const LocalDate(2026, 11, 16)))!;
      expect(placed(next), <(String, int)>[
        ('next-squat', 0),
        ('next-press', 1),
        ('next-curl', 2),
        ('next-triceps', 3),
        ('next-pull', 4),
      ]);
      expect(next.superset, <int>[2, 3]);
      expect((await session(nov9))!.exercises.first.id, 'mon-pull');
    });
  });

  group('finishing', () {
    test('finishes the session and checks the day\'s Workout box', () async {
      await workouts.seedSession(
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

    test('on a rest day it finishes the session and checks no box: the '
        'Workout box stays as it was, and no completion is recorded '
        '(record 2026-12-05-rest-day-activity, A)', () async {
      // Saturday, November 14: the optional fourth day while it is off.
      const nov14 = LocalDate(2026, 11, 14);
      await workouts.startSession(
        newSession('opt', DateTime(2026, 11, 14, 9, 10)),
      );

      final outcome = await workouts.finishSession(
        'opt',
        DateTime(2026, 11, 14, 9, 52),
        restDay: true,
      );

      expect(outcome, FinishOutcome.finished);
      final stored = (await session(nov14))!;
      expect(stored.finished, isTrue);
      expect(stored.finishedAtUtc, DateTime(2026, 11, 14, 9, 52).toUtc());
      expect(await workoutBox(nov14), isFalse);
      expect(await days.eventsFor(ownerA, nov14, DayItems.workout), isEmpty);
      expect(await days.watchDoneByDay(ownerA).first, isEmpty);
      expect(await workouts.watchOpenSession(ownerA).first, isNull);

      // Finishing again changes nothing, and still checks no box.
      final again = await workouts.finishSession(
        'opt',
        DateTime(2026, 11, 14, 10, 30),
        restDay: true,
      );
      expect(again, FinishOutcome.alreadyFinished);
      expect(
        (await session(nov14))!.finishedAtUtc,
        DateTime(2026, 11, 14, 9, 52).toUtc(),
      );
      expect(await days.eventsFor(ownerA, nov14, DayItems.workout), isEmpty);
    });

    test('a rest day\'s workout leaves a box checked another way as it '
        'is', () async {
      // Not reachable through the screens: nothing else checks the box.
      // The store only leaves the box alone; it never clears it.
      const nov14 = LocalDate(2026, 11, 14);
      await days.record(
        CompletionEvent.complete(
          id: eid('checked-before'),
          ownerId: ownerA,
          item: DayItems.workout,
          tappedAt: DateTime(2026, 11, 14, 8),
        ),
      );
      await workouts.startSession(
        newSession('opt', DateTime(2026, 11, 14, 9, 10)),
      );

      await workouts.finishSession(
        'opt',
        DateTime(2026, 11, 14, 9, 52),
        restDay: true,
      );

      expect((await session(nov14))!.finished, isTrue);
      expect(await workoutBox(nov14), isTrue);
      final events = await days.eventsFor(ownerA, nov14, DayItems.workout);
      expect(events.map((e) => e.id), <String>[eid('checked-before')]);
    });

    test('twice records one completion (P07 acceptance 2)', () async {
      await workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 135);
      await workouts.setReps('s1-plank-s0', 25);
      expect(await workouts.addSet('s1-squat', setId: 'extra-1'), isTrue);

      expect(await workouts.discard('s1'), DiscardOutcome.discarded);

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
        await workouts.seedSession(
          newSession('s1', DateTime(2026, 11, 11, 18, 10)),
        );
        await workouts.seedSession(
          newSession('s2', DateTime(2026, 11, 12, 18, 10)),
        );

        expect(await workouts.discard('s2'), DiscardOutcome.discarded);
        expect((await workouts.watchOpenSession(ownerA).first)!.id, 's1');
        expect(
          (await workouts.watchOpenSession(ownerA, before: nov13).first)!.id,
          's1',
        );

        expect(await workouts.discard('s1'), DiscardOutcome.discarded);
        expect(await workouts.watchOpenSession(ownerA).first, isNull);
      },
    );

    test(
      'a finished workout is never discarded: it and its box are kept',
      () async {
        await workouts.seedSession(
          newSession('s1', DateTime(2026, 11, 12, 18, 10)),
        );
        await workouts.setReps('s1-squat-s0', 5);
        await workouts.setWeight('s1-squat-s0', 135);
        await workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));

        expect(await workouts.discard('s1'), DiscardOutcome.finished);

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
      await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );

      expect(await workouts.discard('nothing'), DiscardOutcome.gone);
      expect((await session(nov12))!.id, 's1');

      expect(await workouts.discard('s1'), DiscardOutcome.discarded);
      expect(await workouts.discard('s1'), DiscardOutcome.gone);
    });

    test('only that session goes: another day\'s and another owner\'s are '
        'kept, with their sets', () async {
      await workouts.seedSession(
        newSession('s11', DateTime(2026, 11, 11, 18, 10)),
      );
      await workouts.setReps('s11-squat-s0', 6);
      await workouts.seedSession(
        newSession('s12', DateTime(2026, 11, 12, 18, 10)),
      );
      await workouts.seedSession(
        newSession('b12', DateTime(2026, 11, 12, 18, 10), owner: ownerB),
      );
      await workouts.setReps('b12-squat-s0', 7);

      expect(await workouts.discard('s12'), DiscardOutcome.discarded);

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
        await workouts.seedSession(
          newSession('s1', DateTime(2026, 11, 12, 18, 10)),
        );
        await workouts.setRest(
          's1-squat',
          baseSeconds: 120,
          endsAtUtc: DateTime.utc(2026, 11, 13, 1, 30),
        );
        expect(await workouts.restEnds(ownerA), hasLength(1));

        await workouts.discard('s1');

        expect(await workouts.restEnds(ownerA), isEmpty);
      },
    );

    test('whoever is watching the session hears that it is gone', () async {
      await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      final heard = <String?>[];
      final listening = workouts
          .watchSession(ownerA, nov12)
          .listen((s) => heard.add(s?.id));
      addTearDown(listening.cancel);
      await pumpEventQueue();
      expect(heard, <String?>['s1']);

      await workouts.discard('s1');
      await pumpEventQueue();

      expect(heard.last, isNull);
    });
  });

  group('the open session', () {
    test('is the one most recently started and not finished', () async {
      await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 11, 18, 10)),
      );
      await workouts.seedSession(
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
        await workouts.seedSession(
          newSession('s9', DateTime(2026, 11, 9, 18, 10)),
        );
        await workouts.seedSession(
          newSession('s11', DateTime(2026, 11, 11, 18, 10)),
        );
        await workouts.seedSession(
          newSession('s13', DateTime(2026, 11, 13, 18, 10)),
        );
        await workouts.seedSession(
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
      await workouts.seedSession(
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
        await workouts.seedSession(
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
      await workouts.seedSession(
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
      await workouts.seedSession(newSession('mon', DateTime(2026, 11, 9, 18)));
      await workouts.setWeight('mon-squat-s0', 135); // a weight, no reps
      await workouts.setReps('mon-plank-s0', 25); // seconds, not reps
      await workouts.seedSession(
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
      List<SessionExercise>? exercises,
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
        exercises:
            exercises ??
            <SessionExercise>[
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

    test('a copied workout keeps which exercises he added', () async {
      final copied = other(
        'copy',
        DateTime(2026, 11, 10, 6),
        exercises: [
          exercise('plan', position: 0, movementId: 'Back Squat'),
          exercise('extra', position: 1, movementId: 'Dips', added: true),
        ],
      );
      await workouts.storeOtherWorkout(copied);
      await workouts.storeOtherWorkout(copied);
      final stored = (await workouts.readSessionById(copied.id))!;
      expect(stored.exercises.map((e) => e.added), [false, true]);
      expect(await workouts.removeExercise('plan'), isFalse);
      expect(await workouts.removeExercise('extra'), isTrue);
    });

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
        'takes the sets of the one finished last, never a mix', () async {
      // The workout started first finishes last. Keep only its 95 lb sets.
      final early = other(
        'm1',
        DateTime(2026, 11, 10, 6),
        finish: DateTime(2026, 11, 10, 9),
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
          DateTime(2026, 11, 10, 7),
          finish: DateTime(2026, 11, 10, 8),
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
      expect(last[movement]!.sets.map((s) => s.weightLb), everyElement(95.0));
      expect(last[movement]!.sets.map((s) => s.position).toList(), <int>[
        for (final s in early.exercises.first.sets) s.position,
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

    test(
      'a later download does not prevent discarding the open workout on that day',
      () async {
        await workouts.startSession(
          newSession('open', DateTime(2026, 11, 12, 6)),
        );
        await workouts.storeOtherWorkout(
          other(
            'downloaded',
            DateTime(2026, 11, 12, 7),
            finish: DateTime(2026, 11, 12, 8),
          ),
        );
        final seen = await workouts.seen(ownerA, nov12);
        expect(seen.started[nov12], 'open');
        expect(
          await workouts.discardSession('open', ownerId: ownerA, seen: seen),
          DiscardOutcome.discarded,
        );
        expect(await workouts.readSessionById('open'), isNull);
        expect((await session(nov12))!.id, 'downloaded');
      },
    );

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

  group('swapping an exercise for this session', () {
    const goblet = SwapLift(
      movementId: 'Goblet Squat',
      name: 'Dumbbell Goblet Squat',
      weightMode: WeightMode.optional,
    );

    var made = 0;
    Future<bool> swap(String exerciseId, SwapLift lift) =>
        workouts.swapExercise(exerciseId, lift, newId: () => 'new-${made++}');

    test(
      'a stale picker cannot replace reps with a hold or seconds with reps',
      () async {
        await workouts.startSession(
          newSession('s1', DateTime(2026, 11, 9, 18)),
        );
        final before = (await session(nov9))!;
        const hold = SwapLift(
          movementId: 'Wall Sit',
          name: 'Wall Sit',
          weightMode: WeightMode.none,
        );
        expect(await swap('s1-squat', hold), isFalse);
        expect(await swap('s1-plank', goblet), isFalse);
        final after = (await session(nov9))!;
        expect(
          after.exercises.map((e) => e.movementId),
          before.exercises.map((e) => e.movementId),
        );
        expect(
          after.exercises.expand((e) => e.sets.map((s) => s.id)),
          before.exercises.expand((e) => e.sets.map((s) => s.id)),
        );
      },
    );

    test('puts the new movement in its place and keeps the rest of the row, '
        'and nothing else in the session changes', () async {
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 9, 18), superset: <int>[0, 1]),
      );
      await workouts.addSet('s1-squat', setId: 'added');
      await workouts.setReps('s1-plank-s0', 25);
      final before = (await session(nov9))!;

      expect(await swap('s1-squat', goblet), isTrue);

      final after = (await session(nov9))!;
      final squat = after.exercises.first;
      expect(squat.id, 's1-squat');
      expect(squat.movementId, 'Goblet Squat');
      expect(squat.name, 'Dumbbell Goblet Squat');
      expect(squat.weightMode, WeightMode.optional);
      expect(squat.prescription, before.exercises.first.prescription);
      expect(squat.restBaseSeconds, before.exercises.first.restBaseSeconds);
      expect(
        squat.sets.map((s) => (s.position, s.target)),
        before.exercises.first.sets.map((s) => (s.position, s.target)),
      );
      expect(after.superset, <int>[0, 1]);
      expect(after.exercises.last.movementId, 'Plank');
      expect(after.exercises.last.sets.first.reps, 25);
    });

    test('swaps nothing once anything is entered in one of its sets: reps, a '
        'weight or a tick', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 9, 18)));
      await workouts.setReps('s1-squat-s1', 5);
      expect(await swap('s1-squat', goblet), isFalse);
      await workouts.setReps('s1-squat-s1', null);
      await workouts.setWeight('s1-squat-s1', 135);
      expect(await swap('s1-squat', goblet), isFalse);
      await workouts.setWeight('s1-squat-s1', null);
      await workouts.setTicked('s1-squat-s1', ticked: true);
      expect(await swap('s1-squat', goblet), isFalse);
      expect((await session(nov9))!.exercises.first.movementId, 'Back Squat');

      // Emptied again, it can be.
      await workouts.setTicked('s1-squat-s1', ticked: false);
      expect(await swap('s1-squat', goblet), isTrue);
    });

    test('swaps nothing in a finished workout, or for an id that is not '
        'there', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 9, 18)));
      await workouts.finishSession('s1', DateTime(2026, 11, 9, 19));
      expect(await swap('s1-squat', goblet), isFalse);
      expect(await swap('nothing', goblet), isFalse);
      expect((await session(nov9))!.exercises.first.movementId, 'Back Squat');
    });

    test('a change to a row of the old lift that comes after the swap is not '
        'stored for the new one', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 9, 18)));
      expect(await swap('s1-squat', goblet), isTrue);
      await workouts.setReps('s1-squat-s0', 5);
      await workouts.setWeight('s1-squat-s0', 225);
      final squat = (await session(nov9))!.exercises.first;
      expect(squat.movementId, 'Goblet Squat');
      expect(squat.sets.every((s) => s.isBlank), isTrue);
      expect(squat.sets.map((s) => s.id), isNot(contains('s1-squat-s0')));
    });

    test(
      'keeps a rest timer that is running, and one that is paused',
      () async {
        await workouts.startSession(
          newSession('s1', DateTime(2026, 11, 9, 18)),
        );
        final ends = DateTime.utc(2026, 11, 10, 1, 30);
        await workouts.setRest('s1-squat', baseSeconds: 135, endsAtUtc: ends);
        expect(await swap('s1-squat', goblet), isTrue);
        var squat = (await session(nov9))!.exercises.first;
        expect(squat.movementId, 'Goblet Squat');
        expect((squat.restBaseSeconds, squat.restEndsAtUtc), (135, ends));
        await workouts.setRest('s1-squat', baseSeconds: 135, pausedSeconds: 40);
        const sumo = SwapLift(
          movementId: 'Sumo Squat',
          name: 'Dumbbell Sumo Squat',
          weightMode: WeightMode.required,
        );
        expect(await swap('s1-squat', sumo), isTrue);
        squat = (await session(nov9))!.exercises.first;
        expect(squat.movementId, 'Sumo Squat');
        expect((squat.restEndsAtUtc, squat.restPausedSeconds), (null, 40));
      },
    );

    test('swaps in no movement the session holds already', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 9, 18)));
      expect(await swap('s1-squat', goblet), isTrue);
      expect(await swap('s1-plank', goblet), isFalse);
      expect((await session(nov9))!.exercises.last.movementId, 'Plank');
      // The same movement again in its own place is no second one.
      expect(await swap('s1-squat', goblet), isTrue);
    });

    test('what he logs after a swap is the new movement\'s "last time", not '
        'the planned one\'s', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 9, 18)));
      await swap('s1-squat', goblet);
      final row = (await session(nov9))!.exercises.first.sets.first.id;
      await workouts.setReps(row, 10);
      await workouts.setWeight(row, 50);

      final last = await workouts.lastTimes(
        ownerA,
        before: nov11,
        movementIds: <String>['Back Squat', 'Goblet Squat'],
      );
      expect(last.keys, <String>['Goblet Squat']);
      expect(last['Goblet Squat']!.sets.single.weightLb, 50);
      // With the name it had that day.
      expect(last['Goblet Squat']!.name, goblet.name);
    });

    test('whoever watches the session hears of it', () async {
      await workouts.startSession(newSession('s1', DateTime(2026, 11, 9, 18)));
      final before = Completer<void>();
      final heard = expectLater(
        workouts.watchSession(ownerA, nov9).map((s) {
          if (!before.isCompleted) before.complete();
          return s!.exercises.first.movementId;
        }),
        emitsInOrder(<Object>['Back Squat', emitsThrough('Goblet Squat')]),
      );
      await before.future;
      await swap('s1-squat', goblet);
      await heard;
    });
  });
}
