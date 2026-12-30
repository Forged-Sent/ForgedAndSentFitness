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
    this.finishedOptional = false,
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

  /// A previous off day only opens a saved, finished workout.
  final bool finishedOptional;

  bool get opens => planDay.isTrain || finishedOptional;

  /// The optional fourth day while it is off: a rest day whose workout he
  /// may still do (record `2026-12-05-rest-day-activity`, choice A).
  /// Today's card handles starting and reopening today's workout.
  bool get optionalOff => planDay.kind == PlanDayKind.off;

  /// Nothing to do on this day: drawn muted.
  bool get dim => !opens;
}

/// Everything Train shows.
class TrainView {
  const TrainView({
    required this.today,
    required this.status,
    required this.message,
    required this.week,
    required this.todaySession,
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

  /// The session started today, or null.
  final WorkoutSession? todaySession;

  /// A session started on an earlier day and not finished: the workout
  /// begun before midnight, still open. Null if there is none.
  final WorkoutSession? carriedOver;

  /// False where nothing is kept after the app closes (the web preview).
  final bool durable;
}

/// The day of the workout being discarded, from his "Discard" in the
/// question until the store answers; null at any other time. Train opens
/// nothing of that workout meanwhile: neither the card's row nor its day
/// in "Your week".
final workoutBeingDiscardedProvider =
    NotifierProvider<WorkoutBeingDiscarded, LocalDate?>(
      WorkoutBeingDiscarded.new,
    );

class WorkoutBeingDiscarded extends Notifier<LocalDate?> {
  @override
  LocalDate? build() => null;

  // ignore: use_setters_to_change_properties
  void set(LocalDate? day) => state = day;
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
    final carriedOver = await ref.watch(earlierOpenSessionProvider.future);

    // Only look up earlier optional days in the displayed week. Finishing
    // on a rest day leaves no completion event to find in doneByDay.
    final monday = date.addDays(1 - date.weekday);
    final finishedOptional = <LocalDate, String>{};
    for (var i = 0; i < date.weekday - 1; i++) {
      final day = monday.addDays(i);
      if (library.dayFor(plan, day).kind != PlanDayKind.off) continue;
      final saved = await ref.watch(sessionForDayProvider(day).future);
      if (saved != null && saved.finished && saved.fourthDayWorkout) {
        finishedOptional[day] = saved.title;
      }
    }

    TrainDay dayOf(LocalDate day) {
      final planDay = library.dayFor(plan, day);
      final label = planDayLabel(planDay, plan);
      return TrainDay(
        date: day,
        planDay: planDay,
        title: finishedOptional[day] ?? label.title,
        detail: finishedOptional.containsKey(day)
            ? 'Finished · Tap to view'
            : label.detail,
        finishedOptional: finishedOptional.containsKey(day),
        done: doneByDay[day]?.contains(DayItems.workout) ?? false,
        isToday: day == date,
      );
    }

    final today = dayOf(date);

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
      week: <TrainDay>[for (var i = 0; i < 7; i++) dayOf(monday.addDays(i))],
      todaySession: todaySession,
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
    discarding.set(session.day);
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
    ref.invalidate(sessionForDayProvider);
    ref.invalidate(earlierOpenSessionProvider);
    ref.invalidateSelf();
    await future.then<void>((_) {}, onError: (Object _) {});
  }
}
