import '../../../core/local_date.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';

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

  /// Replaces the owner's plan with one he set. Sessions already started
  /// are not touched: each carries its own copy of what it was started
  /// with. In the Drift store the plan is no longer marked as made by the
  /// app, its send state is pending, and it gets a new change id, in the
  /// same transaction (W3; nothing is sent yet).
  Future<void> savePlan(String ownerId, WorkoutPlan plan);

  /// The workout of [day] the phone shows for that day, with its exercises
  /// and sets: the current value at once, then again after every change.
  /// Null if the day has none. A day can hold more than one (W1: one
  /// downloaded from his other phone, or moved after "Are these yours?"):
  /// then it is the one in progress, the one started last if more than one
  /// is, or else the one finished last (S4a slice 4).
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day);

  /// Every workout of [day], in the order they were started.
  Stream<List<WorkoutSession>> watchSessionsOn(String ownerId, LocalDate day);

  /// A summary of every workout of [ownerId] on a day before [day], with
  /// no exercise or set, oldest day first and,
  /// within a day, in the order they were started. Train lists them under
  /// "Earlier days" (F39, the maintainer's decision D12).
  Stream<List<WorkoutSummary>> watchSummariesBefore(
    String ownerId,
    LocalDate day,
  );

  /// Every workout of [ownerId] on a day after [day], in the same order.
  /// Only a phone whose clock is ahead can make one; Train lists them under
  /// "Later days" (D12).
  Stream<List<WorkoutSummary>> watchSummariesAfter(
    String ownerId,
    LocalDate day,
  );

  /// The workout with this id: the current value at once, then again after
  /// every change. Null if there is none.
  Stream<WorkoutSession?> watchSessionById(String sessionId);

  /// The workout with this id as it is stored at this moment, or null.
  Future<WorkoutSession?> readSessionById(String sessionId);

  /// Stores [session], finished or in progress, with every exercise and
  /// set as it holds them, in one transaction, also on a day that already
  /// has a workout: one from his other phone, or moved from the signed-out
  /// profile (slices 5 and 8 call it; nothing does yet but the tests). A
  /// finished one keeps the [WorkoutSession.sendState] it carries, or is
  /// pending. An id already stored stores nothing.
  Future<void> storeOtherWorkout(WorkoutSession session);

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
  /// One start per owner per day: if the owner already has a workout on
  /// that day, nothing is stored and the one shown for that day is
  /// returned, so a double tap on Amen starts one workout. The check and
  /// the insert are one transaction; no key of the database keeps it since
  /// schema version 6 (S4a slice 4).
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
  /// finish time stays, and no second completion is recorded. Fails, and
  /// leaves the session in progress, if its completion cannot be stored.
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
