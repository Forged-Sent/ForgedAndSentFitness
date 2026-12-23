import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/local_date.dart';
import '../../../storage/app_database.dart';
import '../../today/data/day_repository.dart';
import '../../today/domain/completion_event.dart';
import '../domain/prescription.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';
import 'workout_repository.dart';

/// The member's plan and workout sessions in his SQLite file, through
/// Drift.
///
/// Every change to a set is its own write, committed before the call
/// returns, so a killed app loses at most the keystroke in flight.
class DriftWorkoutRepository implements WorkoutRepository {
  /// [days] must be the day repository of the same database: finishing a
  /// session and checking the day's Workout box are one transaction.
  DriftWorkoutRepository(this._db, this._days);

  final AppDatabase _db;
  final DayRepository _days;

  @override
  bool get durable => true;

  @override
  Stream<WorkoutPlan?> watchPlan(String ownerId) {
    final query = _db.select(_db.workoutPlans)
      ..where((t) => t.ownerId.equals(ownerId));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _plan(row),
    );
  }

  @override
  Future<WorkoutPlan> ensurePlan(
    String ownerId,
    WorkoutPlan Function() create,
  ) {
    return _db.transaction(() async {
      final stored = await (_db.select(
        _db.workoutPlans,
      )..where((t) => t.ownerId.equals(ownerId))).getSingleOrNull();
      if (stored != null) return _plan(stored);
      final plan = create();
      await _db.into(_db.workoutPlans).insert(_planRow(ownerId, plan));
      return plan;
    });
  }

  @override
  Future<void> savePlan(String ownerId, WorkoutPlan plan) => _db
      .into(_db.workoutPlans)
      .insertOnConflictUpdate(_planRow(ownerId, plan));

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) =>
      _watch(() => readSession(ownerId, day));

  @override
  Future<WorkoutSession?> readSession(String ownerId, LocalDate day) {
    // One transaction: the session's row, its exercises and its sets are
    // three queries, and a finish that ran between them would give back a
    // session that is not finished with its rest timers already cleared.
    return _db.transaction(() async {
      final row =
          await (_db.select(_db.workoutSessions)..where(
                (t) => t.ownerId.equals(ownerId) & t.day.equals(day.iso),
              ))
              .getSingleOrNull();
      return row == null ? null : _session(row);
    });
  }

  @override
  Stream<WorkoutSession?> watchOpenSession(
    String ownerId, {
    LocalDate? before,
  }) {
    // In one transaction, for the reason [readSession] gives.
    return _watch(
      () => _db.transaction(() async {
        final row =
            await (_db.select(_db.workoutSessions)
                  ..where(
                    (t) =>
                        t.ownerId.equals(ownerId) &
                        t.finishedAtUtcMs.isNull() &
                        // A day is stored as its ISO date, which sorts as
                        // the calendar does.
                        (before == null
                            ? const Constant<bool>(true)
                            : t.day.isSmallerThanValue(before.iso)),
                  )
                  ..orderBy([(t) => OrderingTerm.desc(t.startedAtUtcMs)])
                  ..limit(1))
                .getSingleOrNull();
        return row == null ? null : _session(row);
      }),
    );
  }

  @override
  Future<WorkoutSession> startSession(NewSession session) {
    return _db.transaction(() async {
      final existing =
          await (_db.select(_db.workoutSessions)..where(
                (t) =>
                    t.ownerId.equals(session.ownerId) &
                    t.day.equals(session.day.iso),
              ))
              .getSingleOrNull();
      if (existing != null) return _session(existing);

      await _db
          .into(_db.workoutSessions)
          .insert(
            WorkoutSessionsCompanion.insert(
              id: session.id,
              ownerId: session.ownerId,
              day: session.day.iso,
              program: session.program,
              planDay: session.planDay,
              planWeek: session.planWeek,
              title: session.title,
              sessionType: session.sessionType,
              minutes: session.minutes,
              startedAtUtcMs: session.startedAt.toUtc().millisecondsSinceEpoch,
              startUtcOffsetMinutes: session.startedAt.timeZoneOffset.inMinutes,
              finishEventId: session.finishEventId,
              supersetPlaces: Value<String?>(
                session.superset.isEmpty ? null : session.superset.join(','),
              ),
            ),
          );
      await _db.batch((batch) {
        batch.insertAll(_db.workoutExercises, <WorkoutExercisesCompanion>[
          for (final exercise in session.exercises)
            WorkoutExercisesCompanion.insert(
              id: exercise.id,
              sessionId: session.id,
              position: exercise.position,
              movementId: exercise.movementId,
              name: exercise.name,
              prescription: exercise.prescription,
              measure: exercise.measure.name,
              weightMode: exercise.weightMode.name,
              restBaseSeconds: exercise.restBaseSeconds,
            ),
        ]);
        batch.insertAll(_db.workoutSets, <WorkoutSetsCompanion>[
          for (final exercise in session.exercises)
            for (final set in exercise.sets)
              WorkoutSetsCompanion.insert(
                id: set.id,
                exerciseId: exercise.id,
                position: set.position,
                target: set.target,
              ),
        ]);
      });
      final stored = await (_db.select(
        _db.workoutSessions,
      )..where((t) => t.id.equals(session.id))).getSingle();
      return _session(stored);
    });
  }

  /// Only a set of a session that is still in progress can change. A
  /// finished session is locked here, not just on the screen.
  static const String _inOpenSession =
      'exercise_id IN (SELECT e.id FROM workout_exercises e '
      'JOIN workout_sessions s ON s.id = e.session_id '
      'WHERE s.finished_at_utc_ms IS NULL)';

  Future<void> _updateSet(String column, String setId, Variable<Object> value) {
    return _db.customUpdate(
      'UPDATE workout_sets SET $column = ? WHERE id = ? AND $_inOpenSession',
      variables: <Variable<Object>>[value, Variable<String>(setId)],
      updates: {_db.workoutSets},
      updateKind: UpdateKind.update,
    );
  }

  @override
  Future<void> setReps(String setId, int? reps) =>
      _updateSet('reps', setId, Variable<int>(reps));

  @override
  Future<void> setWeight(String setId, double? weightLb) =>
      _updateSet('weight_lb', setId, Variable<double>(weightLb));

  @override
  Future<void> setTicked(String setId, {required bool ticked}) =>
      _updateSet('ticked', setId, Variable<bool>(ticked));

  /// The exercise with this id if its session is still in progress, or
  /// null.
  Future<WorkoutExerciseRow?> _exerciseInOpenSession(String exerciseId) async {
    final exercises = _db.workoutExercises;
    final sessions = _db.workoutSessions;
    final query =
        _db.select(exercises).join(<Join>[
          innerJoin(sessions, sessions.id.equalsExp(exercises.sessionId)),
        ])..where(
          exercises.id.equals(exerciseId) & sessions.finishedAtUtcMs.isNull(),
        );
    return (await query.getSingleOrNull())?.readTable(exercises);
  }

  @override
  Future<bool> addSet(String exerciseId, {required String setId}) {
    return _db.transaction(() async {
      final exercise = await _exerciseInOpenSession(exerciseId);
      if (exercise == null || exercise.measure == SetMeasure.tick.name) {
        return false;
      }
      final sets =
          await (_db.select(_db.workoutSets)
                ..where((t) => t.exerciseId.equals(exerciseId))
                ..orderBy([(t) => OrderingTerm.asc(t.position)]))
              .get();
      if (sets.isEmpty || sets.length >= maxSets) return false;
      // An id is a set's only key: one already in use is not used again.
      final taken = await (_db.select(
        _db.workoutSets,
      )..where((t) => t.id.equals(setId))).getSingleOrNull();
      if (taken != null) return false;
      await _db
          .into(_db.workoutSets)
          .insert(
            WorkoutSetsCompanion.insert(
              id: setId,
              exerciseId: exerciseId,
              position: sets.last.position + 1,
              target: sets.last.target,
            ),
          );
      return true;
    });
  }

  @override
  Future<bool> removeSet(String setId) {
    return _db.transaction(() async {
      final set = await (_db.select(
        _db.workoutSets,
      )..where((t) => t.id.equals(setId))).getSingleOrNull();
      // Anything entered keeps the row: he clears it first.
      if (set == null ||
          set.reps != null ||
          set.weightLb != null ||
          set.ticked) {
        return false;
      }
      final exercise = await _exerciseInOpenSession(set.exerciseId);
      if (exercise == null ||
          exercise.measure == SetMeasure.tick.name ||
          set.position < plannedSetCount(exercise.prescription)) {
        return false;
      }
      await (_db.delete(
        _db.workoutSets,
      )..where((t) => t.id.equals(setId))).go();
      // The rows after it move up, so the rows stay numbered without a
      // gap and "last time" lines up with what he sees.
      await _db.customUpdate(
        'UPDATE workout_sets SET position = position - 1 '
        'WHERE exercise_id = ? AND position > ?',
        variables: <Variable<Object>>[
          Variable<String>(set.exerciseId),
          Variable<int>(set.position),
        ],
        updates: {_db.workoutSets},
        updateKind: UpdateKind.update,
      );
      return true;
    });
  }

  /// The settings row that marks an exercise as one he added. There is one
  /// for each such exercise and none for an exercise of the plan.
  ///
  /// The exercise's own table has no column for this, and no other column
  /// is made to carry it. The row is written and deleted in the same
  /// transaction as the exercise, so neither is ever there alone.
  static String _addedKey(String exerciseId) =>
      'workout_added_exercise:$exerciseId';

  /// Which of [exerciseIds] he added.
  Future<Set<String>> _addedAmong(Iterable<String> exerciseIds) async {
    final keys = <String, String>{
      for (final id in exerciseIds) _addedKey(id): id,
    };
    final rows = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.isIn(keys.keys))).get();
    return <String>{for (final row in rows) keys[row.key]!};
  }

  @override
  Future<bool> addExercise(String sessionId, SessionExercise exercise) {
    return _db.transaction(() async {
      final session = await (_db.select(
        _db.workoutSessions,
      )..where((t) => t.id.equals(sessionId))).getSingleOrNull();
      // A finished session is locked.
      if (session == null || session.finishedAtUtcMs != null) return false;
      if (exercise.sets.isEmpty || exercise.sets.length > maxSets) {
        return false;
      }
      final others = await (_db.select(
        _db.workoutExercises,
      )..where((t) => t.sessionId.equals(sessionId))).get();
      if (others.any((e) => e.movementId == exercise.movementId)) return false;
      // An id is the only key of an exercise, and of a set.
      final setIds = <String>{for (final set in exercise.sets) set.id};
      if (setIds.length != exercise.sets.length) return false;
      final sameExercise = await (_db.select(
        _db.workoutExercises,
      )..where((t) => t.id.equals(exercise.id))).get();
      final sameSets = await (_db.select(
        _db.workoutSets,
      )..where((t) => t.id.isIn(setIds))).get();
      if (sameExercise.isNotEmpty || sameSets.isNotEmpty) return false;

      var position = 0;
      for (final other in others) {
        if (other.position >= position) position = other.position + 1;
      }
      await _db
          .into(_db.workoutExercises)
          .insert(
            WorkoutExercisesCompanion.insert(
              id: exercise.id,
              sessionId: sessionId,
              position: position,
              movementId: exercise.movementId,
              name: exercise.name,
              prescription: exercise.prescription,
              measure: exercise.measure.name,
              weightMode: exercise.weightMode.name,
              restBaseSeconds: exercise.restBaseSeconds,
            ),
          );
      for (var i = 0; i < exercise.sets.length; i++) {
        await _db
            .into(_db.workoutSets)
            .insert(
              WorkoutSetsCompanion.insert(
                id: exercise.sets[i].id,
                exerciseId: exercise.id,
                position: i,
                target: exercise.sets[i].target,
              ),
            );
      }
      await _db
          .into(_db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: _addedKey(exercise.id),
              value: 'true',
            ),
          );
      return true;
    });
  }

  @override
  Future<bool> removeExercise(String exerciseId) {
    return _db.transaction(() async {
      final exercise = await _exerciseInOpenSession(exerciseId);
      if (exercise == null) return false;
      if ((await _addedAmong(<String>[exerciseId])).isEmpty) return false;
      final sets = await (_db.select(
        _db.workoutSets,
      )..where((t) => t.exerciseId.equals(exerciseId))).get();
      // Anything entered keeps the exercise: he clears it first.
      if (sets.any(
        (set) => set.reps != null || set.weightLb != null || set.ticked,
      )) {
        return false;
      }
      await (_db.delete(
        _db.workoutSets,
      )..where((t) => t.exerciseId.equals(exerciseId))).go();
      await (_db.delete(
        _db.workoutExercises,
      )..where((t) => t.id.equals(exerciseId))).go();
      await (_db.delete(
        _db.appSettings,
      )..where((t) => t.key.equals(_addedKey(exerciseId)))).go();
      return true;
    });
  }

  @override
  Future<void> setRest(
    String exerciseId, {
    required int baseSeconds,
    DateTime? endsAtUtc,
    int? pausedSeconds,
  }) {
    return _db.customUpdate(
      'UPDATE workout_exercises SET rest_base_seconds = ?, '
      'rest_ends_at_utc_ms = ?, rest_paused_seconds = ? '
      'WHERE id = ? AND session_id IN (SELECT id FROM workout_sessions '
      'WHERE finished_at_utc_ms IS NULL)',
      variables: <Variable<Object>>[
        Variable<int>(baseSeconds),
        Variable<int>(endsAtUtc?.toUtc().millisecondsSinceEpoch),
        Variable<int>(pausedSeconds),
        Variable<String>(exerciseId),
      ],
      updates: {_db.workoutExercises},
      updateKind: UpdateKind.update,
    );
  }

  @override
  Future<Map<String, DateTime>> restEnds(String ownerId) async {
    final rows = await _db
        .customSelect(
          'SELECT e.id AS id, e.rest_ends_at_utc_ms AS ends '
          'FROM workout_exercises e '
          'JOIN workout_sessions s ON s.id = e.session_id '
          'WHERE s.owner_id = ? AND s.finished_at_utc_ms IS NULL '
          'AND e.rest_ends_at_utc_ms IS NOT NULL',
          variables: <Variable<Object>>[Variable<String>(ownerId)],
          readsFrom: {_db.workoutExercises, _db.workoutSessions},
        )
        .get();
    return <String, DateTime>{
      for (final row in rows)
        row.read<String>('id'): DateTime.fromMillisecondsSinceEpoch(
          row.read<int>('ends'),
          isUtc: true,
        ),
    };
  }

  @override
  Future<FinishOutcome> finishSession(String sessionId, DateTime now) {
    return _db.transaction(() async {
      final row = await (_db.select(
        _db.workoutSessions,
      )..where((t) => t.id.equals(sessionId))).getSingleOrNull();
      if (row == null) {
        throw StateError('There is no workout session with this id.');
      }
      if (row.finishedAtUtcMs != null) return FinishOutcome.alreadyFinished;

      await (_db.update(
        _db.workoutSessions,
      )..where((t) => t.id.equals(sessionId))).write(
        WorkoutSessionsCompanion(
          finishedAtUtcMs: Value(now.toUtc().millisecondsSinceEpoch),
          finishUtcOffsetMinutes: Value(now.timeZoneOffset.inMinutes),
        ),
      );
      // A rest timer left running stops with the workout.
      await (_db.update(
        _db.workoutExercises,
      )..where((t) => t.sessionId.equals(sessionId))).write(
        const WorkoutExercisesCompanion(
          restEndsAtUtcMs: Value(null),
          restPausedSeconds: Value(null),
        ),
      );
      // The same database and the same transaction: the session is never
      // finished without its completion, or the reverse. The box belongs
      // to the day the session started on, whatever day it is now.
      await _days.record(
        CompletionEvent(
          id: row.finishEventId,
          ownerId: row.ownerId,
          day: LocalDate.parse(row.day),
          item: DayItems.workout,
          done: true,
          tappedAtUtc: now.toUtc(),
          utcOffset: now.timeZoneOffset,
        ),
      );
      return FinishOutcome.finished;
    });
  }

  @override
  Future<bool> discardSession(String sessionId) {
    return _db.transaction(() async {
      final row = await (_db.select(
        _db.workoutSessions,
      )..where((t) => t.id.equals(sessionId))).getSingleOrNull();
      // A finished workout is locked here, not just on the screen: it is
      // never deleted, and its box stays checked.
      if (row == null || row.finishedAtUtcMs != null) return false;
      // Sets first, then exercises, then the session: each row refers to
      // the one after it, and SQLite checks those references.
      final exercisesOfSession = _db.selectOnly(_db.workoutExercises)
        ..addColumns(<Expression<Object>>[_db.workoutExercises.id])
        ..where(_db.workoutExercises.sessionId.equals(sessionId));
      await (_db.delete(
        _db.workoutSets,
      )..where((t) => t.exerciseId.isInQuery(exercisesOfSession))).go();
      // The marks of the exercises he added to it go in the same
      // transaction as the exercises, so no mark is ever there alone.
      final ids = await exercisesOfSession
          .map((row) => row.read(_db.workoutExercises.id)!)
          .get();
      await (_db.delete(
        _db.appSettings,
      )..where((t) => t.key.isIn(ids.map(_addedKey)))).go();
      await (_db.delete(
        _db.workoutExercises,
      )..where((t) => t.sessionId.equals(sessionId))).go();
      await (_db.delete(
        _db.workoutSessions,
      )..where((t) => t.id.equals(sessionId))).go();
      return true;
    });
  }

  @override
  Future<Map<String, LastTime>> lastTimes(
    String ownerId, {
    required LocalDate before,
    required Iterable<String> movementIds,
  }) async {
    final ids = movementIds.toSet();
    if (ids.isEmpty) return const <String, LastTime>{};
    final sets = _db.workoutSets;
    final exercises = _db.workoutExercises;
    final sessions = _db.workoutSessions;
    final query =
        _db.select(sets).join(<Join>[
            innerJoin(exercises, exercises.id.equalsExp(sets.exerciseId)),
            innerJoin(sessions, sessions.id.equalsExp(exercises.sessionId)),
          ])
          ..where(
            sessions.ownerId.equals(ownerId) &
                sessions.day.isSmallerThanValue(before.iso) &
                exercises.movementId.isIn(ids) &
                exercises.measure.equals(SetMeasure.reps.name) &
                sets.reps.isBiggerThanValue(0),
          )
          ..orderBy(<OrderingTerm>[
            OrderingTerm.desc(sessions.day),
            OrderingTerm.asc(exercises.position),
            OrderingTerm.asc(sets.position),
          ]);

    final latestDay = <String, String>{};
    final found = <String, List<LastSet>>{};
    for (final row in await query.get()) {
      final movement = row.readTable(exercises).movementId;
      final day = row.readTable(sessions).day;
      // Rows come newest day first; only that day's sets are "last time".
      if (latestDay.putIfAbsent(movement, () => day) != day) continue;
      final set = row.readTable(sets);
      found
          .putIfAbsent(movement, () => <LastSet>[])
          .add(
            LastSet(
              position: set.position,
              reps: set.reps!,
              weightLb: set.weightLb,
            ),
          );
    }
    return <String, LastTime>{
      for (final entry in found.entries)
        entry.key: LastTime(
          day: LocalDate.parse(latestDay[entry.key]!),
          sets: List<LastSet>.unmodifiable(entry.value),
        ),
    };
  }

  /// The value of [read] at once, then again after every change to a
  /// workout table. Reads run one after another, so an older read can
  /// never arrive after a newer one.
  Stream<T> _watch<T>(Future<T> Function() read) {
    return Stream<T>.multi((controller) {
      var pending = Future<void>.value();
      void emit() {
        pending = pending.then((_) async {
          if (controller.isClosed) return;
          try {
            final value = await read();
            if (!controller.isClosed) controller.add(value);
          } catch (error, stack) {
            if (!controller.isClosed) controller.addError(error, stack);
          }
        });
      }

      final updates = _db
          .tableUpdates(
            TableUpdateQuery.onAllTables(
              <ResultSetImplementation<Object?, Object?>>[
                _db.workoutSessions,
                _db.workoutExercises,
                _db.workoutSets,
              ],
            ),
          )
          .listen((_) => emit());
      emit();
      controller.onCancel = updates.cancel;
    });
  }

  Future<WorkoutSession> _session(WorkoutSessionRow row) async {
    final exerciseRows =
        await (_db.select(_db.workoutExercises)
              ..where((t) => t.sessionId.equals(row.id))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    final setRows =
        await (_db.select(_db.workoutSets)
              ..where((t) => t.exerciseId.isIn(exerciseRows.map((e) => e.id)))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    final added = await _addedAmong(exerciseRows.map((e) => e.id));
    final setsByExercise = <String, List<SessionSet>>{};
    for (final set in setRows) {
      setsByExercise
          .putIfAbsent(set.exerciseId, () => <SessionSet>[])
          .add(
            SessionSet(
              id: set.id,
              position: set.position,
              target: set.target,
              reps: set.reps,
              weightLb: set.weightLb,
              ticked: set.ticked,
            ),
          );
    }
    return WorkoutSession(
      id: row.id,
      ownerId: row.ownerId,
      day: LocalDate.parse(row.day),
      program: row.program,
      planDay: row.planDay,
      planWeek: row.planWeek,
      title: row.title,
      sessionType: row.sessionType,
      minutes: row.minutes,
      // The instants and the offsets come back as they were stored.
      startedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.startedAtUtcMs,
        isUtc: true,
      ),
      startUtcOffset: Duration(minutes: row.startUtcOffsetMinutes),
      finishedAtUtc: row.finishedAtUtcMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row.finishedAtUtcMs!,
              isUtc: true,
            ),
      finishUtcOffset: row.finishUtcOffsetMinutes == null
          ? null
          : Duration(minutes: row.finishUtcOffsetMinutes!),
      finishEventId: row.finishEventId,
      superset: _places(row.supersetPlaces),
      exercises: List<SessionExercise>.unmodifiable(<SessionExercise>[
        for (final exercise in exerciseRows)
          SessionExercise(
            id: exercise.id,
            position: exercise.position,
            movementId: exercise.movementId,
            name: exercise.name,
            prescription: exercise.prescription,
            measure: SetMeasure.values.byName(exercise.measure),
            weightMode: WeightMode.values.byName(exercise.weightMode),
            restBaseSeconds: exercise.restBaseSeconds,
            restEndsAtUtc: exercise.restEndsAtUtcMs == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(
                    exercise.restEndsAtUtcMs!,
                    isUtc: true,
                  ),
            restPausedSeconds: exercise.restPausedSeconds,
            sets: List<SessionSet>.unmodifiable(
              setsByExercise[exercise.id] ?? const <SessionSet>[],
            ),
            added: added.contains(exercise.id),
          ),
      ]),
    );
  }

  /// The stored superset mark, `5,6`, as places. Null, or anything that
  /// is not whole numbers joined by commas, is no mark.
  static List<int> _places(String? stored) {
    if (stored == null || stored.isEmpty) return const <int>[];
    final places = <int>[];
    for (final part in stored.split(',')) {
      final place = int.tryParse(part);
      if (place == null) return const <int>[];
      places.add(place);
    }
    return List<int>.unmodifiable(places);
  }

  static WorkoutPlan _plan(WorkoutPlanRow row) => WorkoutPlan(
    program: row.program,
    equipment: row.equipment,
    restWeekday: row.restWeekday,
    liftWeekdays: <int>[
      for (final part in row.liftWeekdays.split(',')) int.parse(part),
    ],
    fourthDay: row.fourthDay,
    start: LocalDate.parse(row.startDay),
  );

  static WorkoutPlansCompanion _planRow(String ownerId, WorkoutPlan plan) =>
      WorkoutPlansCompanion.insert(
        ownerId: ownerId,
        program: plan.program,
        equipment: plan.equipment,
        restWeekday: plan.restWeekday,
        liftWeekdays: plan.liftWeekdays.join(','),
        fourthDay: plan.fourthDay,
        startDay: plan.start.iso,
      );
}
