import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../today/domain/completion_event.dart';
import '../../today/presentation/today_view_model.dart' show doneByDayProvider;
import '../application/rest_alert_keeper.dart';
import '../data/workout_library.dart';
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

  /// A day with a session opens the workout page.
  bool get opens => planDay.isTrain;

  /// Whether Train lists this day's workouts one by one, each opened by
  /// its id (F39, the maintainer's decision D12): a day with more than one,
  /// past days included, and a day the plan does not train that holds one.
  /// Two on one day come only from his other phone or the signed-out
  /// profile (W1).
  bool get listsWorkouts =>
      sessions.length > 1 || (sessions.length == 1 && !planDay.isTrain);

  /// Nothing to do on this day: drawn muted.
  bool get dim => !planDay.isTrain;
}

/// Everything Train shows.
class TrainView {
  const TrainView({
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
  });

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
}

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
    final todaySession = await ref.watch(sessionForDayProvider(date).future);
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

    TrainDay dayOf(LocalDate day) {
      final planDay = library.dayFor(plan, day);
      final label = planDayLabel(planDay, plan);
      return TrainDay(
        date: day,
        planDay: planDay,
        title: label.title,
        detail: label.detail,
        done: doneByDay[day]?.contains(DayItems.workout) ?? false,
        isToday: day == date,
        sessions: <WorkoutSummary>[
          for (final s in sessionsByDay[day] ?? const <WorkoutSession>[])
            s.summary,
        ],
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

    final String status;
    if (today.done) {
      status = 'Workout complete';
    } else if (today.planDay.isRest) {
      status = 'Rest day';
    } else if (today.planDay.isTrain) {
      status = 'Ready to train';
    } else {
      status = 'Nothing finished yet today';
    }

    final String? message;
    switch (today.planDay.kind) {
      case PlanDayKind.train:
        message = null;
      case PlanDayKind.rest:
        // The prototype shows the rest day's own line from the program.
        final rest = today.planDay.workout!.exercises;
        message = rest.isEmpty
            ? 'Sabbath.'
            : 'Sabbath. ${rest.first.prescription}';
      case PlanDayKind.off:
        message = 'Rest day. The optional 4th training day is off.';
      case PlanDayKind.before:
        message = 'Your plan starts ${heroDateLine(plan.start)}.';
      case PlanDayKind.over:
        // The calendar has run past the plan. It says nothing about what
        // he logged: the words are the maintainer's (2026-11-20).
        message = 'You have reached the end of this plan.';
    }

    return TrainView(
      today: today,
      status: status,
      message: message,
      week: <TrainDay>[for (final day in weekDays) dayOf(day)],
      todaySession: todaySession,
      todaySessions: todaySessions,
      earlier: earlier,
      later: later,
      carriedOver: carriedOver,
      durable: store.workouts.durable,
    );
  }

  /// Discards [session], a workout begun on an earlier day and not
  /// finished, once he has confirmed it on the "Workout in progress" card
  /// (record `2026-12-05-workout-never-finished`, choice A): it is deleted
  /// with every set of it, and no box changes. True if the store was
  /// reached; the store deletes nothing of a workout that is finished.
  ///
  /// It takes its turn behind every change to that session still on its
  /// way to the store, as a change made on the workout page does, so no
  /// change he made there comes after it. A rest left running in it goes
  /// with it, and the phone's alert follows.
  Future<bool> discard(WorkoutSession session) async {
    // Taken from the ref before the first wait, as the workout page does.
    final workouts = ref.read(localStoreProvider).workouts;
    final writes = ref.read(workoutWritesProvider);
    final alerts = ref.read(restAlertKeeperProvider);
    final discarding = ref.read(workoutBeingDiscardedProvider.notifier);
    discarding.set(session.id);
    try {
      final saved = await writes.add(session.day, () async {
        // What of it could not be stored is gone with it.
        if (await workouts.discardSession(session.id)) {
          writes.discarded(session.id);
        }
      });
      unawaited(alerts.sync());
      return saved;
    } finally {
      discarding.set(null);
    }
  }

  /// Loads again after an error: everything [build] reads is read again,
  /// today's session among it. A provider that failed keeps its error
  /// until it is asked again.
  Future<void> retry() async {
    ref.invalidate(workoutLibraryProvider);
    ref.invalidate(workoutPlanProvider);
    ref.invalidate(doneByDayProvider);
    ref.invalidate(sessionForDayProvider(ref.read(todayDateProvider)));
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
