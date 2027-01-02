import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/event_id.dart';
import '../../../core/local_date.dart';
import '../application/rest_alert_keeper.dart';
import '../data/seed_alternates.dart' show swapAlternates;
import '../data/workout_alternates.dart';
import '../data/workout_library.dart';
import '../data/workout_repository.dart';
import '../domain/exercise_choice.dart';
import '../domain/exercise_order.dart';
import '../domain/prescription.dart';
import '../domain/week_order.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';
import '../domain/workout_swap.dart';

/// The member's plan. He gets one, with the default settings, the first
/// time a screen asks for it; after that it is his stored plan.
final workoutPlanProvider = StreamProvider<WorkoutPlan>((ref) async* {
  final store = ref.watch(localStoreProvider);
  final today = LocalDate.of(ref.read(clockProvider).now());
  yield await store.workouts.ensurePlan(
    store.ownerId,
    () => WorkoutPlan.startingFor(today),
  );
  await for (final plan in store.workouts.watchPlan(store.ownerId)) {
    if (plan != null) yield plan;
  }
});

/// The member's plan as it is stored, or null if he has none yet. Reading
/// this never gives him one: [workoutPlanProvider] does that, when Train
/// or a workout page is opened.
final storedPlanProvider = StreamProvider<WorkoutPlan?>((ref) {
  final store = ref.watch(localStoreProvider);
  return store.workouts.watchPlan(store.ownerId);
});

/// The order he gave the days of the week that starts on one Monday, as it
/// is stored, or null. Read it through [weekOrderUnder]: an order counts
/// only under the plan it was made with.
final storedWeekOrderProvider = StreamProvider.family<WeekOrder?, LocalDate>((
  ref,
  monday,
) {
  final store = ref.watch(localStoreProvider);
  return store.workouts.watchWeekOrder(store.ownerId, monday);
});

/// The order of the days of the week that holds [day] under [plan]: the
/// [stored] one if it counts under it ([WeekOrder.holdsUnder]), else the
/// plan's own.
///
/// Then brought into line with [sessions], the workouts already on days of
/// that week, started or finished. Each was taken from the plan as one of
/// its sessions and says which. If the order gives that session to another
/// day (the trade it was started under was lost, or does not count any
/// more), the two days change over: the day with the workout shows the
/// session it holds, and the other day shows what is left. So every
/// session of the week stays on one day, and none can be started twice.
///
/// Only two days he could have traded change over: never his weekly rest
/// day, and never a day the program does not reach. A workout on such a
/// day is still shown on it, as any started workout is.
///
/// Whoever shows the result stores it too ([keepWeekOrder]), so it does
/// not hang on the workout staying where it is.
WeekOrder weekOrderUnder(
  WorkoutLibrary library,
  WorkoutPlan plan,
  LocalDate day,
  WeekOrder? stored, {
  required Iterable<WorkoutSession?> sessions,
}) {
  bool inProgram(LocalDate day) => switch (library.dayFor(plan, day).kind) {
    PlanDayKind.before || PlanDayKind.over => false,
    _ => true,
  };
  var order = stored != null && stored.holdsUnder(plan, inProgram)
      ? stored
      : WeekOrder.planned(day, plan);

  final monday = mondayOf(day);
  (int, int)? sessionOf(LocalDate shown) {
    final workout = library.dayFor(plan, order.sourceOf(shown)).workout;
    return workout == null ? null : (workout.week, workout.day);
  }

  final held = <LocalDate>{};
  final started =
      <WorkoutSession>[
        for (final session in sessions)
          if (session != null &&
              mondayOf(session.day) == monday &&
              session.program == plan.program)
            session,
      ]..sort(
        (WorkoutSession a, WorkoutSession b) => a.day.iso.compareTo(b.day.iso),
      );
  for (final session in started) {
    final holds = (session.planWeek, session.planDay);
    if (sessionOf(session.day) != holds) {
      bool tradable(LocalDate day) =>
          day.weekday != plan.restWeekday && inProgram(day);
      for (var i = 0; i < 7 && tradable(session.day); i++) {
        final other = monday.addDays(i);
        if (other == session.day || held.contains(other)) continue;
        if (tradable(other) && sessionOf(other) == holds) {
          order = order.trade(session.day, other);
          break;
        }
      }
    }
    held.add(session.day);
  }
  return order;
}

/// Stores [order] as the week's order if it is not what the [stored] one
/// comes to: it was brought into line with a workout already started
/// ([weekOrderUnder]). From then on the store holds it like any trade, and
/// it stays if that workout is discarded. [seen] is what [order] was worked
/// out from; its plan is [plan].
///
/// Answers with what the store should hold now, for the change that is made
/// next ([WeekSeen]). If the store took nothing, because the week is not the
/// one in [seen] any more, that change says whether it matters: it is made
/// where another page has just stored this same [order], and refused where
/// the week is a different one. A write that could not be stored throws:
/// nothing may then be done on [order].
Future<WeekSeen> keepWeekOrder(
  LocalStore store,
  WorkoutLibrary library,
  WorkoutPlan plan,
  WeekSeen seen,
  WeekOrder order,
) async {
  final counted = weekOrderUnder(
    library,
    plan,
    order.monday,
    seen.order,
    sessions: const <WorkoutSession?>[],
  );
  if (order == counted) return seen;
  await store.workouts.changeWeekOrder(
    store.ownerId,
    order.monday,
    (_, _) => order,
    seen: seen,
  );
  // Of an order that is back in the plan's own the store keeps nothing.
  return WeekSeen(plan, order.isPlanned ? null : order, started: seen.started);
}

/// The day of the week of [day] on which he already started the session
/// the plan gives [day] under [order], or null.
///
/// [weekOrderUnder] puts such a week in line by changing two days over. It
/// cannot where the workout stands on a day he may not trade: his weekly
/// rest day, or a day outside the program, as after a change of plan. The
/// workout stays there, and [day] offers it to nobody: a session of the
/// plan is done once in its week.
LocalDate? sessionHeldOn(
  WorkoutLibrary library,
  WorkoutPlan plan,
  LocalDate day,
  WeekOrder order,
  Iterable<WorkoutSession?> sessions,
) {
  final workout = library.dayFor(plan, day, order).workout;
  if (workout == null) return null;
  for (final session in sessions) {
    if (session != null &&
        session.day != day &&
        mondayOf(session.day) == mondayOf(day) &&
        session.program == plan.program &&
        session.planWeek == workout.week &&
        session.planDay == workout.day) {
      return session.day;
    }
  }
  return null;
}

/// What a day says whose session he did on [day] ([sessionHeldOn]).
String heldOnLine(LocalDate day) => 'Already started ${weekdayName(day)}';

/// The workouts on the days of the week of [monday], read once: what
/// [weekOrderUnder] is brought into line with.
List<Future<WorkoutSession?>> weekSessionsOf(
  Future<WorkoutSession?> Function(LocalDate day) sessionOn,
  LocalDate monday,
) => <Future<WorkoutSession?>>[
  for (var i = 0; i < 7; i++) sessionOn(monday.addDays(i)),
];

/// "Plan starts Monday, November 16" and the like: the prototype's
/// `rowLabel`.
({String title, String detail}) planDayLabel(
  PlanDay planDay,
  WorkoutPlan plan,
) {
  switch (planDay.kind) {
    case PlanDayKind.before:
      return (title: 'Plan starts ${weekdayName(plan.start)}', detail: '');
    case PlanDayKind.over:
      return (title: 'Plan complete', detail: '');
    case PlanDayKind.rest:
      return (title: 'Sabbath', detail: 'Rest, worship, family');
    case PlanDayKind.off:
      return (title: 'Rest day', detail: 'Optional day is off');
    case PlanDayKind.train:
      final workout = planDay.workout!;
      return (
        title: workout.title,
        detail: workout.minutes > 0
            ? '${workout.sessionType} · ${workout.minutes} min'
            : workout.sessionType,
      );
  }
}

/// What Today's Workout box says on a day the member's plan holds no
/// workout, or null on a day that has one. Today asks.
///
/// "Rest day" on a rest day ([PlanDay.isRest]), as Train's first card says.
/// Before the plan starts and after it ends, Train's own words for the day:
/// "Plan starts Monday", "Plan complete".
///
/// A workout started today leads to the session, except when the
/// optional day is off. Its box keeps the rest-day label.
///
/// Null for a member with no plan yet: nothing says which days are his.
/// Null, too, if the plan or the program cannot be read. Today must still
/// open then, and Train is where that failure shows.
final dayWithoutWorkoutProvider = FutureProvider<String?>((ref) async {
  final today = ref.watch(todayDateProvider);
  try {
    final plan = await ref.watch(storedPlanProvider.future);
    if (plan == null) return null;
    final session = await ref.watch(sessionForDayProvider(today).future);
    if (session != null) {
      // A saved workout normally overrides a later schedule change.
      // The optional fourth day stays a rest day while it is off.
      return session.fourthDayWorkout && !plan.fourthDay ? 'Rest day' : null;
    }
    final library = await ref.watch(workoutLibraryProvider.future);
    final stored = await ref.watch(
      storedWeekOrderProvider(mondayOf(today)).future,
    );
    final sessions = await Future.wait(
      weekSessionsOf(
        (LocalDate day) => ref.watch(sessionForDayProvider(day).future),
        mondayOf(today),
      ),
    );
    final order = weekOrderUnder(
      library,
      plan,
      today,
      stored,
      sessions: sessions,
    );
    final heldOn = sessionHeldOn(library, plan, today, order, sessions);
    if (heldOn != null) return heldOnLine(heldOn);
    final planDay = library.dayFor(plan, today, order);
    if (planDay.isTrain) return null;
    return planDay.isRest ? 'Rest day' : planDayLabel(planDay, plan).title;
  } catch (_) {
    return null;
  }
});

/// The workout one local day shows, straight from the store: see
/// `WorkoutRepository.watchSession` for which, when a day has more than one.
final sessionForDayProvider = StreamProvider.family<WorkoutSession?, LocalDate>(
  (ref, day) {
    final store = ref.watch(localStoreProvider);
    return store.workouts.watchSession(store.ownerId, day);
  },
);

/// One workout by its id, straight from the store (S4a slice 4: a day can
/// hold more than one, and Train opens each).
final sessionByIdProvider = StreamProvider.autoDispose
    .family<WorkoutSession?, String>((ref, sessionId) {
      final store = ref.watch(localStoreProvider);
      return store.workouts.watchSessionById(sessionId);
    });

/// Every workout of one local day, in the order they were started.
final sessionsOnDayProvider = StreamProvider.autoDispose
    .family<List<WorkoutSession>, LocalDate>((ref, day) {
      final store = ref.watch(localStoreProvider);
      return store.workouts.watchSessionsOn(store.ownerId, day);
    });

/// Every workout of the owner before a day (F39, D12): Train lists them
/// under "Earlier days".
final sessionsBeforeProvider = StreamProvider.autoDispose
    .family<List<WorkoutSummary>, LocalDate>((ref, day) {
      final store = ref.watch(localStoreProvider);
      return store.workouts.watchSummariesBefore(store.ownerId, day);
    });

/// Every workout of the owner after a day (D12): Train lists them under
/// "Later days".
final sessionsAfterProvider = StreamProvider.autoDispose
    .family<List<WorkoutSummary>, LocalDate>((ref, day) {
      final store = ref.watch(localStoreProvider);
      return store.workouts.watchSummariesAfter(store.ownerId, day);
    });

/// Which workout page: a day's, showing the workout that day shows, or one
/// workout of that day by its id.
@immutable
class WorkoutKey {
  const WorkoutKey(this.day, [this.sessionId]);

  final LocalDate day;

  /// Null for the workout the day shows.
  final String? sessionId;

  @override
  bool operator ==(Object other) =>
      other is WorkoutKey && other.day == day && other.sessionId == sessionId;

  @override
  int get hashCode => Object.hash(day, sessionId);
}

/// An unfinished session from before today, preferring a planned workout.
/// Train shows today's workout on its own card.
final earlierOpenSessionProvider = StreamProvider<WorkoutSession?>((ref) {
  final store = ref.watch(localStoreProvider);
  final today = ref.watch(todayDateProvider);
  return store.workouts.watchOpenSession(
    store.ownerId,
    before: today,
    preferPlanned: true,
  );
});

/// One exercise of a day that has no session yet: what the plan asks for.
class PlannedLine {
  const PlannedLine({
    required this.name,
    required this.prescription,
    this.supersetLabel,
  });

  final String name;
  final String prescription;

  /// "A1" or "A2" for an exercise of the day's superset, else null.
  final String? supersetLabel;
}

/// Everything the workout page shows for one local day.
class WorkoutView {
  const WorkoutView({
    required this.day,
    required this.today,
    required this.planDay,
    required this.planned,
    required this.session,
    required this.lastTimes,
    required this.store,
    this.supersetLabels = const <String?>[],
    this.notFound = false,
    this.heldOn,
    this.seen,
  });

  /// What the day's session was worked out from. Start starts it only on
  /// that week. Null once a session is started on [day].
  final WeekSeen? seen;

  /// The day of the same week on which he already started this day's
  /// session, or null: see [sessionHeldOn].
  final LocalDate? heldOn;

  /// The page was asked for one workout by its id, and this phone holds no
  /// workout of this owner with that id on [day]. Nothing else is shown in
  /// its place, and no start is offered.
  final bool notFound;

  /// The day the page is for.
  final LocalDate day;

  final LocalDate today;

  /// What the plan holds for [day]. Null once a session is started on
  /// [day]: the page is then drawn from the session alone, and neither the
  /// plan nor the program is read.
  final PlanDay? planDay;

  /// The plan's exercises for [day], named for the member's equipment.
  /// Shown until a session is started, and empty after that.
  final List<PlannedLine> planned;

  /// The session started on [day], or null.
  final WorkoutSession? session;

  /// What was logged the last time each movement of the session was done,
  /// by movement id.
  final Map<String, LastTime> lastTimes;

  /// False where nothing is kept after the app closes (the web preview).
  bool get durable => store.workouts.durable;

  final LocalStore store;

  /// For each exercise of [session], "A1" or "A2" if it is one of the
  /// session's superset, else null: [WorkoutSession.supersetLabels].
  /// Empty when there is no session.
  final List<String?> supersetLabels;

  /// A session can be started only on the day itself. The prototype's
  /// rule: the Start button shows for today only. The day must have a
  /// workout to start ([PlanDay.startable]): a day with a session, or the
  /// optional fourth day while it is off.
  bool get canStart =>
      session == null &&
      heldOn == null &&
      (planDay?.startable ?? false) &&
      day == today;

  /// The optional fourth day while it is off, before its workout is
  /// started: a rest day whose workout he may still do (record
  /// `2026-12-05-rest-day-activity`, choice A). The page offers its start
  /// quietly, and finishing it does not check the Workout box.
  bool get restDay => planDay?.kind == PlanDayKind.off;

  /// A started session can be logged and finished on any later day too
  /// (review finding U2).
  bool get live => session != null && !session!.finished;

  bool get locked => session?.finished ?? false;
}

/// The changes to workout sessions that are still on their way to the
/// store: one queue for each session, in the order the changes were made.
///
/// A queue belongs to its session and not to the workout page. He can
/// leave the page and open it again while storage is slow and changes are
/// still waiting; the page he comes back to is a new one, and what he
/// changes there must be stored after what he changed before, never ahead
/// of it. So the new page joins the queue the old one left behind.
///
/// A session is named here by its day: a member has at most one session
/// on a day. Its queue is kept only while a change is waiting.
///
/// What could not be stored outlives the page too. A change he made to a
/// set can fail after he left the page that made it, and he was never
/// told: the next page he opens for that session starts from it, says
/// "That did not save", and Finish waits for it, as it would on the page
/// that made the change. See [failed].
class WorkoutWrites {
  WorkoutWrites(this._storeIsCurrent);

  final bool Function() _storeIsCurrent;
  final Map<LocalDate, Future<void>> _waiting = <LocalDate, Future<void>>{};

  /// For each session, by its id, the changes to its sets whose last
  /// attempt could not be stored, by the names in [SetChange]. By the id
  /// and not the day: a workout started on the same day after this one was
  /// discarded is another workout, and inherits nothing of it. Each with
  /// the number of the attempt that failed, so being told of one attempt
  /// is not being told of the next.
  final Map<String, Map<String, int>> _failed = <String, Map<String, int>>{};

  /// The last change he made to each rest timer, by exercise id, whether or
  /// not it is stored yet. The next change is worked out from it.
  final Map<String, _TimerWrites> _rests = <String, _TimerWrites>{};

  /// How many attempts have failed so far: the number of the last one.
  int _failures = 0;

  /// Queues [write] behind every change already made to the session of
  /// [day]. True if it was stored. A write that fails does not stop the
  /// ones after it.
  ///
  /// With a [change] name and the [sessionId] it is made in, whether it
  /// was stored is kept for that session before anyone waiting on
  /// [settled] hears that it is done: a failure until the same change is
  /// stored, until a page that said so is left ([forgetTold]), until its
  /// row is removed ([forget]), or until the session is discarded
  /// ([discarded]).
  Future<bool> add(
    LocalDate day,
    Future<void> Function() write, {
    String? change,
    String? sessionId,
  }) {
    final result = settled(day)
        .then((_) => write())
        .then<bool>((_) => true, onError: (Object _) => false)
        .then((bool saved) {
          if (change != null && sessionId != null) {
            final failed = _failed.putIfAbsent(
              sessionId,
              () => <String, int>{},
            );
            if (saved) {
              failed.remove(change);
            } else {
              failed[change] = ++_failures;
            }
            if (failed.isEmpty) _failed.remove(sessionId);
          }
          return saved;
        });
    late final Future<void> last;
    last = result.then<void>((_) {
      // Nothing was queued behind this one: the queue is empty again.
      if (identical(_waiting[day], last)) _waiting.remove(day);
    });
    _waiting[day] = last;
    return result;
  }

  /// Keeps [change] as one that did not happen in [sessionId], though no
  /// write of it was ever asked for: a finish given up before its turn.
  void failedFor(String? sessionId, String change) {
    if (sessionId == null) return;
    _failed.putIfAbsent(sessionId, () => <String, int>{})[change] = ++_failures;
  }

  /// Completes once every change made so far to the session of [day] has
  /// had its turn, whichever page made it.
  Future<void> settled(LocalDate day) => _waiting[day] ?? Future<void>.value();

  /// The changes to the sets of the session [sessionId] whose last
  /// attempt could not be stored, and which no page has said so about and
  /// been left since. None for a null id.
  Set<String> failed(String? sessionId) => failures(sessionId).keys.toSet();

  /// [failed], each change with the number of the attempt that failed.
  Map<String, int> failures(String? sessionId) => Map<String, int>.unmodifiable(
    _failed[sessionId] ?? const <String, int>{},
  );

  /// Forgets [changes], whichever session they were made in: the row they
  /// were made to is removed. A change's name holds its set's id, so it
  /// names one set of one session.
  void forget(Iterable<String> changes) {
    final names = changes.toSet();
    _forgetWhere((String change, int _) => names.contains(change));
  }

  /// Forgets the failures in [told], as [failures] gave them: a page that
  /// said they did not save is being left, as it always has (the boxes
  /// then show what is stored, and that is what he finishes). A change
  /// that was tried again since and failed again is kept: he was told of
  /// the attempt before it, not of that one.
  void forgetTold(Map<String, int> told) =>
      _forgetWhere((String change, int attempt) => told[change] == attempt);

  void _forgetWhere(bool Function(String change, int attempt) forgotten) {
    _failed.removeWhere((String _, Map<String, int> failed) {
      failed.removeWhere(forgotten);
      return failed.isEmpty;
    });
  }

  /// The lifts he picked in an exercise's place, by exercise id: the one
  /// answer, for every opening of the page, to what became of each.
  ///
  /// It is kept apart from [failed]. A change to a set that failed is over
  /// once that box is stored. A pick is over only when the lift is in its
  /// place, or when he says that he keeps the one he has ([keepLift]):
  /// nothing he types or clears in the rows says that for him.
  final ValueNotifier<Map<String, SwapPick>> picks =
      ValueNotifier<Map<String, SwapPick>>(const <String, SwapPick>{});

  void _pick(String exerciseId, SwapPick pick) =>
      picks.value = <String, SwapPick>{...picks.value, exerciseId: pick};

  /// He keeps the lift [exerciseId] has: the pick that was not made is over.
  void keepLift(String exerciseId) =>
      picks.value = <String, SwapPick>{...picks.value}..remove(exerciseId);

  /// The exercises of [session] whose picked lift was not put there, and
  /// which he has not said he keeps. Finish asks him about each.
  List<({SessionExercise exercise, SwapPick pick})> notMade(
    WorkoutSession session,
  ) => <({SessionExercise exercise, SwapPick pick})>[
    for (final exercise in session.exercises)
      if (picks.value[exercise.id] case final pick?
          when pick.state == SwapState.notMade &&
              pick.movementId != exercise.movementId)
        (exercise: exercise, pick: pick),
  ];

  /// The sessions whose finish is on its way to the store, or was stored,
  /// by id. Their boxes take nothing, on whichever opening of the page: a
  /// change made now would take its turn behind the finish, and the store
  /// drops a change to a finished workout without a word. A finish that
  /// fails takes its session out again.
  final ValueNotifier<Set<String>> finishing = ValueNotifier<Set<String>>(
    const <String>{},
  );

  /// For each session he reordered, by its id, the order to show its
  /// exercises in, by their ids: the one he asked for last or, where that
  /// could not be stored, the last one that was. Every opening of the page
  /// shows it and works the next move out from it, whatever the store is
  /// seen to hold on the way: the screens hear of a change a moment after it
  /// is stored, and an order asked for and taken back passes through the
  /// store. Only the page gives a session another order, so this one stays
  /// the right one.
  final ValueNotifier<Map<String, List<String>>> orders =
      ValueNotifier<Map<String, List<String>>>(const <String, List<String>>{});

  final Map<String, int> _ordersAsked = <String, int>{};

  /// How many orders he has asked for in [sessionId]. While it stays the
  /// same, an exercise changes its place only because a move that could not
  /// be stored was taken back.
  int ordersAsked(String sessionId) => _ordersAsked[sessionId] ?? 0;

  /// The last stored order, including the order read before the first move.
  final Map<String, List<String>> _storedOrders = <String, List<String>>{};

  /// He asks for [order] in [sessionId].
  void askOrder(String sessionId, List<String> order, List<String> previous) {
    _storedOrders.putIfAbsent(sessionId, () => previous);
    _ordersAsked[sessionId] = ordersAsked(sessionId) + 1;
    orders.value = <String, List<String>>{...orders.value, sessionId: order};
  }

  /// The write of [order] has its answer.
  void orderAnswered(
    String sessionId,
    List<String> order, {
    required bool stored,
  }) {
    if (stored) {
      _storedOrders[sessionId] = order;
      return;
    }
    // He has asked for another since.
    if (!identical(orders.value[sessionId], order)) return;
    orders.value = <String, List<String>>{
      for (final MapEntry(:key, :value) in orders.value.entries)
        if (key != sessionId) key: value,
      sessionId: ?_storedOrders[sessionId],
    };
  }

  /// Apply only the order, preserving the session's exercises and set values.
  WorkoutSession inOrderAsked(WorkoutSession session) {
    final asked = orders.value[session.id];
    return asked == null ||
            session.finished ||
            listEquals(asked, session.exercises.map((e) => e.id).toList()) ||
            !isExerciseOrder(session, asked)
        ? session
        : sessionInOrder(session, asked);
  }

  /// The rows he has tapped Remove on, by set id, from the tap until the
  /// answer is that the row stays. On whichever opening of the page, such a
  /// row takes no typing: what he typed into it would go to a set that no
  /// longer exists, and be lost without a word. A row that was removed stays
  /// here: the page may show it for a moment more, and its id is never used
  /// again.
  final ValueNotifier<Set<String>> removing = ValueNotifier<Set<String>>(
    const <String>{},
  );

  /// The session [sessionId] was discarded: nothing of it is waited on.
  void discarded(String sessionId) {
    _rests.removeWhere((_, timer) => timer.sessionId == sessionId);
    _failed.remove(sessionId);
    picks.value = <String, SwapPick>{
      for (final pick in picks.value.entries)
        if (pick.value.sessionId != sessionId) pick.key: pick.value,
    };
    _storedOrders.remove(sessionId);
    _ordersAsked.remove(sessionId);
    orders.value = <String, List<String>>{...orders.value}..remove(sessionId);
  }

  /// How many sessions have a change waiting. Read by tests only.
  @visibleForTesting
  int get waiting => _waiting.length;
}

/// What became of a lift he picked in another one's place.
enum SwapState {
  /// It waits for its turn, or is being stored. The exercise's rows take
  /// nothing: the swap gives them new ids, and what he typed in the old ones
  /// would be dropped.
  onItsWay,

  /// It is stored. The rows stay closed until the page shows it.
  made,

  /// It was not put there: it could not be stored, or something he entered
  /// kept the lift he has.
  notMade,
}

/// A lift he picked in the place of another. See [WorkoutWrites.picks].
class SwapPick {
  const SwapPick({
    required this.sessionId,
    required this.movementId,
    required this.name,
    required this.state,
  });

  final String? sessionId;
  final String movementId;
  final String name;
  final SwapState state;
}

/// Adding a set. Row changes do not block Finish because no entry is lost.
String rowsChange(String exerciseId) => 'rows:add:$exerciseId';

/// A later change to another row cannot clear a failed removal.
String removalChange(String setId) => 'rows:remove:$setId';

/// The name a new order of the exercises is known by while it is not stored.
/// It holds nothing up: nothing he entered is missing.
const String orderChange = 'order';

/// The name the finish of a workout is known by while it is not stored, as
/// a set's changes are by theirs ([SetChange]). It holds nothing up: nothing
/// he entered is missing.
const String finishChange = 'finish';

/// The names a change to what a set holds is known by while it is not
/// stored: its reps or seconds, its weight, its tick. They are the same on
/// every opening of the workout page, so a failure one page saw happen is
/// known by the next ([WorkoutWrites.failed]).
abstract final class SetChange {
  /// How every one of these names begins.
  static const String prefix = 'set:';

  static String reps(String setId) => '${prefix}reps:$setId';
  static String weight(String setId) => '${prefix}weight:$setId';
  static String tick(String setId) => '${prefix}tick:$setId';

  /// Every change there can be to what the set [setId] holds.
  static List<String> of(String setId) => <String>[
    reps(setId),
    weight(setId),
    tick(setId),
  ];
}

/// The one [WorkoutWrites] of the store in use. It outlives every workout
/// page; see [WorkoutWrites] for why.
final workoutWritesProvider = Provider<WorkoutWrites>((ref) {
  // The queues are of the writes to this store.
  final store = ref.watch(localStoreProvider);
  return WorkoutWrites(
    () => ref.mounted && identical(ref.read(localStoreProvider), store),
  );
});

/// The exercises and sets he has asked to remove, by id, from the tap until
/// the answer is that they stay. One that was removed keeps its place here:
/// its id is never used again.
///
/// Like [WorkoutWrites] it outlives the workout page. He can leave the page
/// and open it again while the removal is still waiting its turn, and what
/// he typed into the exercise then would go to one that is about to be gone.
class ExercisesLeaving extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(localStoreProvider);
    return const <String>{};
  }

  void _add(String id) => state = <String>{...state, id};

  void _stays(String id) => state = <String>{
    for (final other in state)
      if (other != id) other,
  };
}

final exercisesLeavingProvider =
    NotifierProvider<ExercisesLeaving, Set<String>>(ExercisesLeaving.new);

/// The sessions he has confirmed Finish for, by id, from then until the
/// answer is that one was not finished: [WorkoutWrites.finishing], for the
/// screens that read providers. Train's card reads it.
final workoutsFinishingProvider = Provider<Set<String>>((ref) {
  final finishing = ref.watch(workoutWritesProvider).finishing;
  void changed() => ref.invalidateSelf();
  finishing.addListener(changed);
  ref.onDispose(() => finishing.removeListener(changed));
  return finishing.value;
});

/// What asking the store to remove a set did.
enum SetRemoval {
  /// The row is gone from the store.
  removed,

  /// The row is kept: it was not one he added, or something is entered in
  /// it, or something he typed in it did not save, or the workout is
  /// finished.
  kept,

  /// The store could not be reached. The row is still there.
  failed,
}

/// What asking the store to add an exercise did.
enum ExerciseAdd {
  /// The exercise is in the workout, and stored.
  added,

  /// The store was reached and did not take it: the workout has that
  /// movement already, or is finished.
  refused,

  /// It could not be stored. Nothing was added.
  failed,
}

/// What asking the store to remove an exercise he added did.
enum ExerciseRemoval {
  /// The exercise is gone from the store.
  removed,

  /// The store was reached and kept it: it was not one he added, or
  /// something is entered in it, or the workout is finished.
  kept,

  /// The store could not be reached, or could not store what he had just
  /// typed in the exercise. The exercise is still there.
  failed,
}

/// What a tap on Amen in the workout prayer did.
enum StartOutcome {
  /// The session is started and stored.
  started,

  /// The page was no longer today's: midnight passed while it was open.
  /// Nothing was started.
  newDay,

  /// His week is not the one the page showed when he tapped Start. Nothing
  /// was started: the day may hold another workout now, or rest.
  weekChanged,

  /// The session could not be stored.
  failed,
}

/// Said when a trade, a reset or a start was made on a week that is not the stored
/// one any more. The page has drawn the week again by then.
const String weekChangedNotice = 'Your week has changed. Look at it again.';

const String ownNameTooLongNotice =
    'Use at most $ownNameLimit characters. Some symbols count more than once.';

/// Presentation state for one day's workout page.
///
/// The truth of an in-progress workout is the store, not this object
/// (architecture review 5.7): every change is written at once, and the
/// page is redrawn from what the store then holds.
final workoutViewModelProvider = AsyncNotifierProvider.family
    .autoDispose<WorkoutViewModel, WorkoutView, WorkoutKey>(
      WorkoutViewModel.new,
      retry: (retryCount, error) => null,
    );

class WorkoutViewModel extends AsyncNotifier<WorkoutView> {
  WorkoutViewModel(this.key);

  final WorkoutKey key;

  LocalDate get day => key.day;

  /// The queue of the changes still on their way to the store. It is the
  /// session's, not this page's: see [WorkoutWrites]. Set at the start of
  /// [build], before anything can be asked of this view model.
  late WorkoutWrites _writes;

  /// Keeps the phone's rest alerts in line with the stored rest timers.
  /// The store's, not this page's, like [_writes]; set with it.
  late RestAlertKeeper _alerts;

  /// The last change made to each rest timer, by exercise id. The queue's,
  /// not this view model's: two of them can show one workout in turn, on one
  /// page or on two openings of it, while a change is still waiting.
  Map<String, _TimerWrites> get _rest => _writes._rests;

  /// History belongs to one open store, session and set of movements.
  /// The same IDs can appear in a replacement store.
  ({
    LocalStore store,
    String sessionAndMovements,
    Map<String, LastTime> values,
  })?
  _lastTimes;

  /// Build and optimistic updates must always read the same workout.
  StreamProvider<WorkoutSession?> get _selectedSession {
    final id = key.sessionId;
    return id == null ? sessionForDayProvider(day) : sessionByIdProvider(id);
  }

  @override
  Future<WorkoutView> build() async {
    final buildRef = ref;
    final writes = _writes = buildRef.watch(workoutWritesProvider);
    _alerts = buildRef.watch(restAlertKeeperProvider);
    final today = buildRef.watch(todayDateProvider);
    final store = buildRef.watch(localStoreProvider);
    if (!identical(_lastTimes?.store, store)) _lastTimes = null;

    bool currentStore() =>
        buildRef.mounted && identical(buildRef.read(localStoreProvider), store);
    void orderChanged() {
      if (currentStore()) _orderChanged(writes);
    }

    writes.orders.addListener(orderChanged);
    buildRef.onDispose(() => writes.orders.removeListener(orderChanged));
    // The stored session comes first. A started workout holds its own copy
    // of what the plan prescribed, so it is drawn from that copy alone and
    // opens even when the plan or the program cannot be read.
    final id = key.sessionId;
    final session = await buildRef.watch(_selectedSession.future);
    // A workout asked for by its id is shown only if it is this owner's and
    // of this page's day. Otherwise the page says it is not on this phone,
    // and shows no other workout under that link (F39's fix, D12).
    if (id != null &&
        (session == null ||
            session.day != day ||
            session.ownerId != store.ownerId)) {
      return WorkoutView(
        day: day,
        today: today,
        planDay: null,
        planned: const <PlannedLine>[],
        session: null,
        lastTimes: const <String, LastTime>{},
        store: store,
        notFound: true,
      );
    }
    if (session != null) {
      final sessionAndMovements = <String>[
        session.id,
        for (final exercise in session.exercises) exercise.movementId,
      ].join('\n');
      final cached = _lastTimes;
      final Map<String, LastTime> lastTimes;
      if (cached != null &&
          identical(cached.store, store) &&
          cached.sessionAndMovements == sessionAndMovements) {
        lastTimes = cached.values;
      } else {
        // Looked up once for the session's movements, by movement id.
        lastTimes = await store.workouts.lastTimes(
          store.ownerId,
          before: session.day,
          movementIds: session.exercises.map((e) => e.movementId).toSet(),
        );
        // The notifier can outlive this build. An old read may finish
        // after another store or another snapshot has supplied its own.
        if (currentStore()) {
          _lastTimes = (
            store: store,
            sessionAndMovements: sessionAndMovements,
            values: lastTimes,
          );
        }
      }
      return _viewOf(
        writes.inOrderAsked(session),
        today: today,
        store: store,
        lastTimes: lastTimes,
      );
    }

    final library = await buildRef.watch(workoutLibraryProvider.future);
    final plan = await buildRef.watch(workoutPlanProvider.future);
    final stored = await buildRef.watch(
      storedWeekOrderProvider(mondayOf(day)).future,
    );
    final sessions = await Future.wait(
      weekSessionsOf(
        (LocalDate day) => buildRef.watch(sessionForDayProvider(day).future),
        mondayOf(day),
      ),
    );
    final order = weekOrderUnder(
      library,
      plan,
      day,
      stored,
      sessions: sessions,
    );
    final seen = WeekSeen(plan, stored, started: startedDays(sessions));
    // If it cannot be stored now, whoever needs it stored tries again.
    keepWeekOrder(store, library, plan, seen, order).ignore();
    final planDay = library.dayFor(plan, day, order);
    final plannedLabels = planDay.startable
        ? supersetLabels(
            planDay.workout!.superset,
            planDay.workout!.exercises.length,
          )
        : const <String?>[];

    return WorkoutView(
      day: day,
      today: today,
      planDay: planDay,
      planned: <PlannedLine>[
        if (planDay.startable)
          for (var i = 0; i < planDay.workout!.exercises.length; i++)
            PlannedLine(
              name: library.nameFor(
                planDay.workout!.exercises[i].movementId,
                plan.equipment,
              ),
              prescription: planDay.workout!.exercises[i].prescription,
              supersetLabel: plannedLabels[i],
            ),
      ],
      session: null,
      lastTimes: const <String, LastTime>{},
      store: store,
      heldOn: sessionHeldOn(library, plan, day, order, sessions),
      seen: seen,
    );
  }

  /// What the page shows of a started [session].
  WorkoutView _viewOf(
    WorkoutSession session, {
    required LocalDate today,
    required LocalStore store,
    required Map<String, LastTime> lastTimes,
  }) => WorkoutView(
    day: day,
    today: today,
    planDay: null,
    planned: const <PlannedLine>[],
    session: session,
    lastTimes: lastTimes,
    store: store,
    // From the mark the session holds, not from the program.
    supersetLabels: session.supersetLabels,
  );

  /// He asked for another order, or one he asked for could not be stored,
  /// on this opening of the page or an earlier one: the page shows it now.
  void _orderChanged(WorkoutWrites writes) {
    if (state.isLoading || state.hasError) return;
    final view = state.asData?.value;
    final shown = view?.session;
    if (shown == null ||
        !identical(view?.store, ref.read(localStoreProvider))) {
      return;
    }
    final held = ref.read(_selectedSession).value;
    if (held == null ||
        held.id != shown.id ||
        held.day != day ||
        held.ownerId != shown.ownerId)
      return;
    state = AsyncData<WorkoutView>(
      _viewOf(
        writes.inOrderAsked(held),
        today: view!.today,
        store: view.store,
        lastTimes: view.lastTimes,
      ),
    );
  }

  static List<String> _idsOf(WorkoutSession session) => <String>[
    for (final exercise in session.exercises) exercise.id,
  ];

  /// Loads again after an error.
  Future<void> retry() async {
    ref.invalidate(workoutLibraryProvider);
    ref.invalidate(workoutPlanProvider);
    final id = key.sessionId;
    if (id != null) ref.invalidate(sessionByIdProvider(id));
    ref.invalidate(storedWeekOrderProvider(mondayOf(day)));
    // Every day of the week: the page is drawn from all seven.
    for (var i = 0; i < 7; i++) {
      ref.invalidate(sessionForDayProvider(mondayOf(day).addDays(i)));
    }
    ref.invalidateSelf();
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  /// Starts today's session. Called when Amen is tapped in the workout
  /// prayer, and at no other time (decision Q11).
  ///
  /// The session takes a copy of what the plan prescribes now: every
  /// exercise's movement id, shown name and prescription text, and one row
  /// per set. From here on it never reads the plan again.
  ///
  /// [asked] is the week the Start button was drawn from ([WorkoutView.seen]).
  Future<StartOutcome> start(WeekSeen asked) async {
    // Everything is taken from the ref here, before the first wait: he may
    // leave the page while the session is being stored, and a view model
    // that has been disposed can no longer be asked for anything.
    final store = ref.read(localStoreProvider);
    final now = ref.read(clockProvider).now();
    final newId = ref.read(eventIdProvider);
    final libraryLoading = ref.read(workoutLibraryProvider.future);
    final plan = asked.plan!;
    final sessionsLoading = Future.wait(
      weekSessionsOf(
        (LocalDate day) => ref.read(sessionForDayProvider(day).future),
        mondayOf(day),
      ),
    )..ignore();
    // A session belongs to the local day it starts on (decision Q9).
    if (LocalDate.of(now) != day) {
      ref.read(todayDateProvider.notifier).refresh();
      return StartOutcome.newDay;
    }
    final WorkoutLibrary library;
    final List<WorkoutSession?> sessions;
    try {
      library = await libraryLoading;
      sessions = await sessionsLoading;
    } catch (_) {
      return StartOutcome.failed;
    }
    // Another workout of the week was started, or one is gone: what the
    // day holds is not worked out again behind his back.
    if (!mapEquals(startedDays(sessions), asked.started)) {
      return StartOutcome.weekChanged;
    }
    final order = weekOrderUnder(
      library,
      plan,
      day,
      asked.order,
      sessions: sessions,
    );
    // An order brought into line with a workout already started is stored
    // first. The store then starts this workout only under that very
    // order, and it holds whatever becomes of the other workout.
    final WeekSeen seen;
    try {
      seen = await keepWeekOrder(store, library, plan, asked, order);
    } catch (_) {
      return StartOutcome.failed;
    }
    final planDay = library.dayFor(plan, day, order);
    final workout = planDay.workout;
    if (!planDay.startable || workout == null) return StartOutcome.failed;
    if (sessionHeldOn(library, plan, day, order, sessions) != null) {
      return StartOutcome.failed;
    }

    final exercises = <SessionExercise>[];
    for (var i = 0; i < workout.exercises.length; i++) {
      final planned = workout.exercises[i];
      final sets = parseSets(planned.prescription);
      exercises.add(
        SessionExercise(
          id: newId(),
          position: i,
          movementId: planned.movementId,
          name: library.nameFor(planned.movementId, plan.equipment),
          prescription: planned.prescription,
          measure: sets?.measure ?? SetMeasure.tick,
          weightMode: sets == null
              ? WeightMode.none
              : library.weightModeOf(planned.movementId, plan.equipment),
          restBaseSeconds: restBaseFor(planned.prescription),
          sets: <SessionSet>[
            if (sets == null)
              SessionSet(id: newId(), position: 0, target: '')
            else
              for (var j = 0; j < sets.count; j++)
                SessionSet(id: newId(), position: j, target: sets.targets[j]),
          ],
        ),
      );
    }

    try {
      await store.workouts.startSession(
        NewSession(
          id: newId(),
          ownerId: store.ownerId,
          program: plan.program,
          planDay: workout.day,
          planWeek: workout.week,
          title: workout.title,
          sessionType: workout.sessionType,
          minutes: workout.minutes,
          startedAt: now,
          finishEventId: newId(),
          exercises: exercises,
          // The day's superset mark goes with the session, like the rest
          // of what the plan prescribed.
          superset: workout.superset,
          seen: seen,
        ),
      );
    } on WeekChanged {
      return StartOutcome.weekChanged;
    } catch (_) {
      return StartOutcome.failed;
    }
    return StartOutcome.started;
  }

  /// Queues one write behind every change already made to this page's
  /// session, on this page or on an earlier opening of it. True if it was
  /// stored.
  ///
  /// [write] must not read the ref. It runs when the writes before it are
  /// done, and by then he may have left the page and this view model may
  /// have been disposed; a change made before that must still be stored.
  /// So every caller takes what it needs from the ref first, with
  /// [_workouts], and hands [write] the repository itself.
  ///
  /// A [change] is kept by name for the workout [sessionId], or else for the
  /// one this page shows.
  Future<bool> _write(
    Future<void> Function() write, {
    String? change,
    String? sessionId,
  }) => _writes.add(
    day,
    write,
    change: change,
    sessionId: sessionId ?? state.value?.session?.id,
  );

  /// Waits until every change made so far is in the store, also one made
  /// on an earlier opening of this page. Called when the app is paused, so
  /// nothing typed is still on its way when the phone stops the app.
  Future<void> flush() {
    flushes++;
    return _writes.settled(day);
  }

  /// How often [flush] was asked for. Read by tests only, to prove the
  /// page asks when the app is paused.
  @visibleForTesting
  int flushes = 0;

  /// The session of this page's day as the store holds it now, read once
  /// every change made so far has had its turn, also one made on an
  /// earlier opening of this page. Throws if it cannot be read.
  ///
  /// The view the page draws from is rebuilt a moment after a write, so it
  /// can be a change behind. What is checked before a workout is locked
  /// must not be.
  Future<WorkoutSession?> storedSession([String? sessionId]) async {
    final store = ref.read(localStoreProvider);
    await _writes.settled(day);
    // The workout the page showed when he tapped, by its id, so a day that
    // holds more than one never checks one and finishes another.
    final id = sessionId ?? state.value?.session?.id ?? key.sessionId;
    if (id == null) return store.workouts.readSession(store.ownerId, day);
    final session = await store.workouts.readSessionById(id);
    // Only this owner's workout of this page's day.
    if (session == null ||
        session.day != day ||
        session.ownerId != store.ownerId) {
      return null;
    }
    return session;
  }

  /// The store, read now. See [_write].
  WorkoutRepository get _workouts => ref.read(localStoreProvider).workouts;

  /// The three changes to a set name the workout the set is in, by
  /// [sessionId], as the page drew it: the day can show another by the time
  /// he types, and a change that fails is kept for the workout it was made
  /// in. Without it, the one this view model holds.
  Future<bool> setReps(String setId, int? reps, {String? sessionId}) {
    final workouts = _workouts;
    return _write(
      () => workouts.setReps(setId, reps),
      change: SetChange.reps(setId),
      sessionId: sessionId,
    );
  }

  Future<bool> setWeight(String setId, double? weightLb, {String? sessionId}) {
    final workouts = _workouts;
    return _write(
      () => workouts.setWeight(setId, weightLb),
      change: SetChange.weight(setId),
      sessionId: sessionId,
    );
  }

  Future<bool> setTicked(
    String setId, {
    required bool ticked,
    String? sessionId,
  }) {
    final workouts = _workouts;
    return _write(
      () => workouts.setTicked(setId, ticked: ticked),
      change: SetChange.tick(setId),
      sessionId: sessionId,
    );
  }

  /// Adds one set under [exercise]'s rows, with the same target as its
  /// last set. True if the store was reached; the store adds nothing to
  /// an exercise that already has [maxSets] rows.
  ///
  /// It takes its turn behind every change already made, like a change to
  /// a set.
  Future<bool> addSet(SessionExercise exercise, {bool warmUp = false}) {
    final workouts = _workouts;
    final setId = ref.read(eventIdProvider)();
    return _write(
      () => workouts.addSet(exercise.id, setId: setId, warmUp: warmUp),
      change: rowsChange(exercise.id),
    );
  }

  /// Removes a set he added, if nothing is entered in it, and says what
  /// became of it.
  ///
  /// It takes its turn behind every change already made. So if he typed
  /// in the row a moment before, that is stored first, the store then
  /// finds the row is not empty, and nothing is removed. What the store
  /// cannot know is a change to the row that failed to be stored: the queue
  /// knows that, and the store is then not asked.
  Future<SetRemoval> removeSet(SessionExercise exercise, String setId) async {
    final workouts = _workouts;
    final writes = _writes;
    final sessionId = state.value?.session?.id;
    writes.removing.value = <String>{...writes.removing.value, setId};
    var removed = false;
    final reached = await _write(() async {
      // What he typed in the row a moment before the tap has its answer now.
      // Where it did not save, the store holds an empty row and would remove
      // it, and with it the place for what he typed.
      final failed = writes.failed(sessionId);
      if (failed.contains(SetChange.reps(setId)) ||
          failed.contains(SetChange.weight(setId))) {
        return;
      }
      removed = await workouts.removeSet(setId);
    }, change: removalChange(setId));
    if (removed) {
      writes.forget(SetChange.of(setId));
    } else {
      writes.removing.value = <String>{...writes.removing.value}..remove(setId);
    }
    if (!reached) return SetRemoval.failed;
    return removed ? SetRemoval.removed : SetRemoval.kept;
  }

  /// The exercises he can add to [session], named for the equipment of his
  /// plan. Throws if the library or the plan cannot be read.
  Future<List<ExerciseChoice>> exercisesToAdd(WorkoutSession session) async {
    final store = ref.read(localStoreProvider);
    // A previous failure can still be cached after storage recovers.
    // A new Add exercise tap retries just the failed reads. Leave any
    // in-flight lookup alone and never create a plan for a private workout.
    final libraryState = ref.read(workoutLibraryProvider);
    if (libraryState.hasError && !libraryState.isLoading) {
      ref.invalidate(workoutLibraryProvider);
    }
    if (!session.isOwn) {
      final planState = ref.read(workoutPlanProvider);
      if (planState.hasError && !planState.isLoading) {
        ref.invalidate(workoutPlanProvider);
      }
    }
    // A private workout uses the stored equipment preference when it can.
    // Its picker does not create a plan.
    final (library, plan) = await (
      ref.read(workoutLibraryProvider.future),
      session.isOwn
          ? store.workouts.readPlan(store.ownerId)
          : ref.read(workoutPlanProvider.future),
    ).wait;
    final equipment = plan?.equipment ?? WorkoutPlan.defaultEquipment;
    return exerciseChoices(
      <ListedMovement>[
        for (final movement in library.movements)
          (
            id: movement.id,
            name: library.nameFor(movement.id, equipment),
            pattern: movement.pattern,
            muscles: movement.muscles,
            weightMode: library.weightModeOf(movement.id, equipment),
          ),
      ],
      inProgram: movementsOf(library.days),
      inWorkout: notOffered(library, session),
    );
  }

  /// Adds one exercise under the last one of [session], with the sets, reps
  /// and rest he picked, and says what became of it.
  ///
  /// The session takes its own copy of the exercise, as it does of the
  /// plan's when it is started: the name and whether a set needs a weight,
  /// both as [choice] showed them to him, and a prescription written as the
  /// program writes one.
  ///
  /// It takes its turn behind every change already made.
  Future<ExerciseAdd> addExercise(
    WorkoutSession session, {
    required LocalStore store,
    required ExerciseChoice choice,
    required int sets,
    required int reps,
    required int restSeconds,
  }) async {
    // All of it taken from the ref before the first wait: see [_write].
    if (!ref.mounted ||
        !identical(ref.read(localStoreProvider), store) ||
        session.ownerId != store.ownerId) {
      return ExerciseAdd.refused;
    }
    final writes = ref.read(workoutWritesProvider);
    final newId = ref.read(eventIdProvider);
    final prescription = addedPrescription(
      sets: sets,
      reps: reps,
      restSeconds: restSeconds,
    );
    final asked = parseSets(prescription)!;
    final exercise = SessionExercise(
      id: newId(),
      // The store gives it its place.
      position: session.exercises.length,
      movementId: choice.movementId,
      name: choice.name,
      prescription: prescription,
      measure: asked.measure,
      weightMode: choice.weightMode,
      restBaseSeconds: restBaseFor(prescription),
      sets: <SessionSet>[
        for (var i = 0; i < asked.count; i++)
          SessionSet(id: newId(), position: i, target: asked.targets[i]),
      ],
      added: true,
    );
    var added = false;
    final reached = await writes.add(day, () async {
      if (!writes._storeIsCurrent()) return;
      added = await store.workouts.addExercise(
        session.id,
        exercise,
        ownerId: store.ownerId,
      );
    }, sessionId: session.id);
    if (!reached) return ExerciseAdd.failed;
    return added ? ExerciseAdd.added : ExerciseAdd.refused;
  }

  /// Removes an exercise he added, if nothing is entered in it, and says
  /// what became of it. Like [removeSet], it takes its turn behind every
  /// change already made.
  ///
  /// It is in the queue from the tap, so it has its turn also if he leaves
  /// the page first. What the store cannot know is that something he typed
  /// in the exercise could not be stored: it would find it empty and take
  /// away the place for it. So [nothingUnsaved] is asked when the turn
  /// comes, and if it says no the exercise is kept.
  ///
  /// The page forgets what he typed when he leaves it, so a change made on
  /// an earlier opening is asked after here ([WorkoutWrites.failed]): if it
  /// could not be stored, the exercise is kept and the answer is
  /// [ExerciseRemoval.failed], so that he is told.
  Future<ExerciseRemoval> removeExercise(
    SessionExercise exercise, {
    required LocalStore store,
    required String sessionId,
    required Future<bool> Function() nothingUnsaved,
  }) async {
    bool removableIn(WorkoutSession? session) =>
        session != null &&
        session.id == sessionId &&
        session.ownerId == store.ownerId &&
        session.day == day &&
        !session.finished &&
        session.exercises.any(
          (row) =>
              row.id == exercise.id &&
              row.movementId == exercise.movementId &&
              row.canBeRemoved,
        );
    if (!ref.mounted ||
        !identical(ref.read(localStoreProvider), store) ||
        !exercise.canBeRemoved ||
        !removableIn(ref.read(_selectedSession).value) ||
        ref.read(exercisesLeavingProvider).contains(exercise.id)) {
      return ExerciseRemoval.kept;
    }
    final writes = ref.read(workoutWritesProvider);
    final workouts = store.workouts;
    final alerts = _alerts;
    final leaving = ref.read(exercisesLeavingProvider.notifier);
    leaving._add(exercise.id);
    final changes = <String>{
      for (final set in exercise.sets) ...<String>[
        SetChange.reps(set.id),
        SetChange.weight(set.id),
        SetChange.tick(set.id),
      ],
    };
    var removed = false;
    var lost = false;
    final reached = await writes.add(day, () async {
      if (!await nothingUnsaved() || !writes._storeIsCurrent()) return;
      lost = writes.failed(sessionId).any(changes.contains);
      if (lost) return;
      // The queue can outlive the page. Check the source after earlier writes
      // settle, without reading a disposed or repurposed view model.
      final current = await workouts.readSessionById(sessionId);
      if (!writes._storeIsCurrent() || !removableIn(current)) return;
      removed = await workouts.removeExercise(exercise.id);
    }, sessionId: sessionId);
    // The notifier can now belong to a new store with the same IDs.
    if (!removed && writes._storeIsCurrent()) leaving._stays(exercise.id);
    if (!reached || lost) return ExerciseRemoval.failed;
    if (!removed) return ExerciseRemoval.kept;
    writes._rests.remove(exercise.id);
    // A rest that was running for it goes with it, and its alert too.
    if (writes._storeIsCurrent()) unawaited(alerts.sync());
    return ExerciseRemoval.removed;
  }

  /// What he can put in [exercise]'s place: the seed's alternates for it,
  /// and, if it was swapped in, the lifts of today's plan this session no
  /// longer holds, first. Throws if the plan or the program cannot be read
  /// within three seconds.
  Future<List<SwapGroup>> swapsFor(
    WorkoutSession session,
    SessionExercise exercise,
  ) async {
    // A paused plan provider may still expose the previous equipment.
    // Read the store once. Reading here never creates a plan.
    final store = ref.read(localStoreProvider);
    const limit = Duration(seconds: 3);
    final (library, plan) = await (
      ref.read(workoutLibraryProvider.future).timeout(limit),
      store.workouts.readPlan(store.ownerId).timeout(limit),
    ).wait;
    final equipment = plan?.equipment ?? WorkoutPlan.defaultEquipment;
    // A changed plan must not reinterpret a started workout. Check only
    // lifts still on the plan: a swap can deliberately use other equipment.
    // The handling of a mismatch waits on 2026-12-30-swap-equipment-source.
    final plannedIds = <String>{
      for (final day in library.days)
        if (day.day == session.planDay)
          for (final e in day.exercises) e.movementId,
    };
    for (final e in session.exercises) {
      if (!plannedIds.contains(e.movementId)) continue;
      if (library.nameFor(e.movementId, equipment) != e.name ||
          (e.measure != SetMeasure.tick &&
              library.weightModeOf(e.movementId, equipment) != e.weightMode)) {
        throw StateError('Equipment differs from the started workout');
      }
    }
    final planned = plannedLiftOf(library, session, exercise);
    return <SwapGroup>[
      if (planned != null)
        SwapGroup(
          title: backToThePlan,
          note: 'The lift the plan has here today.',
          lifts: <SwapLift>[
            SwapLift(
              movementId: planned,
              name: library.nameFor(planned, equipment),
              weightMode: library.weightModeOf(planned, equipment),
            ),
          ],
        ),
      ...alternatesFor(
        library,
        exercise.movementId,
        equipment,
        measure: exercise.measure,
        without: notOffered(library, session, exercise),
      ),
    ];
  }

  /// Puts [lift] in [exercise]'s place for this session only. What became of
  /// it is in [WorkoutWrites.picks], which closes the rows until then; true
  /// if it was put there.
  ///
  /// It takes its turn behind every change already made, on this page or on
  /// an earlier opening of it. Each of those has its answer by then: what he
  /// typed a moment before is stored, and then keeps the lift as it is; or
  /// it could not be stored, and keeps the lift too, since its row would go
  /// and what he typed with it. The rows are those the store holds at that
  /// moment: he may have added one since he tapped "Alt".
  Future<bool> swap(SessionExercise exercise, SwapLift lift) async {
    final store = ref.read(localStoreProvider);
    final writes = _writes;
    final newId = ref.read(eventIdProvider);
    final library = ref.read(workoutLibraryProvider).value;
    final sessionId = state.value?.session?.id;
    SwapPick pick(SwapState state) => SwapPick(
      sessionId: sessionId,
      movementId: lift.movementId,
      name: lift.name,
      state: state,
    );
    final mine = pick(SwapState.onItsWay);
    writes._pick(exercise.id, mine);
    var swapped = false;
    await _write(() async {
      if (sessionId == null) return;
      final now = await store.workouts.readSessionById(sessionId);
      if (now == null || now.ownerId != store.ownerId || now.day != day) return;
      final failed = writes.failed(sessionId);
      final kept = now.exercises
          .where((SessionExercise e) => e.id == exercise.id)
          .expand((SessionExercise e) => e.sets)
          .any((SessionSet set) => SetChange.of(set.id).any(failed.contains));
      if (library == null || kept) return;
      // A pick on another row can have reached the store since this list
      // opened. Do not lose either way back to the plan.
      if (lift.movementId != plannedLiftOf(library, now, exercise) &&
          notOffered(library, now, exercise).contains(lift.movementId))
        return;
      swapped = await store.workouts.swapExercise(
        exercise.id,
        lift,
        newId: newId,
      );
    });
    // A pick made after this one speaks for itself.
    if (identical(writes.picks.value[exercise.id], mine)) {
      writes._pick(
        exercise.id,
        pick(swapped ? SwapState.made : SwapState.notMade),
      );
    }
    return swapped;
  }

  /// Moves the block that holds the exercise [id], wherever it stands now,
  /// to [to], a place among the blocks of [exerciseBlocks] counted from 0. A
  /// block is one exercise, or the two lifts of the superset together (record
  /// `2026-12-05-reorder-exercises`, choice A). True if the new order is
  /// stored. It is named by the exercise and not by its place: while he drags
  /// a row, the order shown can go back to the last one that was stored.
  ///
  /// The page shows the new order at once ([WorkoutWrites.orders]). It takes
  /// its turn behind every change already made, like a change to a set. If it
  /// cannot be stored, the page goes back to the last order that was.
  Future<bool> moveBlock(WorkoutSession session, String id, int to) {
    if (session.finished ||
        session.day != day ||
        session.ownerId != ref.read(localStoreProvider).ownerId ||
        (key.sessionId != null && session.id != key.sessionId)) {
      return Future<bool>.value(false);
    }
    final from = exerciseBlocks(
      session,
    ).indexWhere((block) => block.any((e) => e.id == id));
    if (from < 0) return Future<bool>.value(false);
    final order = orderWithBlockMoved(session, from, to);
    final previous = _idsOf(session);
    if (listEquals(order, previous)) return Future<bool>.value(true);
    final workouts = _workouts;
    final writes = _writes;
    final sessionId = session.id;
    writes.askOrder(sessionId, order, previous);
    return _write(
      () async {
        if (!await workouts.reorderExercises(sessionId, order)) {
          throw StateError('The store took no new order.');
        }
      },
      change: orderChange,
      sessionId: sessionId,
    ).then((bool stored) {
      writes.orderAnswered(sessionId, order, stored: stored);
      return stored;
    });
  }

  /// Where [exercise]'s rest timer stands as far as this page knows: the
  /// last change made here, or else what the store holds.
  ///
  /// Each change is worked out from the one before it. The page is redrawn
  /// from the store a moment after a change is written, so two quick taps
  /// on "+15" would otherwise both start from the same old value and add
  /// 15 seconds once.
  _Rest _restOf(SessionExercise exercise) =>
      _rest[exercise.id]?.current ??
      _Rest(
        base: exercise.restBaseSeconds,
        endsAtUtc: exercise.restEndsAtUtc,
        pausedSeconds: exercise.restPausedSeconds,
      );

  /// Starts the rest timer, or carries on a paused one. A timer that ran
  /// out starts again from its full length.
  Future<bool> startRest(SessionExercise exercise) {
    final now = ref.read(clockProvider).now().toUtc();
    final current = _restOf(exercise);
    final rest = current.at(now);
    if (rest.running) return Future<bool>.value(true);
    final left = rest.over || rest.left <= 0 ? current.base : rest.left;
    return _setRest(
      exercise,
      _Rest(
        base: current.base,
        endsAtUtc: now.add(Duration(seconds: left)),
      ),
      // The one moment he may be asked to allow the alert, and then only
      // if he was never asked before: see [RestAlertKeeper].
      started: true,
    );
  }

  /// Stops a running rest timer where it stands.
  Future<bool> pauseRest(SessionExercise exercise) {
    final now = ref.read(clockProvider).now().toUtc();
    final current = _restOf(exercise);
    final rest = current.at(now);
    if (!rest.running) return Future<bool>.value(true);
    return _setRest(
      exercise,
      _Rest(base: current.base, pausedSeconds: rest.left),
    );
  }

  /// Puts the rest timer back to its full length, not running.
  Future<bool> resetRest(SessionExercise exercise) =>
      _setRest(exercise, _Rest(base: _restOf(exercise).base));

  /// Makes the rest [seconds] longer, or shorter when negative, within
  /// 15 seconds to 10 minutes. A running timer moves by as much as its
  /// full length did; a timer that is not running goes back to its new
  /// full length.
  ///
  /// At either limit the full length does not change, and neither does a
  /// running timer. The prototype's `timerAdj` moves a running timer by
  /// the 15 seconds anyway, so a tap on "+15" at ten minutes makes this
  /// rest longer than ten minutes; that is not carried over.
  Future<bool> adjustRest(SessionExercise exercise, int seconds) {
    final current = _restOf(exercise);
    final base = (current.base + seconds).clamp(minRestSeconds, maxRestSeconds);
    final now = ref.read(clockProvider).now().toUtc();
    if (!current.at(now).running) return _setRest(exercise, _Rest(base: base));
    return _setRest(
      exercise,
      _Rest(
        base: base,
        endsAtUtc: current.endsAtUtc!.add(
          Duration(seconds: base - current.base),
        ),
      ),
    );
  }

  /// Stores the timer whole, then has the phone's alert follow it: one
  /// alert for a running timer, at the stored instant it reaches zero, and
  /// none for a timer that is paused or put back.
  Future<bool> _setRest(
    SessionExercise exercise,
    _Rest rest, {
    bool started = false,
  }) {
    final timer = _rest.putIfAbsent(
      exercise.id,
      () => _TimerWrites(state.value?.session?.id),
    );
    timer.current = rest;
    final workouts = _workouts;
    // Taken now: by the time the write has had its turn he may have left
    // the page. See [_write].
    final alerts = _alerts;
    return _write(
      () => workouts.setRest(
        exercise.id,
        baseSeconds: rest.base,
        endsAtUtc: rest.endsAtUtc,
        pausedSeconds: rest.pausedSeconds,
      ),
    ).then((bool saved) {
      // What could not be stored is not what the timer is: go back to
      // what the store holds.
      if (saved) {
        timer.stored = rest;
      } else if (identical(timer.current, rest)) {
        timer.current = timer.stored;
      }
      // From what the store holds now, whether or not this change reached
      // it. Not waited for: the phone's prompt can stay open for as long
      // as he likes, and the timer is stored either way.
      unawaited(alerts.sync(mayAsk: started && saved));
      return saved;
    });
  }

  /// Finishes the session on this page. It checks the Workout box of the
  /// day the session was started on, also after midnight. Finishing twice
  /// records one completion. Returns false if it could not be saved.
  ///
  /// One exception (record `2026-12-05-rest-day-activity`, choice A): the
  /// fourth day's workout ([WorkoutSession.fourthDayWorkout], read from
  /// the session's own copy) checks no box while his plan has the fourth
  /// day off. For that workout alone the plan is read, as the store holds
  /// it when the finish has its turn; if it cannot be read, nothing is
  /// finished and the page says it did not save. Every other workout
  /// finishes from its own copy and the day's boxes, and reads nothing
  /// else.
  ///
  /// It takes its turn behind every change already made to the session,
  /// on this page or on an earlier opening of it, whether or not those
  /// were stored: a write that fails does not stop the ones after it. So the page asks for this only once every set change he made is
  /// stored, and after checking [storedSession] (`_finish` in
  /// `workout_page.dart`). The page is what knows which boxes he typed in,
  /// and it forgets them when he leaves, as the boxes then show what is
  /// stored.
  ///
  /// A workout named by [sessionId] is finished only if it is this owner's,
  /// of this page's day, and, on a page opened by an id, the one the page
  /// was opened by. [tappedAt] is when he tapped Finish, here or with
  /// "Finish now" on Train; without it, now.
  Future<bool> finish([String? sessionId, DateTime? tappedAt]) async {
    // The finish time is the moment of the tap, not the moment its turn
    // comes behind the writes still queued.
    final now = tappedAt ?? ref.read(clockProvider).now();
    // Everything is taken now, before any wait: he may leave the page and
    // this view model be let go while the finish waits its turn. One store
    // is checked and written.
    final store = ref.read(localStoreProvider);
    final workouts = store.workouts;
    final alerts = _alerts;
    final shown = state.value?.session;
    // The workout that was checked before the finish, by its id.
    final id = sessionId ?? shown?.id;
    if (id == null) return false;
    if (key.sessionId != null && key.sessionId != id) return false;
    final finishing = _writes.finishing;
    finishing.value = <String>{...finishing.value, id};
    // Known by name, so a finish that fails after he left the page is said
    // on the next one.
    final saved = await _write(
      () async {
        final target = sessionId == null
            ? shown
            : await workouts.readSessionById(id);
        if (target == null ||
            target.day != day ||
            target.ownerId != store.ownerId) {
          throw StateError('Not a workout of this page.');
        }
        final plan = target.fourthDayWorkout
            ? await workouts.readPlan(store.ownerId)
            : null;
        await workouts.finishSession(
          id,
          now,
          restDay: plan != null && !plan.fourthDay,
        );
      },
      change: finishChange,
      sessionId: id,
    );
    if (!saved) {
      finishing.value = finishing.value.difference(<String>{id});
    }
    if (saved) _writes._rests.removeWhere((_, timer) => timer.sessionId == id);
    // A rest left running stops with the workout, and its alert with it.
    unawaited(alerts.sync());
    if (saved && ref.mounted) {
      // The tap read the clock; make the day on screen agree with it.
      ref.read(todayDateProvider.notifier).refresh();
    }
    return saved;
  }
}

/// The heading over the plan's own lift in the list of swaps.
const String backToThePlan = 'Today\u2019s plan';

/// The movements no swap offers in [session]: those it holds, so none stands
/// in it twice, and those the program has on its plan day, also one he has
/// swapped out. Each of those has its own place, which can then always get
/// it back.
Set<String> notOffered(
  WorkoutLibrary? library,
  WorkoutSession session, [
  SessionExercise? exercise,
]) {
  final blocked = session.movementIds;
  if (library == null || session.program != WorkoutLibrary.program) {
    return blocked;
  }
  for (final workout in library.days) {
    if (workout.day != session.planDay) continue;
    blocked.addAll(workout.exercises.map((e) => e.movementId));
    if (exercise == null) break;
    // Until the original-movement column is available, hold only a
    // combination that would make two missing originals indistinguishable.
    final options = swapAlternates[exercise.movementId];
    if (options != null) {
      for (final id in options.values.expand((ids) => ids)) {
        if (!blocked.contains(id) &&
            canKeepPrescription(exercise.measure, id) &&
            _original(workout, session, exercise, id) == null) {
          blocked.add(id);
        }
      }
    }
    break;
  }
  return blocked;
}

/// Reconstruct the original from immutable prescription text and the
/// seed's permitted replacements. Never use a mutable display position.
String? plannedLiftOf(
  WorkoutLibrary library,
  WorkoutSession session,
  SessionExercise exercise,
) {
  if (session.program != WorkoutLibrary.program ||
      exercise.measure != SetMeasure.reps)
    return null;
  for (final workout in library.days) {
    if (workout.day == session.planDay) {
      return _original(workout, session, exercise, exercise.movementId);
    }
  }
  return null;
}

/// Match each substituted row to a different missing lift. Repeatedly
/// remove a forced match from the remaining rows. A tie is not evidence:
/// return nothing if any row in this prescription group is ambiguous.
String? _original(
  PlannedWorkout workout,
  WorkoutSession session,
  SessionExercise exercise,
  String replacement,
) {
  final reserved = {for (final e in workout.exercises) e.movementId};
  if (reserved.contains(replacement)) return null;
  final rows = {
    for (final row in session.exercises)
      if (row.prescription == exercise.prescription)
        row.id: row.id == exercise.id ? replacement : row.movementId,
  };
  final reachable = {
    for (final e in workout.exercises)
      if (e.prescription == exercise.prescription &&
          !rows.containsValue(e.movementId))
        e.movementId: swapDestinations(e.movementId, reserved),
  };
  final choices = {
    for (final row in rows.entries)
      if (!reserved.contains(row.value))
        row.key: {
          for (final e in reachable.entries)
            if (e.value.contains(row.value)) e.key,
        },
  };
  String? original;
  while (choices.isNotEmpty) {
    final certain = choices.entries
        .where((e) => e.value.length == 1)
        .firstOrNull;
    if (certain == null) return null;
    final lift = certain.value.single;
    if (certain.key == exercise.id) original = lift;
    choices.remove(certain.key);
    for (final options in choices.values) {
      options.remove(lift);
    }
  }
  return original;
}

/// Writes run in order but can finish before the edited row is redrawn.
/// A failed tap falls back to the last successful write, even on a stale row.
class _TimerWrites {
  _TimerWrites(this.sessionId);
  final String? sessionId;
  _Rest? current;
  _Rest? stored;
}

class _Rest {
  const _Rest({required this.base, this.endsAtUtc, this.pausedSeconds});

  final int base;
  final DateTime? endsAtUtc;
  final int? pausedSeconds;

  RestState at(DateTime nowUtc) => restStateAt(
    nowUtc,
    baseSeconds: base,
    endsAtUtc: endsAtUtc,
    pausedSeconds: pausedSeconds,
  );
}
