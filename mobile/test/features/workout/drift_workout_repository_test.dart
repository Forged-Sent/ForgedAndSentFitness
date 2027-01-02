import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/data/drift_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/data/drift_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';

import '../../support/event_ids.dart';
import 'workout_repository_contract.dart';

/// A folder that is deleted when the test ends.
Future<Directory> temporaryFolder() async {
  final folder = await Directory.systemTemp.createTemp('fs-s3-test-');
  addTearDown(() async {
    if (await folder.exists()) await folder.delete(recursive: true);
  });
  return folder;
}

void main() {
  group('DriftWorkoutRepository', () {
    workoutRepositoryContract(() async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final days = DriftDayRepository(database);
      return (workouts: DriftWorkoutRepository(database, days), days: days);
    });
  });

  group('DriftWorkoutRepository, a read that overlaps a finish', () {
    test(
      'is the session wholly before the finish or wholly after it',
      () async {
        final database = AppDatabase(NativeDatabase.memory());
        addTearDown(database.close);
        final days = DriftDayRepository(database);
        final workouts = DriftWorkoutRepository(database, days);
        final started = DateTime(2026, 11, 12, 18, 10);
        await workouts.seedSession(newSession('s1', started));
        await workouts.setReps('s1-squat-s0', 5);
        await workouts.setWeight('s1-squat-s0', 135);
        await workouts.setRest(
          's1-squat',
          baseSeconds: 120,
          endsAtUtc: DateTime.utc(2026, 11, 13, 1, 30),
        );

        // Asked for in the same moment: the read first, then the finish,
        // which clears every rest timer.
        final reading = workouts.readSession(ownerA, nov12);
        final finishing = workouts.finishSession(
          's1',
          started.add(const Duration(minutes: 40)),
        );
        final read = (await reading)!;
        await finishing;

        final squat = read.exercises.first;
        if (read.finished) {
          expect(squat.restEndsAtUtc, isNull);
        } else {
          // Not finished, so its rest timer is still as it was set.
          expect(squat.restEndsAtUtc, DateTime.utc(2026, 11, 13, 1, 30));
        }
      },
    );
  });

  group('DriftWorkoutRepository on a real SQLite file', () {
    test('kill mid-set and relaunch: every entered set is there and the '
        'clock is right (P07 acceptance 1)', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      expect(first.workouts.durable, isTrue);

      final started = DateTime(2026, 11, 12, 18, 10);
      await first.workouts.ensurePlan(
        owner,
        () => WorkoutPlan.startingFor(nov12),
      );
      await first.workouts.seedSession(newSession('s1', started, owner: owner));
      await first.workouts.setReps('s1-squat-s0', 5);
      await first.workouts.setWeight('s1-squat-s0', 135);
      await first.workouts.setReps('s1-squat-s1', 5);
      await first.workouts.setWeight('s1-squat-s1', 137.5);
      // Mid-set: the third set has its reps and not yet its weight.
      await first.workouts.setReps('s1-squat-s2', 4);
      final restEnds = DateTime.utc(2026, 11, 13, 0, 30);
      await first.workouts.setRest(
        's1-squat',
        baseSeconds: 120,
        endsAtUtc: restEnds,
      );

      // The app is killed: its database is never closed. A new process
      // opens the same file. Drift warns about two databases in one
      // process; here that is the point.
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false,
      );
      final relaunched = await openLocalStoreIn(folder, background: false);
      addTearDown(first.close);
      addTearDown(relaunched.close);

      expect(relaunched.ownerId, owner);
      final session = (await relaunched.workouts
          .watchSession(owner, nov12)
          .first)!;
      expect(session.finished, isFalse);
      final squat = session.exercises.first;
      expect(squat.sets.map((s) => (s.reps, s.weightLb)), <(int?, double?)>[
        (5, 135),
        (5, 137.5),
        (4, null),
      ]);
      expect(squat.movementId, 'Back Squat');
      expect(squat.prescription, '3 x 5 (RPE 7, rest 2 min)');
      // The clock is worked out from the stored start, so it has kept
      // running while the app was gone.
      expect(session.startedAtUtc, started.toUtc());
      expect(
        session.elapsedAt(started.add(const Duration(minutes: 17, seconds: 5))),
        const Duration(minutes: 17, seconds: 5),
      );
      // So has the rest timer.
      expect(squat.restEndsAtUtc, restEnds);
      expect(
        squat.restAt(restEnds.subtract(const Duration(seconds: 45))).left,
        45,
      );
      expect(
        (await relaunched.workouts.watchOpenSession(owner).first)!.id,
        's1',
      );
      expect((await relaunched.workouts.watchPlan(owner).first)!.start, nov9);
    });

    test(
      'a private workout survives a restart and stays off the outbox',
      () async {
        final folder = await temporaryFolder();
        final first = await openLocalStoreIn(folder, background: false);
        final at = DateTime(2026, 11, 12, 9);
        final id = eid('private');
        final owner = first.ownerId;
        await first.workouts.startSession(
          NewSession.own(
            id: id,
            ownerId: owner,
            name: 'Morning session',
            startedAt: at,
            finishEventId: eid('private-finish'),
          ),
        );
        final lift = exercise(
          'lift',
          position: 0,
          movementId: privateMovementId('Sled pull'),
          name: 'Sled pull',
        );
        expect(
          await first.workouts.addExercise(id, lift, ownerId: owner),
          isTrue,
        );
        await first.workouts.setReps('lift-s0', 8);
        await first.workouts.setWeight('lift-s0', 40);
        await first.close();
        final reopened = await openLocalStoreIn(folder, background: false);
        await reopened.workouts.finishSession(
          id,
          at.add(const Duration(minutes: 20)),
        );
        await reopened.close();
        final finalStore = await openLocalStoreIn(folder, background: false);
        addTearDown(finalStore.close);
        final session = (await finalStore.workouts.readSessionById(id))!;
        expect(session.title, 'Morning session');
        expect(session.isOwn, isTrue);
        expect(session.finished, isTrue);
        expect(session.sendState, isNull);
        expect(session.exercises.single.added, isTrue);
        expect(session.totals.volumeLb, 320);
        expect(await finalStore.workouts.readSession(owner, nov12), isNull);
        expect(
          (await finalStore.days.watchDay(owner, nov12).first).isDone(
            DayItems.workout,
          ),
          isFalse,
        );
      },
    );

    test(
      'a warm-up survives reopening and stays out of working history',
      () async {
        final folder = await temporaryFolder();
        final first = await openLocalStoreIn(folder, background: false);
        await first.workouts.startSession(
          newSession('s1', DateTime(2026, 11, 12, 18, 10)),
        );
        expect(
          await first.workouts.addSet('s1-squat', setId: 'w1', warmUp: true),
          isTrue,
        );
        await first.workouts.setReps('w1', 8);
        await first.workouts.setWeight('w1', 45);
        await first.close();
        final reopened = await openLocalStoreIn(folder, background: false);
        addTearDown(reopened.close);
        final s = (await reopened.workouts.readSession(ownerA, nov12))!;
        expect(s.exercises.first.warmUpSets.single.weightLb, 45);
        expect(s.exercises.first.lastSets, isEmpty);
        expect(s.totals.volumeLb, 360);
      },
    );

    test('trade two days, close the database, reopen: the week is still as '
        'he traded it', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      final traded = WeekOrder.planned(
        nov12,
        WorkoutPlan.startingFor(nov12),
      ).trade(nov12, nov12.addDays(2));
      await first.workouts.orderWeek(owner, nov9, (_, _) => traded);
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      expect(await reopened.workouts.watchWeekOrder(owner, nov9).first, traded);
    });

    test('start a workout with a superset, close the database, reopen: '
        'the mark is still with the session', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      await first.workouts.seedSession(
        newSession(
          's1',
          DateTime(2026, 11, 12, 18, 10),
          owner: owner,
          superset: <int>[0, 1],
        ),
      );
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      final session = (await reopened.workouts
          .watchSession(owner, nov12)
          .first)!;
      expect(session.superset, <int>[0, 1]);
      expect(session.supersetLabels, <String?>['A1', 'A2']);
    });

    test('reorder the exercises, close the database, reopen: the new order '
        'and the superset mark at its new places are still with the session '
        '(decision 2026-12-05-reorder-exercises, A)', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      await first.workouts.startSession(
        newSession(
          's1',
          DateTime(2026, 11, 12, 18, 10),
          owner: owner,
          superset: <int>[0, 1],
          exercises: <SessionExercise>[
            exercise(
              's1-curl',
              position: 0,
              movementId: 'Cable Curl',
              prescription: 'Superset A1: 3 x 12 (RIR 3). Go straight to A2',
            ),
            exercise(
              's1-triceps',
              position: 1,
              movementId: 'Overhead Triceps Extension',
              prescription: 'Superset A2: 3 x 12 (RIR 3). Rest 45 to 60 sec',
            ),
            exercise('s1-squat', position: 2, movementId: 'Back Squat'),
          ],
        ),
      );
      await first.workouts.setReps('s1-squat-s0', 5);
      expect(
        await first.workouts.reorderExercises('s1', <String>[
          's1-squat',
          's1-curl',
          's1-triceps',
        ]),
        isTrue,
      );
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      final session = (await reopened.workouts
          .watchSession(owner, nov12)
          .first)!;
      expect(session.exercises.map((e) => (e.id, e.position)), <(String, int)>[
        ('s1-squat', 0),
        ('s1-curl', 1),
        ('s1-triceps', 2),
      ]);
      expect(session.exercises.first.sets.first.reps, 5);
      expect(session.superset, <int>[1, 2]);
      expect(session.supersetLabels, <String?>[null, 'A1', 'A2']);
    });

    test('add two sets, remove one, close the database, reopen: the rows '
        'are as he left them', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      await first.workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
      );
      await first.workouts.addSet('s1-squat', setId: 'extra-1');
      await first.workouts.addSet('s1-squat', setId: 'extra-2');
      await first.workouts.setReps('extra-2', 6);
      await first.workouts.setWeight('extra-2', 100);
      await first.workouts.removeSet('extra-1');
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      final squat = (await reopened.workouts.watchSession(owner, nov12).first)!
          .exercises
          .first;
      expect(
        squat.sets.map((s) => (s.id, s.position, s.reps, s.weightLb)),
        <(String, int, int?, double?)>[
          ('s1-squat-s0', 0, null, null),
          ('s1-squat-s1', 1, null, null),
          ('s1-squat-s2', 2, null, null),
          ('extra-2', 3, 6, 100),
        ],
      );
      // The reopened store still knows which row he added.
      expect(await reopened.workouts.removeSet('s1-squat-s2'), isFalse);
      await reopened.workouts.setReps('extra-2', null);
      await reopened.workouts.setWeight('extra-2', null);
      expect(await reopened.workouts.removeSet('extra-2'), isTrue);
    });

    test('add two exercises, remove one, close the database, reopen: the '
        'other is there as he left it, still marked as added', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      await first.workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
      );
      await first.workouts.addExercise(
        's1',
        exercise('curl', position: 0, movementId: 'Barbell Curl'),
        ownerId: owner,
      );
      await first.workouts.addExercise(
        's1',
        exercise('dips', position: 0, movementId: 'Dips'),
        ownerId: owner,
      );
      await first.workouts.setReps('dips-s0', 9);
      await first.workouts.removeExercise('curl');
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      final exercises =
          (await reopened.workouts.watchSession(owner, nov12).first)!.exercises;
      expect(exercises.map((e) => (e.id, e.added)), <(String, bool)>[
        ('s1-squat', false),
        ('s1-plank', false),
        ('dips', true),
      ]);
      expect(exercises.last.sets.first.reps, 9);
      // The reopened store still knows which one he added.
      expect(await reopened.workouts.removeExercise('s1-plank'), isFalse);
      expect(await reopened.workouts.removeExercise('dips'), isFalse);
      await reopened.workouts.setReps('dips-s0', null);
      expect(await reopened.workouts.removeExercise('dips'), isTrue);
    });

    test('finish, close the database, reopen: finished, and the Workout '
        'box is checked', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      await first.workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10), owner: owner),
      );
      await first.workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52));
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      final session = (await reopened.workouts
          .watchSession(owner, nov12)
          .first)!;
      expect(session.finished, isTrue);
      expect(
        (await reopened.days.watchDay(owner, nov12).first).isDone(
          DayItems.workout,
        ),
        isTrue,
      );
      // Finishing again after a reopen still records nothing more.
      await reopened.workouts.finishSession('s1', DateTime(2026, 11, 13, 7));
      expect(
        await reopened.days.eventsFor(owner, nov12, DayItems.workout),
        hasLength(1),
      );
    });

    test('finish a rest day\'s workout, close the database, reopen: '
        'finished, and the Workout box is still not checked', () async {
      const nov14 = LocalDate(2026, 11, 14);
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      await first.workouts.startSession(
        newSession('opt', DateTime(2026, 11, 14, 9, 10), owner: owner),
      );
      await first.workouts.finishSession(
        'opt',
        DateTime(2026, 11, 14, 9, 52),
        restDay: true,
      );
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      final session = (await reopened.workouts
          .watchSession(owner, nov14)
          .first)!;
      expect(session.finished, isTrue);
      expect(
        (await reopened.days.watchDay(owner, nov14).first).isDone(
          DayItems.workout,
        ),
        isFalse,
      );
      expect(
        await reopened.days.eventsFor(owner, nov14, DayItems.workout),
        isEmpty,
      );
    });

    test('discard, close the database, reopen: the session, its exercises '
        'and its sets are gone from the file, and the other day\'s are kept '
        '(record 2026-12-05-workout-never-finished)', () async {
      final folder = await temporaryFolder();
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      await first.workouts.seedSession(
        newSession('s11', DateTime(2026, 11, 11, 18, 10), owner: owner),
      );
      await first.workouts.seedSession(
        newSession('s12', DateTime(2026, 11, 12, 18, 10), owner: owner),
      );
      await first.workouts.setReps('s12-squat-s0', 5);
      await first.workouts.setWeight('s12-squat-s0', 135);
      expect(
        await first.workouts.discard('s12', owner: owner),
        DiscardOutcome.discarded,
      );
      await first.close();

      // The file itself: one session left, with its own rows only.
      final file = openAppDatabase(
        databaseFileFor(folder, owner),
        background: false,
      );
      final sessions = await file.select(file.workoutSessions).get();
      expect(sessions.map((s) => s.id), <String>['s11']);
      final exercises = await file.select(file.workoutExercises).get();
      expect(exercises.map((e) => e.sessionId).toSet(), <String>{'s11'});
      final sets = await file.select(file.workoutSets).get();
      expect(sets, hasLength(5));
      expect(
        sets.map((s) => s.exerciseId).toSet(),
        exercises.map((e) => e.id).toSet(),
      );
      await file.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);

      expect(await reopened.workouts.watchSession(owner, nov12).first, isNull);
      expect(
        (await reopened.workouts.watchOpenSession(owner).first)!.id,
        's11',
      );
      final kept = (await reopened.workouts.watchSession(owner, nov11).first)!;
      expect(kept.exercises.map((e) => e.sets.length), <int>[3, 2]);
      expect(
        await reopened.days.eventsFor(owner, nov12, DayItems.workout),
        isEmpty,
      );
    });

    test('a session and its exercises and sets are deleted together', () async {
      final folder = await temporaryFolder();
      final database = openAppDatabase(
        File('${folder.path}/discard.sqlite'),
        background: false,
      );
      addTearDown(database.close);
      final workouts = DriftWorkoutRepository(
        database,
        DriftDayRepository(database),
      );
      await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      await workouts.seedSession(
        newSession('s2', DateTime(2026, 11, 13, 18, 10)),
      );
      // An exercise he added to each: its mark goes with its own workout.
      expect(
        await workouts.addExercise(
          's1',
          exercise('s1-curl', position: 0, movementId: 'Barbell Curl'),
          ownerId: ownerA,
        ),
        isTrue,
      );
      expect(
        await workouts.addExercise(
          's2',
          exercise('s2-curl', position: 0, movementId: 'Barbell Curl'),
          ownerId: ownerA,
        ),
        isTrue,
      );
      Future<List<String>> marks() async => <String>[
        for (final row in await database.select(database.appSettings).get())
          if (row.key.startsWith('workout_added_exercise:')) row.key,
      ];
      expect(await marks(), hasLength(2));
      final exercisesBefore =
          (await database.select(database.workoutExercises).get()).length;
      final setsBefore =
          (await database.select(database.workoutSets).get()).length;
      // The session's own row cannot be deleted: the sets, exercises and
      // marks deleted before it in the same transaction come back.
      await database.customStatement(
        'CREATE TRIGGER refuse_session_delete BEFORE DELETE ON '
        "workout_sessions BEGIN SELECT RAISE(ABORT, 'refused by the test'); "
        'END;',
      );

      await expectLater(workouts.discard('s1'), throwsA(anything));

      final session = (await workouts.watchSession(ownerA, nov12).first)!;
      expect(session.exercises, hasLength(3));
      expect(
        await database.select(database.workoutExercises).get(),
        hasLength(exercisesBefore),
      );
      expect(
        await database.select(database.workoutSets).get(),
        hasLength(setsBefore),
      );
      expect(await marks(), hasLength(2));

      // Without the trigger, the rows go, and only that session's.
      await database.customStatement('DROP TRIGGER refuse_session_delete');
      expect(await workouts.discard('s1'), DiscardOutcome.discarded);
      expect(await marks(), <String>['workout_added_exercise:s2-curl']);
      expect(
        await database.select(database.workoutSessions).get(),
        hasLength(1),
      );
      expect(
        await database.select(database.workoutExercises).get(),
        hasLength(exercisesBefore ~/ 2),
      );
      expect(
        await database.select(database.workoutSets).get(),
        hasLength(setsBefore ~/ 2),
      );
    });

    test('if the Workout box cannot be checked, the session is not '
        'finished either', () async {
      final folder = await temporaryFolder();
      final database = openAppDatabase(
        File('${folder.path}/atomic.sqlite'),
        background: false,
      );
      addTearDown(database.close);
      final days = DriftDayRepository(database);
      final workouts = DriftWorkoutRepository(database, days);
      await workouts.seedSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      await database.customStatement(
        'CREATE TRIGGER refuse_day_state BEFORE INSERT ON day_states '
        "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
      );

      await expectLater(
        workouts.finishSession('s1', DateTime(2026, 11, 12, 18, 52)),
        throwsA(anything),
      );

      final session = (await workouts.watchSession(ownerA, nov12).first)!;
      expect(session.finished, isFalse);
      // Nothing went into the workout outbox either.
      expect(session.sendState, isNull);
      expect(await database.select(database.completionEvents).get(), isEmpty);
      expect(await database.select(database.dayStates).get(), isEmpty);
    });

    test('adding an exercise and removing one are each done whole or not at '
        'all, and a removed one leaves nothing behind', () async {
      final folder = await temporaryFolder();
      final database = openAppDatabase(
        File('${folder.path}/added.sqlite'),
        background: false,
      );
      addTearDown(database.close);
      final workouts = DriftWorkoutRepository(
        database,
        DriftDayRepository(database),
      );
      await workouts.startSession(
        newSession('s1', DateTime(2026, 11, 12, 18, 10)),
      );
      Future<(int, int, int)> rows() async => (
        (await database.select(database.workoutExercises).get()).length,
        (await database.select(database.workoutSets).get()).length,
        (await database.select(database.appSettings).get())
            .where((row) => row.key.startsWith('workout_added_exercise:'))
            .length,
      );
      final curl = exercise('curl', position: 0, movementId: 'Barbell Curl');
      final before = await rows();

      // The mark cannot be written: neither are the exercise and its sets.
      await database.customStatement(
        'CREATE TRIGGER refuse_mark BEFORE INSERT ON app_settings '
        "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
      );
      await expectLater(
        workouts.addExercise('s1', curl, ownerId: ownerA),
        throwsA(anything),
      );
      expect(await rows(), before);
      await database.customStatement('DROP TRIGGER refuse_mark');

      expect(await workouts.addExercise('s1', curl, ownerId: ownerA), isTrue);
      final added = await rows();
      expect(added, (before.$1 + 1, before.$2 + curl.sets.length, 1));

      // The mark cannot be deleted: the exercise and its sets stay.
      await database.customStatement(
        'CREATE TRIGGER keep_mark BEFORE DELETE ON app_settings '
        "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
      );
      await expectLater(workouts.removeExercise('curl'), throwsA(anything));
      expect(await rows(), added);
      await database.customStatement('DROP TRIGGER keep_mark');

      expect(await workouts.removeExercise('curl'), isTrue);
      expect(await rows(), before);
    });

    test('a session and its exercises and sets are stored together', () async {
      final folder = await temporaryFolder();
      final database = openAppDatabase(
        File('${folder.path}/together.sqlite'),
        background: false,
      );
      addTearDown(database.close);
      final workouts = DriftWorkoutRepository(
        database,
        DriftDayRepository(database),
      );
      // Create the schema, then make every write of a set fail.
      await database.select(database.workoutSets).get();
      await database.customStatement(
        'CREATE TRIGGER refuse_set BEFORE INSERT ON workout_sets '
        "BEGIN SELECT RAISE(ABORT, 'refused by the test'); END;",
      );

      await expectLater(
        workouts.seedSession(newSession('s1', DateTime(2026, 11, 12, 18, 10))),
        throwsA(anything),
      );

      expect(await database.select(database.workoutSessions).get(), isEmpty);
      expect(await database.select(database.workoutExercises).get(), isEmpty);
    });

    test('the database refuses a set that belongs to no exercise', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      await expectLater(
        database
            .into(database.workoutSets)
            .insert(
              WorkoutSetsCompanion.insert(
                id: 'orphan',
                exerciseId: 'no-such-exercise',
                position: 0,
                target: '5',
              ),
            ),
        throwsA(anything),
      );
    });
  });
  group('DriftWorkoutRepository, what sync needs on the phone (S4a slice 4)', () {
    late AppDatabase database;
    late DriftDayRepository days;
    late DriftWorkoutRepository workouts;
    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      days = DriftDayRepository(database);
      workouts = DriftWorkoutRepository(database, days);
    });

    test('two starts of one day begun together store one workout', () async {
      final at = DateTime(2026, 11, 12, 6);
      final results = await Future.wait([
        workouts.startSession(newSession('s1', at)),
        workouts.startSession(
          newSession('s2', at.add(const Duration(seconds: 1))),
        ),
      ]);
      expect(results[0].id, results[1].id);
      final rows = await database.select(database.workoutSessions).get();
      expect(rows, hasLength(1));
    });

    test('every event is pending in the outbox, with no reason', () async {
      await days.record(
        CompletionEvent.complete(
          id: eid('e1'),
          ownerId: ownerA,
          item: DayItems.devotional,
          tappedAt: DateTime(2026, 11, 12, 6),
        ),
      );
      final row = await database.select(database.completionEvents).getSingle();
      expect(row.sendState, 'pending');
      expect(row.refusalReason, isNull);
    });

    test(
      'a plan the app made is marked so, with nothing to send; a plan he '
      'set is pending, with a change id, and a new one at each change',
      () async {
        final plan = WorkoutPlan.startingFor(nov9);
        await workouts.ensurePlan(ownerA, () => plan);
        var row = await database.select(database.workoutPlans).getSingle();
        expect(row.madeByApp, isTrue);
        expect(row.sendState, 'none');
        expect(row.latestChangeId, isNull);

        await workouts.savePlan(ownerA, plan);
        row = await database.select(database.workoutPlans).getSingle();
        expect(row.madeByApp, isFalse);
        expect(row.sendState, 'pending');
        final first = row.latestChangeId!;
        expect(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
          ).hasMatch(first),
          isTrue,
        );
        await workouts.savePlan(ownerA, plan);
        row = await database.select(database.workoutPlans).getSingle();
        expect(row.latestChangeId, isNot(first));
      },
    );

    test(
      'the database lets a day hold two workouts: no key of one per day',
      () async {
        await workouts.startSession(
          newSession('s1', DateTime(2026, 11, 12, 6)),
        );
        await database.customStatement(
          "INSERT INTO workout_sessions (id, owner_id, day, program, plan_day, "
          "plan_week, title, session_type, minutes, started_at_utc_ms, "
          "start_utc_offset_minutes, finish_event_id) VALUES ('s2', '$ownerA', "
          "'2026-11-12', 'Forged', 1, 1, 'Second', 'Core', 45, 1794560000000, "
          "-420, '${eid('s2-finish')}')",
        );
        expect(
          await workouts.watchSessionsOn(ownerA, nov12).first,
          hasLength(2),
        );
      },
    );
  });
}
