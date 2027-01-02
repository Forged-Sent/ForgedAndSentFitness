import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/event_id.dart';
import '../../../core/local_date.dart';
import '../../today/domain/completion_event.dart';
import '../../today/presentation/today_view_model.dart' show doneByDayProvider;
import '../application/rest_alert_keeper.dart';
import '../data/workout_library.dart';
import '../domain/week_order.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';
import 'workout_view_model.dart';

/// One line of Train: a day, what the plan holds for it, and whether its
/// workout is done.
class TrainDay {
  const TrainDay({
    required this.date,
    required this.planDay,
    required this.title,
    required this.detail,
    required this.done,
    required this.isToday,
    this.sessions = const <WorkoutSummary>[],
    this.own = const <WorkoutSummary>[],
    this.hasSession = false,
    this.hasOptionalSession = false,
    this.movedFrom,
    this.heldOn,
    this.moveBar,
  });

  final LocalDate date;
  final PlanDay planDay;

  /// The session's title, or what the day is instead: "Sabbath", "Rest
  /// day", "Plan starts Monday, November 16", "Plan complete".
  final String title;

  /// "Core · 45 min", "Rest, worship, family", or empty.
  final String detail;

  /// Whether the day's Workout box is checked.
  final bool done;

  final bool isToday;

  /// Every workout stored on this day, in the order they were started.
  final List<WorkoutSummary> sessions;
  final List<WorkoutSummary> own;

  /// Whether a workout was started on the day. It is then what the day
  /// shows and opens, whatever the plan says of the day now.
  final bool hasSession;
  final bool hasOptionalSession;

  /// The day whose session this is, if he traded it here.
  final LocalDate? movedFrom;

  /// The day of this week on which he already started this day's session,
  /// or null ([sessionHeldOn]). The day then offers nothing.
  final LocalDate? heldOn;

  /// Why the day cannot be traded with another, or null if it can.
  final MoveBar? moveBar;

  bool get canMove => moveBar == null;

  /// A day with a session opens the workout page.
  bool get opens =>
      (hasSession && !optionalOff) || (planDay.isTrain && heldOn == null);

  /// Today the optional workout has its own control on the card. On a
  /// later day a saved session is reachable through its week row.
  bool get optionalOff =>
      isToday && planDay.kind == PlanDayKind.off && heldOn == null;

  /// Whether Train lists this day's workouts one by one, each opened by
  /// its id (F39, the maintainer's decision D12): a day with more than one,
  /// past days included, and a day the plan does not train that holds one.
  /// Two on one day come only from his other phone or the signed-out
  /// profile (W1).
  bool get listsWorkouts =>
      sessions.length > 1 ||
      (sessions.length == 1 && !planDay.isTrain && !hasOptionalSession);

  /// Nothing to do on this day: drawn muted.
  bool get dim => !opens;
}

/// Everything Train shows.
class TrainView {
  const TrainView({
    required this.store,
    required this.today,
    required this.status,
    required this.message,
    required this.week,
    required this.todaySession,
    this.todaySessions = const <WorkoutSession>[],
    this.earlier = const <TrainDay>[],
    this.later = const <TrainDay>[],
    required this.carriedOver,
    required this.durable,
    required this.seen,
    this.carriedOverSeen,
    this.canReset = false,
  });

  /// A cached view stays visible only while this store is still active.
  final LocalStore store;

  /// Today's line: also the first card on the page.
  final TrainDay today;

  /// "Ready to train", "Workout complete", "Rest day", "Nothing finished
  /// yet today".
  final String status;

  /// What the first card says on a day with no session, for example
  /// "Your plan starts Monday, November 16." Null on a day with one.
  final String? message;

  /// Monday to Sunday of the week that holds today.
  final List<TrainDay> week;

  /// The workout today shows, or null.
  final WorkoutSession? todaySession;

  /// Every workout of today, in the order they were started. More than one
  /// only when one came from his other phone, or from the signed-out
  /// profile (W1; S4a slice 4).
  final List<WorkoutSession> todaySessions;

  /// Every day before this week that holds a workout, oldest first, with
  /// its workouts (F39, D12).
  final List<TrainDay> earlier;

  /// Every day after this week that holds a workout, with its workouts
  /// (D12). Only a phone whose clock is ahead can make one.
  final List<TrainDay> later;

  /// A session started on an earlier day and not finished: the workout
  /// begun before midnight, still open. Null if there is none.
  final WorkoutSession? carriedOver;

  /// False where nothing is kept after the app closes (the web preview).
  final bool durable;

  /// What [week] was worked out from. A trade or a reset is made on the week
  /// he sees, so the store takes it only if it still holds these.
  final WeekSeen seen;

  /// The same for the week of [carriedOver], which can be an earlier one: a
  /// discard is made on it. Null if that week could not be read.
  final WeekSeen? carriedOverSeen;

  /// Whether "Reset week" would put any day back.
  final bool canReset;
}

/// What came of a trade, or of "Reset week".
enum WeekChange {
  stored,

  /// A day can no longer be moved: it is past, or its workout was started.
  refused,

  /// His plan, the order of the week or its workouts are not the ones he
  /// saw any more.
  changed,

  /// It could not be stored, and nothing changed.
  failed,
}

/// What came of a "Discard".
enum DiscardResult {
  discarded,

  /// The workout was finished before the store took the discard. A finished
  /// workout is never deleted.
  finished,

  /// It could not be stored, and the workout is still there.
  failed,
}

/// The last "Discard" that did not happen, and which workout it was for;
/// null once another is asked for, or none failed. It is Train's and not
/// the card's: the card can be gone by the time the store answers, because
/// the workout was finished or the phone's date went back to its day.
final discardProblemProvider =
    NotifierProvider<
      DiscardProblem,
      ({String sessionId, LocalDate day, DiscardResult result})?
    >(DiscardProblem.new);

class DiscardProblem
    extends
        Notifier<({String sessionId, LocalDate day, DiscardResult result})?> {
  @override
  ({String sessionId, LocalDate day, DiscardResult result})? build() {
    // Of one owner: another store's workouts are not spoken of.
    ref.watch(localStoreProvider);
    // And of one day: it is not still there the next morning.
    ref.watch(todayDateProvider);
    return null;
  }

  // ignore: use_setters_to_change_properties
  void set(
    ({String sessionId, LocalDate day, DiscardResult result})? problem,
  ) => state = problem;
}

/// The id of the workout being discarded, from his "Discard" in the
/// question until the store answers; null at any other time. Train opens
/// nothing of that workout meanwhile: neither the card's row nor the row of
/// that workout on its day. Another workout of the same day still opens.
final workoutBeingDiscardedProvider =
    NotifierProvider<WorkoutBeingDiscarded, String?>(WorkoutBeingDiscarded.new);

class WorkoutBeingDiscarded extends Notifier<String?> {
  @override
  String? build() => null;

  // ignore: use_setters_to_change_properties
  void set(String? id) => state = id;

  /// Called once [session] is deleted. Its day stays closed until the
  /// store's own reading of that day no longer gives that workout: the
  /// screens are drawn again a moment after a write, and until then a row
  /// could still open a workout that is gone, and take typing the store
  /// would drop without a word. A reading that fails lets go of the day
  /// too, so that it is not closed for good: the workout itself stays
  /// closed by its id, in [discardedSessionsProvider].
  void releaseOnceGone(WorkoutSession session) {
    ProviderSubscription<AsyncValue<List<WorkoutSession>>>? reading;
    var gone = false;
    reading = ref.listen(sessionsOnDayProvider(session.day), (
      AsyncValue<List<WorkoutSession>>? _,
      AsyncValue<List<WorkoutSession>> now,
    ) {
      if (gone || now.isLoading) return;
      if (now.hasError ||
          !(now.value?.any((s) => s.id == session.id) ?? true)) {
        gone = true;
        if (state == session.id) state = null;
        reading?.close();
      }
    }, fireImmediately: true);
    if (gone) reading.close();
  }
}

/// The ids of the workouts deleted by "Discard" since the app started. A
/// screen may still hold one of them from an earlier reading, above all
/// when the reading after the deletion failed: it shows nothing of it and
/// takes no change to it, whatever [workoutBeingDiscardedProvider] says of
/// its day. An id is never used again, so none is taken out.
final discardedSessionsProvider =
    NotifierProvider<DiscardedSessions, Set<String>>(DiscardedSessions.new);

class DiscardedSessions extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void add(String sessionId) => state = <String>{...state, sessionId};
}

/// Today's personal workouts and earlier unfinished ones in this store.
final trainPersonalWorkoutsProvider = StreamProvider.autoDispose
    .family<List<WorkoutSummary>, LocalStore>((ref, store) {
      final today = ref.watch(todayDateProvider);
      return store.workouts.watchPersonalWorkouts(store.ownerId, today);
    }, retry: (retryCount, error) => null);

/// Presentation state for the Train tab: loading, an error, or the view.
final trainViewModelProvider = AsyncNotifierProvider<TrainViewModel, TrainView>(
  TrainViewModel.new,
  retry: (retryCount, error) => null,
);

class TrainViewModel extends AsyncNotifier<TrainView> {
  @override
  Future<TrainView> build() async {
    final date = ref.watch(todayDateProvider);
    final store = ref.watch(localStoreProvider);
    final library = await ref.watch(workoutLibraryProvider.future);
    final plan = await ref.watch(workoutPlanProvider.future);
    final doneByDay = await ref.watch(doneByDayProvider.future);
    final todaySessions = await ref.watch(sessionsOnDayProvider(date).future);
    final carriedOver = await ref.watch(earlierOpenSessionProvider.future);
    final monday = date.addDays(1 - date.weekday);
    final weekDays = <LocalDate>[for (var i = 0; i < 7; i++) monday.addDays(i)];
    final before = await ref.watch(sessionsBeforeProvider(monday).future);
    final after = await ref.watch(
      sessionsAfterProvider(monday.addDays(6)).future,
    );
    final sessionsByDay = <LocalDate, List<WorkoutSession>>{
      for (final day in weekDays)
        day: day == date
            ? todaySessions
            : await ref.watch(sessionsOnDayProvider(day).future),
    };

    final sessions = <LocalDate, WorkoutSession?>{
      for (final entry in sessionsByDay.entries)
        entry.key: shownWorkout(entry.value),
    };
    final todaySession = sessions[date];
    final stored = await ref.watch(storedWeekOrderProvider(monday).future);
    final order = weekOrderUnder(
      library,
      plan,
      date,
      stored,
      sessions: sessions.values,
    );
    final seen = WeekSeen(plan, stored, started: startedDays(sessions.values));
    // If it cannot be stored now, whoever needs it stored tries again.
    keepWeekOrder(store, library, plan, seen, order).ignore();

    TrainDay dayOf(LocalDate day) {
      final planDay = library.dayFor(plan, day, order);
      final session = sessions[day];
      final optional = planDay.kind == PlanDayKind.off;
      final label = session == null || (optional && day == date)
          ? planDayLabel(planDay, plan)
          : (
              title: session.title,
              detail: optional && session.finished
                  ? 'Finished · Tap to view'
                  : session.minutes > 0
                  ? '${session.sessionType} · ${session.minutes} min'
                  : session.sessionType,
            );
      final done = doneByDay[day]?.contains(DayItems.workout) ?? false;
      final source = order.sourceOf(day);
      final heldOn = session == null
          ? sessionHeldOn(library, plan, day, order, sessions.values)
          : null;
      return TrainDay(
        date: day,
        planDay: planDay,
        title: label.title,
        detail: heldOn == null ? label.detail : heldOnLine(heldOn),
        done: done,
        isToday: day == date,
        sessions: <WorkoutSummary>[
          for (final s in sessionsByDay[day] ?? const <WorkoutSession>[])
            if (!s.isOwn) s.summary,
        ],
        own: [
          for (final s in sessionsByDay[day] ?? const <WorkoutSession>[])
            if (s.isOwn) s.summary,
        ],
        hasSession: session != null,
        hasOptionalSession: optional && (session?.fourthDayWorkout ?? false),
        movedFrom: source == day ? null : source,
        heldOn: heldOn,
        moveBar: moveBarOf(
          day,
          today: date,
          plan: plan,
          kind: planDay.kind,
          // A session he did on another day is not moved to a third.
          started: done || session != null || heldOn != null,
        ),
      );
    }

    final today = dayOf(date);
    // Every day outside this week that holds a workout, each workout listed
    // by its id: nothing he stored is out of Train's reach (F39, D12).
    List<TrainDay> daysOf(List<WorkoutSummary> sessions) {
      final byDay = <LocalDate, List<WorkoutSummary>>{};
      for (final session in sessions) {
        (byDay[session.day] ??= <WorkoutSummary>[]).add(session);
      }
      return <TrainDay>[
        for (final entry in byDay.entries)
          TrainDay(
            date: entry.key,
            planDay: library.dayFor(plan, entry.key),
            title: '',
            detail: '',
            done: false,
            isToday: false,
            sessions: entry.value,
          ),
      ];
    }

    final earlier = daysOf(before);
    final later = daysOf(after);
    final week = <TrainDay>[
      for (var i = 0; i < 7; i++) dayOf(monday.addDays(i)),
    ];

    final String status;
    if (today.done) {
      status = 'Workout complete';
    } else if (today.opens) {
      status = 'Ready to train';
    } else if (today.planDay.isRest) {
      status = 'Rest day';
    } else {
      status = 'Nothing finished yet today';
    }

    final String? message;
    switch (today.planDay.kind) {
      case PlanDayKind.train:
        message = today.heldOn == null
            ? null
            : '${heldOnLine(today.heldOn!)}. It is done once in a week.';
      case PlanDayKind.rest:
        // The prototype shows the rest day's own line from the program.
        final rest = today.planDay.workout!.exercises;
        message = rest.isEmpty
            ? 'Sabbath.'
            : 'Sabbath. ${rest.first.prescription}';
      case PlanDayKind.off:
        message = today.heldOn == null
            ? 'Rest day. The optional 4th training day is off.'
            : '${heldOnLine(today.heldOn!)}. It is done once in a week.';
      case PlanDayKind.before:
        message = 'Your plan starts ${heroDateLine(plan.start)}.';
      case PlanDayKind.over:
        // The calendar has run past the plan. It says nothing about what
        // he logged: the words are the maintainer's (2026-11-20).
        message = 'You have reached the end of this plan.';
    }

    return TrainView(
      store: store,
      today: today,
      status: status,
      message: message,
      week: week,
      todaySession: todaySession,
      todaySessions: todaySessions.where((s) => !s.isOwn).toList(),
      earlier: earlier,
      later: later,
      carriedOver: carriedOver,
      durable: store.workouts.durable,
      seen: seen,
      carriedOverSeen: carriedOver == null || carriedOver.isOwn
          ? null
          : mondayOf(carriedOver.day) == monday
          ? seen
          : await _seenOf(plan, mondayOf(carriedOver.day)),
      canReset:
          order.reset(
            (day) => week.firstWhere((line) => line.date == day).canMove,
          ) !=
          order,
    );
  }

  /// What the store holds of the earlier week that starts on [monday], or
  /// null if it cannot be read. Train is shown all the same.
  Future<WeekSeen?> _seenOf(WorkoutPlan plan, LocalDate monday) async {
    final orderLoading = ref.watch(storedWeekOrderProvider(monday).future);
    final sessionsLoading = Future.wait(
      weekSessionsOf(
        (LocalDate day) => ref.watch(sessionForDayProvider(day).future),
        monday,
      ),
    )..ignore();
    try {
      return WeekSeen(
        plan,
        await orderLoading,
        started: startedDays(await sessionsLoading),
      );
    } catch (_) {
      return null;
    }
  }

  /// Trades the sessions of two days of this week. [seen] is the week the
  /// row he tapped was drawn from ([TrainView.seen]).
  Future<WeekChange> trade(WeekSeen seen, LocalDate a, LocalDate b) => _change(
    seen,
    a,
    (order, canMove) =>
        // A box left open while the week turned names a day of another week.
        a != b &&
            mondayOf(a) == order.monday &&
            mondayOf(b) == order.monday &&
            canMove(a) &&
            canMove(b)
        ? order.trade(a, b)
        : null,
  );

  /// "Reset week": see [WeekOrder.reset]. [day] is any day of the week the
  /// button stands under: rows of last week stay on screen for a moment
  /// after the week has turned.
  /// Refused if there is nothing left it may put back. [seen] is the week
  /// the button was drawn from.
  Future<WeekChange> resetWeek(WeekSeen seen, LocalDate day) =>
      _change(seen, day, (order, canMove) {
        final after = order.reset(canMove);
        return after == order ? null : after;
      });

  /// Changes the order of the week that holds [shown], as it was when he
  /// tapped: [seen] comes from the row or button itself, never from what
  /// this notifier holds by now, which he may not have seen yet. Which days
  /// may still move is worked out when the store takes the change: the day
  /// may have turned since.
  Future<WeekChange> _change(
    WeekSeen seen,
    LocalDate shown,
    WeekOrder? Function(WeekOrder order, bool Function(LocalDate) canMove)
    change,
  ) async {
    // Taken from the ref before the first wait: he may leave the page.
    final store = ref.read(localStoreProvider);
    final clock = ref.read(clockProvider);
    final libraryLoading = ref.read(workoutLibraryProvider.future);
    // Rows of last week, tapped after the week has turned.
    if (mondayOf(ref.read(todayDateProvider)) != mondayOf(shown)) {
      return WeekChange.refused;
    }
    final plan = seen.plan!;
    final doneLoading = ref.read(doneByDayProvider.future);
    final sessionsLoading = Future.wait(
      weekSessionsOf(
        (LocalDate day) => store.workouts.readSession(store.ownerId, day),
        mondayOf(shown),
      ),
    )..ignore();
    try {
      final library = await libraryLoading;
      final doneByDay = await doneLoading;
      // An order brought into line with the workouts already started is
      // stored first, in a step of its own. The store then makes the change
      // only if it still holds that very order and this plan.
      final sessions = await sessionsLoading;
      // No order is worked out from a workout that was not there when he
      // tapped: it can be gone again before the store is asked.
      if (!mapEquals(startedDays(sessions), seen.started)) {
        return WeekChange.changed;
      }
      final kept = await keepWeekOrder(
        store,
        library,
        plan,
        seen,
        weekOrderUnder(library, plan, shown, seen.order, sessions: sessions),
      );
      var asked = false;
      final stored = await store.workouts.changeWeekOrder(
        store.ownerId,
        mondayOf(shown),
        (stored, started) {
          asked = true;
          final order = weekOrderUnder(
            library,
            plan,
            shown,
            stored,
            sessions: const <WorkoutSession?>[],
          );
          final today = LocalDate.of(clock.now());
          // The week on the screen is not this week any more.
          if (mondayOf(today) != mondayOf(shown)) return null;
          return change(
            order,
            (day) =>
                moveBarOf(
                  day,
                  today: today,
                  plan: plan,
                  kind: library.dayFor(plan, day, order).kind,
                  started:
                      started.containsKey(day) ||
                      sessionHeldOn(library, plan, day, order, sessions) !=
                          null ||
                      (doneByDay[day]?.contains(DayItems.workout) ?? false),
                ) ==
                null,
          );
        },
        seen: kept,
      );
      if (stored) return WeekChange.stored;
      // The day may have turned under the page: draw the one it is.
      if (ref.mounted) ref.read(todayDateProvider.notifier).refresh();
      return asked ? WeekChange.refused : WeekChange.changed;
    } catch (_) {
      return WeekChange.failed;
    }
  }

  /// Read the clock at Amen, just as for a program workout. These rows
  /// have no slot in the week and never produce a completion event.
  Future<WorkoutSession> startOwn(String name, LocalStore owner) {
    if (!identical(owner, ref.read(localStoreProvider))) {
      throw StateError('The local profile changed.');
    }
    final at = ref.read(clockProvider).now();
    final id = ref.read(eventIdProvider);
    return owner.workouts.startSession(
      NewSession.own(
        id: id(),
        ownerId: owner.ownerId,
        name: name,
        startedAt: at,
        finishEventId: id(),
      ),
    );
  }

  /// Discards the exact personal session from the confirmation, even if
  /// its row has moved or disappeared while the dialog was open.
  Future<DiscardResult> discardOwn(
    WorkoutSummary summary,
    LocalStore owner,
  ) async {
    if (!ref.mounted ||
        !identical(owner, ref.read(localStoreProvider)) ||
        summary.ownerId != owner.ownerId) {
      return DiscardResult.failed;
    }
    final WorkoutSession? session;
    try {
      session = await owner.workouts.readSessionById(summary.id);
    } catch (_) {
      return DiscardResult.failed;
    }
    if (!ref.mounted ||
        !identical(owner, ref.read(localStoreProvider)) ||
        ref.read(workoutBeingDiscardedProvider) != null) {
      return DiscardResult.failed;
    }
    if (session == null) return DiscardResult.discarded;
    if (!session.isOwn ||
        session.ownerId != owner.ownerId ||
        session.day != summary.day) {
      return DiscardResult.failed;
    }
    if (session.finished) return DiscardResult.finished;
    return _discard(session, null);
  }

  /// Discards [session], a workout begun on an earlier day and not
  /// finished, once he has confirmed it on the "Workout in progress" card
  /// (record `2026-12-05-workout-never-finished`, choice A): it is deleted
  /// with every set of it, and no box changes. The store deletes nothing of
  /// a workout that is finished. What did not happen is kept for Train to
  /// say ([discardProblemProvider]), whatever became of the card.
  ///
  /// It takes its turn behind every change to that session still on its
  /// way to the store, as a change made on the workout page does, so no
  /// change he made there comes after it. A rest left running in it goes
  /// with it, and the phone's alert follows.
  ///
  /// [seen] is the week the card was drawn from
  /// ([TrainView.carriedOverSeen]). A planned discard must match that week.
  Future<DiscardResult> discard(
    WorkoutSession session,
    WeekSeen? seen,
    LocalStore owner,
  ) async {
    if (!ref.mounted ||
        !identical(owner, ref.read(localStoreProvider)) ||
        session.ownerId != owner.ownerId) {
      return DiscardResult.failed;
    }
    final problem = ref.read(discardProblemProvider.notifier)..set(null);
    final result = await _discard(session, seen);
    if (result != DiscardResult.discarded &&
        problem.ref.mounted &&
        identical(problem.ref.read(localStoreProvider), owner)) {
      problem.set((sessionId: session.id, day: session.day, result: result));
    }
    return result;
  }

  Future<DiscardResult> _discard(WorkoutSession session, WeekSeen? seen) async {
    // Taken from the ref before the first wait, as the workout page does.
    final store = ref.read(localStoreProvider);
    final workouts = store.workouts;
    final writes = ref.read(workoutWritesProvider);
    final alerts = ref.read(restAlertKeeperProvider);
    final discarding = ref.read(workoutBeingDiscardedProvider.notifier);
    final discarded = ref.read(discardedSessionsProvider.notifier);
    discarding.set(session.id);
    var refused = false;
    var deleted = false;
    try {
      // The week's order may stand only on this workout: a trade that was
      // lost is worked out again from the workout started under it. It is
      // stored before the workout goes, or the days of that week, a past
      // day among them, would go back to what the plan first gave them.
      // If it cannot be stored nothing is deleted, but the store is asked
      // all the same: the workout may be finished, or gone.
      final from = session.isOwn
          ? null
          : await _weekBeforeDiscard(store, session.day, seen);
      var outcome = DiscardOutcome.weekChanged;
      final saved = await writes.add(session.day, () async {
        outcome = await workouts.discardSession(
          session.id,
          ownerId: store.ownerId,
          seen: from,
        );
        // What of it could not be stored is gone with it.
        if (outcome == DiscardOutcome.discarded) {
          writes.discarded(session.id);
          discarded.add(session.id);
          deleted = true;
        } else {
          refused = true;
        }
      });
      if (refused && !session.isOwn && ref.mounted) ref.invalidateSelf();
      unawaited(alerts.sync());
      if (!saved) return DiscardResult.failed;
      return switch (outcome) {
        // Gone already is what he asked for.
        DiscardOutcome.discarded ||
        DiscardOutcome.gone => DiscardResult.discarded,
        DiscardOutcome.finished => DiscardResult.finished,
        DiscardOutcome.weekChanged => DiscardResult.failed,
      };
    } finally {
      // Deleted: closed until the day is read again without it. Refused
      // or failed: the workout is still there, and open again at once.
      if (deleted) {
        discarding.releaseOnceGone(session);
      } else {
        discarding.set(null);
      }
    }
  }

  Future<WeekSeen?> _weekBeforeDiscard(
    LocalStore store,
    LocalDate day,
    WeekSeen? seen,
  ) async {
    final plan = seen?.plan;
    if (seen == null || plan == null) return null;
    final monday = mondayOf(day);
    try {
      final (library, sessions) = await (
        ref.read(workoutLibraryProvider.future),
        Future.wait(
          weekSessionsOf(
            (LocalDate day) => store.workouts.readSession(store.ownerId, day),
            monday,
          ),
        ),
      ).wait;
      if (!mapEquals(startedDays(sessions), seen.started)) return null;
      return await keepWeekOrder(
        store,
        library,
        plan,
        seen,
        weekOrderUnder(library, plan, monday, seen.order, sessions: sessions),
      );
    } catch (_) {
      return null;
    }
  }

  /// Loads again after an error: everything [build] reads is read again,
  /// today's session among it. A provider that failed keeps its error
  /// until it is asked again.
  Future<void> retry() async {
    ref.invalidate(workoutLibraryProvider);
    ref.invalidate(workoutPlanProvider);
    ref.invalidate(storedWeekOrderProvider);
    ref.invalidate(doneByDayProvider);
    ref.invalidate(sessionForDayProvider);
    final today = ref.read(todayDateProvider);
    ref.invalidate(sessionsBeforeProvider(today.addDays(1 - today.weekday)));
    ref.invalidate(sessionsAfterProvider(today.addDays(7 - today.weekday)));
    for (var i = 0; i < 7; i++) {
      ref.invalidate(
        sessionsOnDayProvider(today.addDays(1 - today.weekday + i)),
      );
    }
    ref.invalidate(earlierOpenSessionProvider);
    ref.invalidateSelf();
    await future.then<void>((_) {}, onError: (Object _) {});
  }
}
