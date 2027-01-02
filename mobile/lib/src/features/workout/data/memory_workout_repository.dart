import 'dart:async';

import '../../../core/local_date.dart';
import '../../../core/send_state.dart';
import '../../today/data/day_repository.dart';
import '../../today/domain/completion_event.dart';
import '../domain/exercise_order.dart';
import '../domain/prescription.dart' show maxSets;
import '../domain/week_order.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';
import '../domain/workout_swap.dart';
import 'workout_repository.dart';

/// The member's plan and sessions held in memory only. Everything is gone
/// when the app closes.
///
/// Used where there is no SQLite file: the web preview (ADR-0005: web is a
/// development preview and must not claim to save) and widget tests. It
/// follows the same rules as the Drift store; the shared contract test
/// runs against both.
class MemoryWorkoutRepository implements WorkoutRepository {
  /// [days] is the store the day's boxes are kept in: finishing a session
  /// checks the Workout box there.
  MemoryWorkoutRepository(this._days);

  final DayRepository _days;
  final Map<String, WorkoutPlan> _plans = <String, WorkoutPlan>{};
  final List<WorkoutSession> _sessions = <WorkoutSession>[];
  final Map<(String, LocalDate), WeekOrder> _weekOrders =
      <(String, LocalDate), WeekOrder>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Completes when the change being made now is done. Null when no change
  /// is being made.
  Future<void>? _busy;

  /// Runs [change] when every change asked for before it is done.
  ///
  /// SQLite does one write transaction at a time, so in the Drift store a
  /// finish and an edit can never overlap: one is complete before the
  /// other starts. Finishing here waits for the day's store in the middle,
  /// so without this an edit, or a second finish, could slip in between
  /// its two halves. Taking turns gives this store the same rule.
  ///
  /// When nothing is being changed, [change] starts at once, with no wait
  /// on an earlier future. A widget test relies on that: it calls the
  /// store both under its fake clock and in real time, and a future made
  /// under one never completes for a caller waiting under the other.
  Future<T> _inTurn<T>(Future<T> Function() change) async {
    // Those waiting are woken in the order they came. The first takes its
    // turn before the next looks, so the next waits again, behind it.
    while (_busy != null) {
      await _busy;
    }
    final done = Completer<void>();
    _busy = done.future;
    try {
      return await change();
    } finally {
      _busy = null;
      done.complete();
    }
  }

  @override
  bool get durable => false;

  @override
  Stream<WorkoutPlan?> watchPlan(String ownerId) =>
      _watch(() => _plans[ownerId]);

  @override
  Future<WorkoutPlan?> readPlan(String ownerId) =>
      _inTurn(() async => _plans[ownerId]);

  @override
  Future<WorkoutPlan> ensurePlan(
    String ownerId,
    WorkoutPlan Function() create,
  ) => _inTurn(() async {
    final stored = _plans[ownerId];
    if (stored != null) return stored;
    final plan = create();
    _plans[ownerId] = plan;
    _changes.add(null);
    return plan;
  });

  @override
  Future<void> savePlan(String ownerId, WorkoutPlan plan) => _inTurn(() async {
    final stored = _plans[ownerId];
    _plans[ownerId] = plan;
    if (stored != null && stored != plan) {
      for (final key in _weekOrders.keys.toList()) {
        final (owner, monday) = key;
        if (owner != ownerId) continue;
        final started = <LocalDate>{
          for (final session in _sessions)
            if (session.ownerId == ownerId &&
                !session.isOwn &&
                mondayOf(session.day) == monday)
              session.day,
        };
        final left = _weekOrders[key]!.keptFor(started);
        if (left.isPlanned) {
          _weekOrders.remove(key);
        } else {
          _weekOrders[key] = left;
        }
      }
    }
    _changes.add(null);
  });

  /// What the store holds now that a week is worked out from.
  WeekSeen _seenNow(String ownerId, LocalDate monday) => WeekSeen(
    _plans[ownerId],
    _weekOrders[(ownerId, monday)],
    started: startedDays([
      for (var i = 0; i < 7; i++) _find(ownerId, monday.addDays(i)),
    ]),
  );

  @override
  Stream<WeekOrder?> watchWeekOrder(String ownerId, LocalDate monday) =>
      _watch(() => _weekOrders[(ownerId, monday)]);

  @override
  Future<bool> changeWeekOrder(
    String ownerId,
    LocalDate monday,
    WeekOrder? Function(WeekOrder? stored, Map<LocalDate, String> started)
    change, {
    required WeekSeen seen,
  }) => _inTurn(() async {
    if (_seenNow(ownerId, monday) != seen) return false;
    final changed = change(seen.order, seen.started);
    if (changed == null) return false;
    if (changed.isPlanned) {
      _weekOrders.remove((ownerId, monday));
    } else {
      _weekOrders[(ownerId, monday)] = changed;
    }
    _changes.add(null);
    return true;
  });

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) =>
      _watch(() => _find(ownerId, day));

  @override
  Future<WorkoutSession?> readSession(String ownerId, LocalDate day) =>
      _inTurn(() async => _find(ownerId, day));

  @override
  Stream<WorkoutSession?> watchOpenSession(
    String ownerId, {
    LocalDate? before,
    bool preferPlanned = false,
  }) => _watch(() {
    WorkoutSession? latest;
    for (final session in _sessions) {
      if (session.ownerId != ownerId || session.finished) continue;
      if (before != null && session.day.compareTo(before) >= 0) continue;
      if (preferPlanned && latest != null && session.isOwn != latest.isOwn) {
        if (!session.isOwn) latest = session;
      } else if (latest == null ||
          session.startedAtUtc.isAfter(latest.startedAtUtc)) {
        latest = session;
      }
    }
    return latest;
  });

  @override
  Future<WorkoutSession> startSession(NewSession session) async {
    final exercises = storableExercises(session.exercises);
    return _inTurn(() async {
      if (session.isOwn) {
        if (_byId(session.id) != null) {
          throw StateError('Duplicate workout id.');
        }
      } else {
        final existing = _find(session.ownerId, session.day);
        if (existing != null) return existing;
        if (_seenNow(session.ownerId, mondayOf(session.day)) != session.seen) {
          throw const WeekChanged();
        }
        if (_sessions.any(session.isHeldBy)) {
          throw StateError('Another day of the week holds this session.');
        }
      }
      final started = WorkoutSession(
        id: session.id,
        ownerId: session.ownerId,
        day: session.day,
        program: session.program,
        planDay: session.planDay,
        planWeek: session.planWeek,
        title: session.title,
        sessionType: session.sessionType,
        minutes: session.minutes,
        startedAtUtc: session.startedAt.toUtc(),
        startUtcOffset: session.startedAt.timeZoneOffset,
        finishEventId: session.finishEventId,
        superset: List<int>.unmodifiable(session.superset),
        // What a session starts with is the plan's, whatever the caller says.
        exercises: List<SessionExercise>.unmodifiable(<SessionExercise>[
          for (final exercise in exercises)
            _copyExercise(
              exercise,
              restBaseSeconds: exercise.restBaseSeconds,
              restEndsAtUtc: exercise.restEndsAtUtc,
              restPausedSeconds: exercise.restPausedSeconds,
              added: false,
            ),
        ]),
      );
      _sessions.add(started);
      _changes.add(null);
      return started;
    });
  }

  @override
  Future<void> setReps(String setId, int? reps) => _inTurn(
    () async => _changeSet(
      setId,
      (set) => SessionSet(
        id: set.id,
        kind: set.kind,
        position: set.position,
        target: set.target,
        reps: reps,
        weightLb: set.weightLb,
        ticked: set.ticked,
      ),
    ),
  );

  @override
  Future<void> setWeight(String setId, double? weightLb) => _inTurn(
    () async => _changeSet(
      setId,
      (set) => SessionSet(
        id: set.id,
        kind: set.kind,
        position: set.position,
        target: set.target,
        reps: set.reps,
        weightLb: weightLb,
        ticked: set.ticked,
      ),
    ),
  );

  @override
  Future<void> setTicked(String setId, {required bool ticked}) => _inTurn(
    () async => _changeSet(
      setId,
      (set) => SessionSet(
        id: set.id,
        kind: set.kind,
        position: set.position,
        target: set.target,
        reps: set.reps,
        weightLb: set.weightLb,
        ticked: ticked,
      ),
    ),
  );

  @override
  Future<bool> addSet(
    String exerciseId, {
    required String setId,
    bool warmUp = false,
  }) => _inTurn(() async {
    // An id is a set's only key: one already in use is not used again.
    final taken = _sessions.any(
      (s) => s.exercises.any((e) => e.sets.any((set) => set.id == setId)),
    );
    if (taken) return false;
    for (var i = 0; i < _sessions.length; i++) {
      final session = _sessions[i];
      // A finished session is locked.
      if (session.finished) continue;
      final found = session.exercises.where((e) => e.id == exerciseId);
      if (found.isEmpty) continue;
      final exercise = found.first;
      if (warmUp ? !exercise.canAddWarmUpSet : !exercise.canAddSet) {
        return false;
      }
      final working = exercise.workingSets;
      final warm = exercise.warmUpSets;
      final row = SessionSet(
        id: setId,
        kind: warmUp ? SetKind.warmUp : SetKind.working,
        position: warmUp ? warm.length : working.length,
        target: warmUp ? working.first.target : working.last.target,
      );
      _replaceSets(i, exerciseId, <SessionSet>[
        ...warm,
        if (warmUp) row,
        ...working,
        if (!warmUp) row,
      ]);
      return true;
    }
    return false;
  });

  @override
  Future<bool> removeSet(String setId) => _inTurn(() async {
    for (var i = 0; i < _sessions.length; i++) {
      final session = _sessions[i];
      // A finished session is locked.
      if (session.finished) continue;
      for (final exercise in session.exercises) {
        final found = exercise.sets.where((s) => s.id == setId);
        if (found.isEmpty) continue;
        final set = found.first;
        if (!exercise.canRemove(set)) return false;
        _replaceSets(i, exercise.id, <SessionSet>[
          for (final other in exercise.sets)
            if (other.id != setId)
              // The rows after it move up.
              other.kind == set.kind && other.position > set.position
                  ? SessionSet(
                      id: other.id,
                      kind: other.kind,
                      position: other.position - 1,
                      target: other.target,
                      reps: other.reps,
                      weightLb: other.weightLb,
                      ticked: other.ticked,
                    )
                  : other,
        ]);
        return true;
      }
    }
    return false;
  });

  @override
  Future<bool> addExercise(
    String sessionId,
    SessionExercise exercise, {
    required String ownerId,
  }) => _inTurn(() async {
    final index = _sessions.indexWhere(
      (s) => s.id == sessionId && s.ownerId == ownerId,
    );
    // A finished session is locked.
    if (index < 0 || _sessions[index].finished) return false;
    final session = _sessions[index];
    if (exercise.movementId.startsWith('own:') &&
        (session.sessionType != ownWorkoutType ||
            exercise.name.isEmpty ||
            exercise.name.runes.length > ownNameLimit ||
            exercise.name != cleanWorkoutName(exercise.name) ||
            exercise.movementId != privateMovementId(exercise.name))) {
      return false;
    }
    if (exercise.warmUpSets.isNotEmpty ||
        exercise.sets.isEmpty ||
        exercise.sets.length > maxSets) {
      return false;
    }
    if (session.exercises.any((e) => e.movementId == exercise.movementId)) {
      return false;
    }
    // An id is the only key of an exercise, and of a set.
    final setIds = <String>{for (final set in exercise.sets) set.id};
    final taken =
        setIds.length != exercise.sets.length ||
        _sessions.any(
          (s) => s.exercises.any(
            (e) =>
                e.id == exercise.id ||
                e.sets.any((set) => setIds.contains(set.id)),
          ),
        );
    if (taken) return false;
    var position = 0;
    for (final other in session.exercises) {
      if (other.position >= position) position = other.position + 1;
    }
    _sessions[index] = _withExercises(session, <SessionExercise>[
      ...session.exercises,
      SessionExercise(
        id: exercise.id,
        position: position,
        movementId: exercise.movementId,
        name: exercise.name,
        prescription: exercise.prescription,
        measure: exercise.measure,
        weightMode: exercise.weightMode,
        restBaseSeconds: exercise.restBaseSeconds,
        sets: List<SessionSet>.unmodifiable(<SessionSet>[
          for (var i = 0; i < exercise.sets.length; i++)
            SessionSet(
              id: exercise.sets[i].id,
              position: i,
              target: exercise.sets[i].target,
            ),
        ]),
        added: true,
      ),
    ]);
    _changes.add(null);
    return true;
  });

  @override
  Future<bool> removeExercise(String exerciseId) => _inTurn(() async {
    for (var i = 0; i < _sessions.length; i++) {
      final session = _sessions[i];
      // A finished session is locked.
      if (session.finished) continue;
      final found = session.exercises.where((e) => e.id == exerciseId);
      if (found.isEmpty) continue;
      if (!found.first.canBeRemoved) return false;
      _sessions[i] = _withExercises(session, <SessionExercise>[
        for (final exercise in session.exercises)
          if (exercise.id != exerciseId) exercise,
      ], superset: supersetAfterRemoval(session, exerciseId));
      _changes.add(null);
      return true;
    }
    return false;
  });

  @override
  Future<bool> swapExercise(
    String exerciseId,
    SwapLift lift, {
    required String Function() newId,
  }) => _inTurn(() async {
    for (var i = 0; i < _sessions.length; i++) {
      final session = _sessions[i];
      // A finished session is locked.
      if (session.finished) continue;
      final found = session.exercises.where((e) => e.id == exerciseId);
      if (found.isEmpty) continue;
      if (!found.first.canSwap ||
          !canKeepPrescription(found.first.measure, lift.movementId) ||
          session.exercises.any(
            (e) => e.id != exerciseId && e.movementId == lift.movementId,
          )) {
        return false;
      }
      _sessions[i] = _withExercises(session, <SessionExercise>[
        for (final exercise in session.exercises)
          exercise.id == exerciseId
              ? SessionExercise(
                  id: exercise.id,
                  position: exercise.position,
                  added: exercise.added,
                  movementId: lift.movementId,
                  name: lift.name,
                  prescription: exercise.prescription,
                  measure: exercise.measure,
                  weightMode: lift.weightMode,
                  restBaseSeconds: exercise.restBaseSeconds,
                  restEndsAtUtc: exercise.restEndsAtUtc,
                  restPausedSeconds: exercise.restPausedSeconds,
                  sets: List<SessionSet>.unmodifiable(<SessionSet>[
                    for (final set in exercise.sets)
                      SessionSet(
                        id: newId(),
                        kind: set.kind,
                        position: set.position,
                        target: set.target,
                      ),
                  ]),
                )
              : exercise,
      ]);
      _changes.add(null);
      return true;
    }
    return false;
  });

  /// Gives one exercise of the session at [index] the rows [sets].
  void _replaceSets(int index, String exerciseId, List<SessionSet> sets) {
    final session = _sessions[index];
    _sessions[index] = _withExercises(session, <SessionExercise>[
      for (final exercise in session.exercises)
        exercise.id == exerciseId
            ? _copyExercise(
                exercise,
                restBaseSeconds: exercise.restBaseSeconds,
                restEndsAtUtc: exercise.restEndsAtUtc,
                restPausedSeconds: exercise.restPausedSeconds,
                sets: sets,
              )
            : exercise,
    ]);
    _changes.add(null);
  }

  @override
  Future<bool> reorderExercises(String sessionId, List<String> exerciseIds) =>
      _inTurn(() async {
        final index = _sessions.indexWhere((s) => s.id == sessionId);
        if (index < 0) return false;
        final session = _sessions[index];
        // A finished session is locked.
        if (session.finished || !isExerciseOrder(session, exerciseIds)) {
          return false;
        }
        _sessions[index] = sessionInOrder(session, exerciseIds);
        _changes.add(null);
        return true;
      });

  @override
  Future<void> setRest(
    String exerciseId, {
    required int baseSeconds,
    DateTime? endsAtUtc,
    int? pausedSeconds,
  }) => _inTurn(() async {
    for (var i = 0; i < _sessions.length; i++) {
      final session = _sessions[i];
      // A finished session is locked.
      if (session.finished) continue;
      if (!session.exercises.any((e) => e.id == exerciseId)) continue;
      _sessions[i] = _withExercises(session, <SessionExercise>[
        for (final exercise in session.exercises)
          exercise.id == exerciseId
              ? _copyExercise(
                  exercise,
                  restBaseSeconds: baseSeconds,
                  restEndsAtUtc: endsAtUtc?.toUtc(),
                  restPausedSeconds: pausedSeconds,
                )
              : exercise,
      ]);
      _changes.add(null);
      return;
    }
  });

  @override
  Future<Map<String, DateTime>> restEnds(String ownerId) async =>
      <String, DateTime>{
        for (final session in _sessions)
          if (session.ownerId == ownerId && !session.finished)
            for (final exercise in session.exercises)
              if (exercise.restEndsAtUtc != null)
                exercise.id: exercise.restEndsAtUtc!,
      };

  @override
  Future<FinishOutcome> finishSession(
    String sessionId,
    DateTime now, {
    bool restDay = false,
  }) => _inTurn(() async {
    final index = _sessions.indexWhere((s) => s.id == sessionId);
    if (index < 0) {
      throw StateError('There is no workout session with this id.');
    }
    final session = _sessions[index];
    if (session.finished) return FinishOutcome.alreadyFinished;

    // The completion first: if it cannot be stored, the session stays
    // unfinished, as the Drift store's transaction leaves it. Nothing
    // else can change the session while this waits: every change
    // takes its turn in the queue.
    // A second workout of the day is finished too: its own event is
    // stored although the box is checked already, or it could never be
    // sent.
    if (!restDay && !session.isOwn) {
      final stored = await _days.record(
        CompletionEvent(
          id: session.finishEventId,
          ownerId: session.ownerId,
          day: session.day,
          item: DayItems.workout,
          done: true,
          tappedAtUtc: now.toUtc(),
          utcOffset: now.timeZoneOffset,
        ),
        alsoInState: true,
      );
      if (stored != RecordOutcome.applied) {
        throw StateError('The finish event could not be stored: $stored.');
      }
    }
    _sessions[index] = WorkoutSession(
      id: session.id,
      ownerId: session.ownerId,
      day: session.day,
      program: session.program,
      planDay: session.planDay,
      planWeek: session.planWeek,
      title: session.title,
      sessionType: session.sessionType,
      minutes: session.minutes,
      startedAtUtc: session.startedAtUtc,
      startUtcOffset: session.startUtcOffset,
      finishedAtUtc: now.toUtc(),
      finishUtcOffset: now.timeZoneOffset,
      finishEventId: session.finishEventId,
      superset: List<int>.unmodifiable(session.superset),
      // Into the workout outbox, with the finish.
      sendState: session.isOwn ? null : SendState.pending,
      exercises: List<SessionExercise>.unmodifiable(<SessionExercise>[
        // A rest timer left running stops with the workout.
        for (final exercise in session.exercises)
          _copyExercise(
            exercise,
            restBaseSeconds: exercise.restBaseSeconds,
            restEndsAtUtc: null,
            restPausedSeconds: null,
          ),
      ]),
    );
    _changes.add(null);
    return FinishOutcome.finished;
  });

  @override
  Future<DiscardOutcome> discardSession(
    String sessionId, {
    required String ownerId,
    required WeekSeen? seen,
  }) => _inTurn(() async {
    final index = _sessions.indexWhere(
      (s) => s.id == sessionId && s.ownerId == ownerId,
    );
    if (index < 0) return DiscardOutcome.gone;
    final session = _sessions[index];
    // A finished session is locked: it is never deleted.
    if (session.finished) return DiscardOutcome.finished;
    if (!session.isOwn &&
        _seenNow(session.ownerId, mondayOf(session.day)) != seen) {
      return DiscardOutcome.weekChanged;
    }
    // Its exercises and sets are part of it, and go with it.
    _sessions.removeAt(index);
    _changes.add(null);
    return DiscardOutcome.discarded;
  });

  @override
  Future<Map<String, LastTime>> lastTimes(
    String ownerId, {
    required LocalDate before,
    required Iterable<String> movementIds,
  }) async {
    final wanted = movementIds.toSet();
    final earlier =
        _sessions
            .where((s) => s.ownerId == ownerId && s.day.compareTo(before) < 0)
            .toList()
          // Match Drift's descending finish time, with nulls last.
          ..sort((a, b) {
            final byDay = b.day.compareTo(a.day);
            if (byDay != 0) return byDay;
            final aEnd = a.finishedAtUtc;
            final bEnd = b.finishedAtUtc;
            if (aEnd == null && bEnd != null) return 1;
            if (aEnd != null && bEnd == null) return -1;
            if (aEnd != null && bEnd != null) {
              final byFinish = bEnd.compareTo(aEnd);
              if (byFinish != 0) return byFinish;
            }
            final byStart = b.startedAtUtc.compareTo(a.startedAtUtc);
            return byStart != 0 ? byStart : a.id.compareTo(b.id);
          });
    final found = <String, LastTime>{};
    for (final session in earlier) {
      final onThisDay = <String, List<LastSet>>{};
      final names = <String, String>{};
      for (final exercise in session.exercises) {
        if (!wanted.contains(exercise.movementId)) continue;
        if (found.containsKey(exercise.movementId)) continue;
        final done = exercise.lastSets;
        if (done.isEmpty) continue;
        names.putIfAbsent(exercise.movementId, () => exercise.name);
        onThisDay
            .putIfAbsent(exercise.movementId, () => <LastSet>[])
            .addAll(done);
      }
      for (final entry in onThisDay.entries) {
        found[entry.key] = LastTime(
          day: session.day,
          name: names[entry.key]!,
          sets: List<LastSet>.unmodifiable(entry.value),
        );
      }
    }
    return found;
  }

  /// The workout a day shows: the one in progress, the one started last
  /// if more than one is; or else the one finished last.
  WorkoutSession? _find(String ownerId, LocalDate day) =>
      shownWorkout(_on(ownerId, day));

  /// Every workout of [day], in the order they were started.
  List<WorkoutSession> _on(String ownerId, LocalDate day) =>
      <WorkoutSession>[
        for (final session in _sessions)
          if (session.ownerId == ownerId && session.day == day) session,
      ]..sort((a, b) {
        final byStart = a.startedAtUtc.compareTo(b.startedAtUtc);
        return byStart != 0 ? byStart : b.id.compareTo(a.id);
      });

  WorkoutSession? _byId(String sessionId) {
    for (final session in _sessions) {
      if (session.id == sessionId) return session;
    }
    return null;
  }

  @override
  Stream<List<WorkoutSession>> watchSessionsOn(String ownerId, LocalDate day) =>
      _watch(() => _on(ownerId, day));

  @override
  Stream<List<WorkoutSummary>> watchPersonalWorkouts(
    String ownerId,
    LocalDate today,
  ) => _watch(() {
    final personal =
        [
          for (final session in _sessions)
            if (session.ownerId == ownerId &&
                session.isOwn &&
                (session.day == today || !session.finished))
              session,
        ]..sort((a, b) {
          final byDay = a.day.compareTo(b.day);
          return byDay != 0 ? byDay : a.startedAtUtc.compareTo(b.startedAtUtc);
        });
    return personal.map((session) => session.summary).toList();
  });

  @override
  Stream<List<WorkoutSummary>> watchSummariesAfter(
    String ownerId,
    LocalDate day,
  ) => _watch(
    () =>
        (<WorkoutSession>[
              for (final session in _sessions)
                if (session.ownerId == ownerId &&
                    session.day.compareTo(day) > 0)
                  session,
            ]..sort((a, b) {
              final byDay = a.day.compareTo(b.day);
              return byDay != 0
                  ? byDay
                  : a.startedAtUtc.compareTo(b.startedAtUtc);
            }))
            .map((s) => s.summary)
            .toList(),
  );

  @override
  Stream<List<WorkoutSummary>> watchSummariesBefore(
    String ownerId,
    LocalDate day,
  ) => _watch(
    () =>
        (<WorkoutSession>[
              for (final session in _sessions)
                if (session.ownerId == ownerId &&
                    session.day.compareTo(day) < 0)
                  session,
            ]..sort((a, b) {
              final byDay = a.day.compareTo(b.day);
              return byDay != 0
                  ? byDay
                  : a.startedAtUtc.compareTo(b.startedAtUtc);
            }))
            .map((s) => s.summary)
            .toList(),
  );

  @override
  Stream<WorkoutSession?> watchSessionById(String sessionId) =>
      _watch(() => _byId(sessionId));

  @override
  Future<WorkoutSession?> readSessionById(String sessionId) =>
      _inTurn(() async => _byId(sessionId));

  @override
  Future<void> storeOtherWorkout(WorkoutSession session) => _inTurn(() async {
    if (_byId(session.id) != null) return;
    // An exercise id already held, or a set id already held, is refused,
    // also twice within this workout, as SQLite's keys refuse it in the
    // Drift store: an edit by that id must reach one row. Exercises and
    // sets are two tables there, so an exercise may share an id with a set.
    final exerciseIds = <String>{
      for (final s in _sessions)
        for (final e in s.exercises) e.id,
    };
    final setIds = <String>{
      for (final s in _sessions)
        for (final e in s.exercises)
          for (final x in e.sets) x.id,
    };
    for (final e in session.exercises) {
      if (!exerciseIds.add(e.id)) {
        throw StateError('An exercise with the id ${e.id} is held.');
      }
      for (final x in e.sets) {
        if (!setIds.add(x.id)) {
          throw StateError('A set with the id ${x.id} is held.');
        }
      }
    }
    _sessions.add(
      WorkoutSession(
        id: session.id,
        ownerId: session.ownerId,
        day: session.day,
        program: session.program,
        planDay: session.planDay,
        planWeek: session.planWeek,
        title: session.title,
        sessionType: session.sessionType,
        minutes: session.minutes,
        startedAtUtc: session.startedAtUtc,
        startUtcOffset: session.startUtcOffset,
        finishedAtUtc: session.finishedAtUtc,
        finishUtcOffset: session.finishUtcOffset,
        finishEventId: session.finishEventId,
        superset: List<int>.unmodifiable(session.superset),
        exercises: List<SessionExercise>.unmodifiable(session.exercises),
        sendState: session.finished && !session.isOwn
            ? (session.sendState ?? SendState.pending)
            : null,
        refusalReason: session.finished ? session.refusalReason : null,
      ),
    );
    _changes.add(null);
  });

  void _changeSet(String setId, SessionSet Function(SessionSet) change) {
    for (var i = 0; i < _sessions.length; i++) {
      final session = _sessions[i];
      // A finished session is locked.
      if (session.finished) continue;
      final holds = session.exercises.any(
        (e) => e.sets.any((s) => s.id == setId),
      );
      if (!holds) continue;
      _sessions[i] = _withExercises(session, <SessionExercise>[
        for (final exercise in session.exercises)
          _copyExercise(
            exercise,
            restBaseSeconds: exercise.restBaseSeconds,
            restEndsAtUtc: exercise.restEndsAtUtc,
            restPausedSeconds: exercise.restPausedSeconds,
            sets: <SessionSet>[
              for (final set in exercise.sets)
                set.id == setId ? change(set) : set,
            ],
          ),
      ]);
      _changes.add(null);
      return;
    }
  }

  static WorkoutSession _withExercises(
    WorkoutSession session,
    List<SessionExercise> exercises, {
    List<int>? superset,
  }) => WorkoutSession(
    id: session.id,
    ownerId: session.ownerId,
    day: session.day,
    program: session.program,
    planDay: session.planDay,
    planWeek: session.planWeek,
    title: session.title,
    sessionType: session.sessionType,
    minutes: session.minutes,
    startedAtUtc: session.startedAtUtc,
    startUtcOffset: session.startUtcOffset,
    finishedAtUtc: session.finishedAtUtc,
    finishUtcOffset: session.finishUtcOffset,
    finishEventId: session.finishEventId,
    superset: List<int>.unmodifiable(superset ?? session.superset),
    exercises: List<SessionExercise>.unmodifiable(exercises),
    sendState: session.sendState,
  );

  static SessionExercise _copyExercise(
    SessionExercise exercise, {
    required int restBaseSeconds,
    required DateTime? restEndsAtUtc,
    required int? restPausedSeconds,
    List<SessionSet>? sets,
    bool? added,
  }) => SessionExercise(
    id: exercise.id,
    position: exercise.position,
    movementId: exercise.movementId,
    name: exercise.name,
    prescription: exercise.prescription,
    measure: exercise.measure,
    weightMode: exercise.weightMode,
    restBaseSeconds: restBaseSeconds,
    restEndsAtUtc: restEndsAtUtc,
    restPausedSeconds: restPausedSeconds,
    sets: List<SessionSet>.unmodifiable(sets ?? exercise.sets),
    added: added ?? exercise.added,
  );

  /// The current value at once, then again after every change.
  Stream<T> _watch<T>(T Function() read) {
    return Stream<T>.multi((controller) {
      controller.add(read());
      final changes = _changes.stream.listen((_) => controller.add(read()));
      controller.onCancel = changes.cancel;
    });
  }
}
