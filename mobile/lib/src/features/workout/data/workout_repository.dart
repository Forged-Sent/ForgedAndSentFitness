import '../../../core/local_date.dart';
import '../domain/week_order.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';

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
  ///
  /// Refused with a [StateError] if the store holds another plan or order
  /// of the week than [NewSession.seen], or a workout with the same session
  /// of the plan on another day of the week ([NewSession.isHeldBy]).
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
  /// With [restDay], his plan gives that day to rest, and the box is left
  /// as it is: no completion is recorded (record
  /// `2026-12-05-rest-day-activity`, choice A). The caller knows whether
  /// it is; the store does not read the plan.
  ///
  /// Finishing a session that is already finished changes nothing: the
  /// finish time stays, and no second completion is recorded.
  Future<FinishOutcome> finishSession(
    String sessionId,
    DateTime now, {
    bool restDay = false,
  });

  /// Deletes a session that is not finished, with every exercise and set
  /// of it, in one transaction. This is "Discard" on Train's "Workout in
  /// progress" card (decision 2026-12-05-workout-never-finished, choice A).
  ///
  /// A finished workout is locked: it is not deleted, and its Workout box
  /// stays checked. Nor is anything deleted unless the store still holds
  /// [seen], the plan, the order and the workouts of the session's week:
  /// that order may
  /// be all that keeps the days of the week as he traded them once the
  /// workout is gone. Where that order could not be kept [seen] is null,
  /// and the answer only says what became of the workout. No box changes: a
  /// session in progress has checked none.
  Future<DiscardOutcome> discardSession(
    String sessionId, {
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
