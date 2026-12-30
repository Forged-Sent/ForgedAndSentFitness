import '../../../core/local_date.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';
import '../domain/workout_swap.dart';

/// The boundary between the workout screens and wherever the member's plan
/// and sessions are kept.
///
/// Plain Dart. The app uses the Drift implementation on a phone and the
/// in-memory one in the web preview and in widget tests. Nothing here, and
/// nothing behind it, talks to Firebase.
abstract interface class WorkoutRepository {
  /// Whether what is recorded survives closing the app. False only for the
  /// in-memory store, and the screens say so.
  bool get durable;

  /// The owner's plan: the current value at once, then again after every
  /// change. Null until he has one.
  Stream<WorkoutPlan?> watchPlan(String ownerId);

  /// The owner's plan. If he has none yet, [create] makes one and it is
  /// stored; a plan that already exists is never replaced.
  Future<WorkoutPlan> ensurePlan(String ownerId, WorkoutPlan Function() create);

  /// Replaces the owner's plan. Sessions already started are not touched:
  /// each carries its own copy of what it was started with.
  Future<void> savePlan(String ownerId, WorkoutPlan plan);

  /// The session the owner started on [day], with its exercises and sets:
  /// the current value at once, then again after every change. Null if he
  /// started none that day.
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day);

  /// The session the owner started on [day] as it is stored at this
  /// moment, or null: one read.
  ///
  /// For a check that has to see every change already stored. Whoever
  /// listens to [watchSession] hears of a change a moment after it is
  /// stored, so what he last heard can be a change behind.
  Future<WorkoutSession?> readSession(String ownerId, LocalDate day);

  /// The owner's most recently started session that is not finished, or
  /// null. This is how a workout begun before midnight is found again the
  /// next day.
  ///
  /// With [before], only sessions of a day earlier than that day count.
  /// Train asks for the one before today, so that starting today's
  /// workout does not hide an earlier one that was never finished.
  Stream<WorkoutSession?> watchOpenSession(String ownerId, {LocalDate? before});

  /// Stores [session] with every exercise and set, in one transaction.
  ///
  /// One session per owner per day: if the owner already has a session on
  /// that day, nothing is stored and the existing session is returned, so a
  /// double tap on Amen starts one workout.
  Future<WorkoutSession> startSession(NewSession session);

  /// Sets what was entered for one set. Null clears a value.
  Future<void> setReps(String setId, int? reps);
  Future<void> setWeight(String setId, double? weightLb);
  Future<void> setTicked(String setId, {required bool ticked});

  /// Adds one set to the end of an exercise's rows, with the id [setId]
  /// and the same target as the set before it. True if it was added.
  ///
  /// Nothing is added, and the answer is false, when the exercise already
  /// has [maxSets] rows, when it is only marked done, when its session is
  /// finished or does not exist, or when a set already has the id [setId]:
  /// an add asked for twice adds one row.
  Future<bool> addSet(String exerciseId, {required String setId});

  /// Removes a set he added during the workout, and moves the rows after
  /// it up by one. True if it was removed.
  ///
  /// Nothing is removed, and the answer is false, unless all of this is
  /// so, as the store holds it at that moment: the row is one he added
  /// (it stands after the rows the plan asked for), nothing is entered in
  /// it, and its session is not finished.
  Future<bool> removeSet(String setId);

  /// Puts another movement in an exercise's place, for this session only:
  /// its id, its name and whether a set of it needs a weight. The exercise
  /// keeps its place, its prescription, its sets' targets and its rest
  /// timer, and the plan is not touched. True if it was swapped.
  ///
  /// Its empty rows get new ids, from [newId]. So a change to one of the old
  /// lift's rows that is still on its way when the swap is made finds no row,
  /// and is never stored for the new lift.
  ///
  /// Nothing is swapped, and the answer is false, when anything is entered
  /// in one of the exercise's sets, as the store holds them at that moment:
  /// what he logged stays with the lift he did it on. Nor when another
  /// exercise of the session is that movement already, or when the session
  /// is finished or does not exist.
  Future<bool> swapExercise(
    String exerciseId,
    SwapLift lift, {
    required String Function() newId,
  });

  /// Puts the exercises of the session [sessionId] in the order
  /// [exerciseIds]: the first id stands first, and so on. True if the new
  /// order is stored.
  ///
  /// Nothing changes, and the answer is false, unless all of this is so,
  /// as the store holds it at that moment: the session exists and is not
  /// finished, and [exerciseIds] is an order `isExerciseOrder` accepts:
  /// each of its exercises once and nothing else, with the two lifts of
  /// its superset next to each other in their own order. Each exercise's
  /// position becomes its new place, and the session's superset mark the
  /// places its lifts then stand at, in one transaction.
  ///
  /// Nothing else changes: not a set, not a rest timer, not the plan. A new
  /// order holds for this session only (record
  /// `2026-12-05-reorder-exercises`, choice A), and "last time" is found by
  /// the movement, so it does not change either.
  Future<bool> reorderExercises(String sessionId, List<String> exerciseIds);

  /// Stores an exercise's rest timer: its full length, and either the
  /// instant it reaches zero (running), the seconds left (paused), or
  /// neither (waiting at its full length).
  Future<void> setRest(
    String exerciseId, {
    required int baseSeconds,
    DateTime? endsAtUtc,
    int? pausedSeconds,
  });

  /// The rest timers of the owner's unfinished sessions that were started
  /// and have neither been paused nor put back: for each, the exercise's id
  /// and the instant, in UTC, at which it reaches zero. A timer that has
  /// run out is here too, with an instant in the past, until it is started
  /// again, put back, or its workout is finished.
  ///
  /// One read. This is what the rest timer's alert is kept in line with:
  /// the same stored instants the timer on the page counts down to.
  Future<Map<String, DateTime>> restEnds(String ownerId);

  /// Finishes the session at [now], the phone's local time, and checks the
  /// Workout box of the day the session was started on, in one
  /// transaction.
  ///
  /// Finishing a session that is already finished changes nothing: the
  /// finish time stays, and no second completion is recorded.
  Future<FinishOutcome> finishSession(String sessionId, DateTime now);

  /// Deletes a session that is not finished, with every exercise and set
  /// of it, in one transaction. True if it was deleted. This is "Discard"
  /// on Train's "Workout in progress" card (decision
  /// 2026-12-05-workout-never-finished, choice A).
  ///
  /// Nothing is deleted, and the answer is false, when the session is
  /// finished or does not exist: a finished workout is locked, and its
  /// Workout box stays checked. No box changes: a session in progress has
  /// checked none.
  Future<bool> discardSession(String sessionId);

  /// For each of [movementIds], what the owner logged the last time he did
  /// that movement on a day before [before]. Matched by movement id, never
  /// by where the exercise stood in the plan. Each set keeps the position
  /// it was logged in, so a set left empty leaves a gap and does not move
  /// the later sets up. A movement with nothing logged has no entry.
  Future<Map<String, LastTime>> lastTimes(
    String ownerId, {
    required LocalDate before,
    required Iterable<String> movementIds,
  });
}
