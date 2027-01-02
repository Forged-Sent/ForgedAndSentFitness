import '../../../core/local_date.dart';
import '../domain/prescription.dart' show maxSets;
import '../domain/week_order.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';
import '../domain/workout_swap.dart';

/// Thrown by [WorkoutRepository.startSession] where the week is not the one
/// the workout was taken from ([NewSession.seen]). Nothing is started.
class WeekChanged implements Exception {
  const WeekChanged();
}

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

  /// The owner's plan as it is stored at this moment, or null if he has
  /// none: one read, which never makes one. For a check that has to see
  /// the plan as it is now, such as whether a finished workout checks the
  /// day's box.
  Future<WorkoutPlan?> readPlan(String ownerId);

  /// The owner's plan. If he has none yet, [create] makes one and it is
  /// stored; a plan that already exists is never replaced.
  Future<WorkoutPlan> ensurePlan(String ownerId, WorkoutPlan Function() create);

  /// Replaces the owner's plan. Sessions already started are not touched:
  /// each carries its own copy of what it was started with.
  ///
  /// If the plan differs from the one stored, his trades of days not yet
  /// started are cleared with it, in every week and in the same step, for
  /// good: the old plan put back does not bring them back. A day with a
  /// workout on it, started or finished, keeps the session it shows, and
  /// so the trade that gave it.
  /// This also marks a member edit pending with a fresh change ID.
  Future<void> savePlan(String ownerId, WorkoutPlan plan);

  /// The order he gave the days of the week that starts on [monday], or
  /// null while he has traded none: the current value at once, then again
  /// after every change. What cannot be read as an order counts as none.
  Stream<WeekOrder?> watchWeekOrder(String ownerId, LocalDate monday);

  /// Changes the order of the days of the week that starts on [monday].
  ///
  /// [change] is given the stored order and the days of that week on which
  /// the owner has started or finished a workout, each with the workout's
  /// id, as the store holds them at that moment, and answers with the new
  /// order. If it answers null nothing is stored, and this returns false. The look and the change are
  /// one step: no workout can be started in between.
  ///
  /// Nothing is stored, [change] is not asked and the answer is false unless
  /// the store still holds [seen], the plan, order and workouts the change
  /// was made from ([WeekSeen]).
  Future<bool> changeWeekOrder(
    String ownerId,
    LocalDate monday,
    WeekOrder? Function(WeekOrder? stored, Map<LocalDate, String> started)
    change, {
    required WeekSeen seen,
  });

  /// Own workouts are opened separately by id and never take a plan slot.
  /// The workout of [day] the phone shows for that day, with its exercises
  /// and sets: the current value at once, then again after every change.
  /// Null if the day has none. A day can hold more than one (W1: one
  /// downloaded from his other phone, or moved after "Are these yours?"):
  /// then it is the one in progress, the one started last if more than one
  /// is, or else the one finished last (S4a slice 4).
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day);

  /// Every workout of [day], in the order they were started.
  Stream<List<WorkoutSession>> watchSessionsOn(String ownerId, LocalDate day);

  /// The owner's personal workouts of [today] and any still in progress
  /// on other dates, ordered by day and then by when they were started.
  Stream<List<WorkoutSummary>> watchPersonalWorkouts(
    String ownerId,
    LocalDate today,
  );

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
  /// With [preferPlanned], the most recent open personal workout is used
  /// only when there is no eligible planned workout.
  Stream<WorkoutSession?> watchOpenSession(
    String ownerId, {
    LocalDate? before,
    bool preferPlanned = false,
  });

  /// Stores [session] with every exercise and set, in one transaction.
  ///
  /// Own workouts are independent. For the plan, one start per owner
  /// per day: if the owner already has a planned workout on
  /// that day, nothing is stored and the one shown for that day is
  /// returned, so a double tap on Amen starts one workout. The check and
  /// the insert are one transaction; no key of the database keeps it since
  /// schema version 6 (S4a slice 4).
  ///
  /// Refused with a [StateError] if the store holds another plan or order
  /// of the week than [NewSession.seen], or a workout with the same session
  /// of the plan on another day of the week ([NewSession.isHeldBy]).
  Future<WorkoutSession> startSession(NewSession session);

  /// Sets what was entered for one set. Null clears a value.
  Future<void> setReps(String setId, int? reps);
  Future<void> setWeight(String setId, double? weightLb);
  Future<void> setTicked(String setId, {required bool ticked});

  /// Append a warm-up above the working sets or append a working set.
  /// Each kind has its own limit and numbering. Requires a fresh id and
  /// an open, non-tick exercise. Returns false when no row was added.
  Future<bool> addSet(
    String exerciseId, {
    required String setId,
    bool warmUp = false,
  });

  /// Removes a set he added during the workout, and moves the rows after
  /// it up by one. True if it was removed.
  ///
  /// Nothing is removed, and the answer is false, unless all of this is
  /// so, as the store holds it at that moment: the row is one he added
  /// (it stands after the rows the plan asked for), nothing is entered in
  /// it, and its session is not finished.
  Future<bool> removeSet(String setId);

  /// Adds [exercise] after the last exercise of the session [sessionId],
  /// marked as one he added. True if it was added.
  ///
  /// The store gives it its place: [SessionExercise.position] is not read.
  /// Its sets start empty and its rest timer at its full length.
  ///
  /// Nothing is added, and the answer is false, when the session is
  /// missing, finished or belongs to someone other than [ownerId],
  /// when it already has an exercise of the
  /// same movement (so a double tap adds one, and "last time" never has two
  /// to choose from), when the exercise has no sets or more than
  /// [maxSets], or when the id of the exercise or of one of its sets is
  /// already in use.
  Future<bool> addExercise(
    String sessionId,
    SessionExercise exercise, {
    required String ownerId,
  });

  /// Removes an exercise he added, with its sets and its rest timer. True
  /// if it was removed.
  ///
  /// Nothing is removed, and the answer is false, unless all of this is
  /// so, as the store holds it at that moment: he added the exercise,
  /// nothing is entered in any of its sets, and its session is not
  /// finished. The other exercises keep their places.
  Future<bool> removeExercise(String exerciseId);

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
  /// Own workouts stay local, with no completion event or outbox entry.
  /// With [restDay], his plan gives that day to rest, and the box is left
  /// as it is: no completion is recorded (record
  /// `2026-12-05-rest-day-activity`, choice A). The caller knows whether
  /// it is; the store does not read the plan.
  ///
  /// Finishing a session that is already finished changes nothing: the
  /// finish time stays, and no second completion is recorded. Fails, and
  /// leaves the session in progress, if its completion cannot be stored.
  Future<FinishOutcome> finishSession(
    String sessionId,
    DateTime now, {
    bool restDay = false,
  });

  /// Deletes an unfinished session belonging to [ownerId], with its
  /// exercises and sets in one transaction. This is "Discard" on Train's
  /// "Workout in progress" card (decision 2026-12-05-workout-never-finished,
  /// choice A).
  ///
  /// A finished workout is locked: it is not deleted, and its Workout box
  /// stays checked. Own workouts have no week order to preserve. A
  /// planned workout can be deleted only if the store still holds
  /// [seen], the plan, the order and the workouts of the session's week:
  /// that order may
  /// be all that keeps the days of the week as he traded them once the
  /// workout is gone. Where that order could not be kept [seen] is null,
  /// and the answer only says what became of the workout. No box changes: a
  /// session in progress has checked none.
  Future<DiscardOutcome> discardSession(
    String sessionId, {
    required String ownerId,
    required WeekSeen? seen,
  });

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
