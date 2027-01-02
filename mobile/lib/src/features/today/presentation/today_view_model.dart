import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/event_id.dart';
import '../../../core/local_date.dart';
import '../../devotional/data/devotional_library.dart';
import '../../devotional/domain/devotional.dart';
import '../../workout/data/workout_library.dart';
import '../../workout/domain/week_order.dart' show mondayOf;
import '../../workout/domain/workout_plan.dart';
import '../../workout/domain/workout_session.dart' show WorkoutSummary;
import '../../workout/presentation/workout_view_model.dart'
    show
        canTrainTodayProvider,
        dayWithoutWorkoutProvider,
        sessionForDayProvider,
        sessionHeldOn,
        sessionsAfterProvider,
        sessionsBeforeProvider,
        storedPlanProvider,
        storedWeekOrderProvider,
        weekOrderUnder,
        weekSessionsOf;
import '../data/today_content.dart';
import '../domain/completion_event.dart';
import '../domain/day_box.dart';
import '../domain/first_orders.dart';
import '../domain/full_day.dart';
import '../domain/grace.dart';
import '../domain/rule_r2.dart' show EventStanding, standingsOf;
import '../domain/sit_out.dart';
import '../domain/streak.dart';

/// One of the day's boxes together with whether it is checked.
class BoxView {
  const BoxView({required this.box, required this.done, this.noWorkout});

  final DayBox box;
  final bool done;

  /// Set for the Workout box on a day the member's plan holds no workout:
  /// a rest day, a day before the plan starts, or a day after it ends. It
  /// is what the box then says: "Rest day", "Plan starts Monday", "Plan
  /// complete". The box is not a to-do on such a day: it cannot be tapped
  /// and is left out of every count of the day's boxes. Decided by the
  /// maintainer on 2026-11-21. Null on any other day, for every other box,
  /// and for a box that is checked.
  final String? noWorkout;

  /// Whether the day asks for this box.
  bool get toDo => noWorkout == null;
}

/// Everything Today and the devotional reader show for one local day.
class TodayView {
  const TodayView({
    required this.store,
    required this.date,
    required this.missionLine,
    required this.boxes,
    required this.record,
    required this.reading,
    required this.streakDays,
    required this.durable,
    required this.sitOut,
    required this.sitOutReadFailed,
    this.graceVerse,
    this.firstOrders = const <({FirstOrder order, bool done})>[],
  });

  /// Identifies the local profile that owns this snapshot during a refresh.
  final LocalStore store;
  final LocalDate date;
  final String missionLine;
  final List<BoxView> boxes;

  /// The day's saved state. An undo needs it: it names the completion it
  /// undoes and the day that completion was recorded on.
  final DayRecord record;

  /// Today's reading, or null if the bundled file has none for this date.
  final Devotional? reading;

  /// Decision Q6, with protected misses skipped. Null while the sit-out
  /// history is unknown, since a count could then be wrong.
  final int? streakDays;

  final SitOutHistory? sitOut;
  final bool sitOutReadFailed;

  /// Set on a day after one he missed, until he has read today's: the
  /// bundled reading whose verse stands under the line of grace. See
  /// [graceForYesterday].
  final Devotional? graceVerse;

  /// A new man's first steps, each with whether it is done. Empty once they
  /// are gone. See [firstStepsFor].
  final List<({FirstOrder order, bool done})> firstOrders;

  /// False where nothing is kept after the app closes (the web preview).
  final bool durable;

  /// How many boxes the day asks for. The Workout box of a day with no
  /// workout is not one of them, so it does not keep the day from being
  /// complete.
  int get total => boxes.where((b) => b.toDo).length;
  int get doneCount => boxes.where((b) => b.done).length;

  /// Every box he could check today is checked. A box that is not active
  /// yet does not count, nor does the Workout box of a day with no workout.
  bool get fullDay {
    final open = boxes.where((b) => b.box.active && b.toDo);
    return open.isNotEmpty && open.every((b) => b.done);
  }

  ItemState? get devotionalCompletion => record.items[DayItems.devotional];

  bool get devotionalDone => devotionalCompletion?.done ?? false;

  bool belongsTo(LocalStore currentStore) =>
      identical(store, currentStore) &&
      record.ownerId == currentStore.ownerId &&
      record.day == date;

  /// Done and total for one group of boxes.
  ({int done, int total}) countsFor(BoxCategory category) {
    final group = boxes.where((b) => b.box.category == category && b.toDo);
    return (done: group.where((b) => b.done).length, total: group.length);
  }
}

/// What a tap on Amen did.
enum AmenOutcome {
  /// The devotional is recorded as done for today.
  saved,

  /// The reading on screen was no longer today's: the clock had passed into
  /// another day. Nothing was saved, and the screen now shows today's
  /// reading, which has to be read to its end before Amen.
  newDay,

  /// The completion could not be saved.
  failed,
}

enum SitOutSave { saved, stale, failed }

/// One owner's boxes for [day], straight from the store.
final dayRecordProvider = StreamProvider.family<DayRecord, LocalDate>((
  ref,
  day,
) {
  final store = ref.watch(localStoreProvider);
  return store.days.watchDay(store.ownerId, day);
});

final doneByDayProvider = StreamProvider<Map<LocalDate, Set<String>>>((ref) {
  final store = ref.watch(localStoreProvider);
  return store.days.watchDoneByDay(store.ownerId);
});

// A refresh follows the owner's box stream even when the checked days
// stay the same, because another finish can be filed under an existing box.
final _workoutEventDatesProvider = FutureProvider.autoDispose
    .family<List<LocalDate>, LocalDate>((ref, day) {
      final store = ref.watch(localStoreProvider);
      ref.watch(doneByDayProvider);
      return TodayViewModel._workoutEventDates(store, day);
    }, retry: (_, _) => null);

final firstOrdersGoneProvider = StreamProvider<bool?>(
  (ref) => ref.watch(localStoreProvider).settings.watchFirstOrdersGone(),
  retry: (retryCount, error) => null,
);

/// Each profile has its own stream so a new profile cannot inherit the
/// previous profile's value while its settings load.
final sitOutHistoryProvider = StreamProvider.autoDispose
    .family<SitOutHistory, LocalStore>(
      (ref, store) => store.settings.watchSitOutHistory(store.ownerId),
      retry: (retryCount, error) => null,
    );

/// Presentation state for Today and the reader: loading, an error, or the
/// day's view.
///
/// Riverpod's automatic retry is off, so a failure shows at once and the
/// member retries with [TodayViewModel.retry].
final todayViewModelProvider = AsyncNotifierProvider<TodayViewModel, TodayView>(
  TodayViewModel.new,
  retry: (retryCount, error) => null,
);

class TodayViewModel extends AsyncNotifier<TodayView> {
  Object _sitOutScope = Object();

  @override
  Future<TodayView> build() async {
    ref.listen<LocalStore>(localStoreProvider, (previous, next) {
      if (!identical(previous, next)) _sitOutScope = Object();
    });
    ref.listen<LocalDate>(todayDateProvider, (previous, next) {
      if (previous != next) _sitOutScope = Object();
    });
    final date = ref.watch(todayDateProvider);
    final store = ref.watch(localStoreProvider);
    final sitOutState = ref.watch(sitOutHistoryProvider(store));
    final sitOut = sitOutState.hasError ? null : sitOutState.value;
    ref.listen(storedPlanProvider, (_, _) {});
    _askForFirstPlan(store);
    final content = await ref.watch(todayContentProvider.future);
    final library = await ref.watch(devotionalLibraryProvider.future);
    final record = await ref.watch(dayRecordProvider(date).future);
    final doneByDay = await ref.watch(doneByDayProvider.future);
    final noWorkout = await ref.watch(dayWithoutWorkoutProvider.future);
    final orders = await _firstOrders(store, doneByDay, date);
    final graceVerse = sitOut == null || sitOut.covers(date.previous)
        ? null
        : _graceVerse(library, doneByDay, date);

    bool isDone(DayBox box) => box.item != null && record.isDone(box.item!);

    return TodayView(
      store: store,
      date: date,
      missionLine: content.missionFor(date),
      boxes: <BoxView>[
        for (final box in content.boxes)
          BoxView(
            box: box,
            done: isDone(box),
            noWorkout: box.item == DayItems.workout && !isDone(box)
                ? noWorkout
                : null,
          ),
      ],
      record: record,
      reading: library.forDate(date),
      streakDays: sitOut == null
          ? null
          : StreakRule.devotional.length(
              doneByDay: doneByDay,
              today: date,
              heldOn: sitOut.covers,
            ),
      sitOut: sitOut,
      sitOutReadFailed: sitOutState.hasError,
      durable: store.days.durable,
      firstOrders: orders,
      graceVerse: graceVerse,
    );
  }

  /// Acts on the exact local profile and day shown in the confirmation.
  /// Checks them again inside the settings transaction, after any wait.
  Future<SitOutSave> saveSitOut({
    required LocalStore owner,
    required LocalDate shownDay,
    LocalDate? returningFrom,
  }) async {
    if (!ref.mounted || !identical(owner, ref.read(localStoreProvider))) {
      return SitOutSave.stale;
    }
    if (shownDay != ref.read(todayDateProvider) ||
        LocalDate.of(ref.read(clockProvider).now()) != shownDay) {
      ref.read(todayDateProvider.notifier).refresh();
      return SitOutSave.stale;
    }
    final scope = _sitOutScope;
    final bool stored;
    try {
      stored = await owner.settings.changeSitOutHistory(owner.ownerId, (now) {
        if (!ref.mounted ||
            !identical(scope, _sitOutScope) ||
            !identical(owner, ref.read(localStoreProvider)) ||
            shownDay != ref.read(todayDateProvider) ||
            LocalDate.of(ref.read(clockProvider).now()) != shownDay) {
          return null;
        }
        return returningFrom == null
            ? now.startOn(shownDay)
            : now.returnOn(shownDay, expectedStart: returningFrom);
      });
    } catch (_) {
      return SitOutSave.failed;
    }
    if (ref.mounted) ref.read(todayDateProvider.notifier).refresh();
    return stored ? SitOutSave.saved : SitOutSave.stale;
  }

  /// What the full-day dialog of [day] says, or null if it was shown on that
  /// day already. Throws if that cannot be read.
  Future<({String line, Devotional? verse})?> fullDayToShow(
    LocalStore store,
    LocalDate day,
  ) async {
    if (!_isCurrentStore(store)) return null;
    final library = ref.read(devotionalLibraryProvider).value;
    if (await store.settings.fullDayShownOn(day)) return null;
    final said = fullDayLineFor(day);
    return (line: said.line, verse: library?.withVerse(said.reference));
  }

  /// Remembers that the dialog of [day] was shown. If it cannot be stored, he
  /// may see it again after a restart, and nothing else is wrong.
  Future<void> markFullDayShown(LocalStore store, LocalDate day) async {
    if (!_isCurrentStore(store)) return;
    try {
      await store.settings.markFullDayShown(day);
    } catch (_) {
      // As above.
    }
  }

  /// Whether every box [shown] asked for is checked in the store now: his day
  /// as the store holds it at this moment, each box as rule R2 has worked it
  /// out, in one read. An undo is stored a moment before the page hears of
  /// it. The event stored last is not always the one that counts: an undo
  /// from his other phone can arrive after a longer chain checked the box
  /// again, and lose to it. Throws if that cannot be read.
  Future<bool> stillFull(TodayView shown) async {
    final store = ref.read(localStoreProvider);
    if (!shown.belongsTo(store)) return false;
    final record = await store.days.readDay(store.ownerId, shown.date);
    if (!_isCurrentStore(store) ||
        record.ownerId != store.ownerId ||
        record.day != shown.date) {
      return false;
    }
    for (final open in shown.boxes.where((b) => b.box.active && b.toDo)) {
      final item = open.box.item;
      if (item == null || !record.isDone(item)) return false;
    }
    return true;
  }

  /// A new man's first steps, or none: gone, or not to be read.
  ///
  /// The first time the app asks, a man with a plan, or with anything done on
  /// an earlier day, is not new, and never gets them. Once every step they
  /// show is done they go for good, so a step that was left out today does
  /// not bring them back tomorrow. They go also where that cannot be stored:
  /// it is tried again each time Today is read, and after a restart the
  /// earlier days say it ([firstStepsWereDone]). While it is not known
  /// whether he could train today, the workout step is left out and nothing
  /// is put away; Today does not wait for it.
  Future<List<({FirstOrder order, bool done})>> _firstOrders(
    LocalStore store,
    Map<LocalDate, Set<String>> doneByDay,
    LocalDate today,
  ) async {
    const none = <({FirstOrder order, bool done})>[];
    if (!_isCurrentStore(store)) return none;
    bool? gone;
    try {
      gone = await ref.watch(firstOrdersGoneProvider.future);
    } catch (_) {
      // Whether he is new is worked out now all the same: by the time the
      // mark can be read, Train may have made him a plan.
      await _isNewMan(store, doneByDay, today);
      if (_isCurrentStore(store)) _askAgain = true;
      return none;
    }
    if (!_isCurrentStore(store) || (gone ?? false)) return none;
    if (_ordersDone) {
      await closeFirstOrders(store);
      return none;
    }
    if (gone == null) {
      final isNew = await _isNewMan(store, doneByDay, today);
      if (!_isCurrentStore(store)) return none;
      if (isNew == null) {
        _askAgain = true;
        return none;
      }
      if (!isNew) {
        await closeFirstOrders(store);
        return none;
      }
      try {
        await store.settings.markFirstOrdersOpen();
      } catch (_) {
        // He has them all the same, and it is tried again.
        if (_isCurrentStore(store)) _askAgain = true;
      }
      if (!_isCurrentStore(store)) return none;
    }
    // While it is worked out again, as after midnight, the last answer is
    // another day's.
    final training = ref.watch(canTrainTodayProvider);
    final canTrain = training.isLoading ? null : training.value;
    if (today == ref.read(todayDateProvider)) {
      _trainingUnreadOn = !training.isLoading && canTrain == null
          ? today
          : null;
    }
    // Every workout he finished, on any day, also one that checked no box.
    // Null while that is still being read or cannot be read: Today does not
    // wait for it, and is worked out again when it arrives.
    final finished = _finishedWorkouts(today);
    final readOn = <LocalDate>[
      for (final day in doneByDay.entries)
        if (day.value.contains(DayItems.devotional) &&
            day.key.compareTo(today) < 0)
          day.key,
    ];
    final history = readOn.isEmpty
        ? (dates: const <LocalDate>[], pending: false, failed: false)
        : _workoutEventHistory(doneByDay);
    final wereDone = await _wereDone(
      readOn,
      finished,
      history.dates,
      history.pending || history.failed,
    );
    if (!_isCurrentStore(store)) return none;
    if (wereDone ?? false) {
      _ordersDone = true;
      await closeFirstOrders(store);
      return none;
    }
    // Known in a moment: a list that is over is not shown until then.
    if (wereDone == null && (training.isLoading || history.pending))
      return none;
    final workoutBoxChecked = doneByDay.values.any(
      (Set<String> items) => items.contains(DayItems.workout),
    );
    final orders = firstStepsFor(
      gone: false,
      devotionalDone: doneByDay[today]?.contains(DayItems.devotional) ?? false,
      // A workout finished on any day. The optional fourth day's, done while
      // that day is off, checks no box (record `2026-12-05-rest-day-activity`,
      // choice A), and is a finished workout all the same.
      workoutDone: workoutBoxChecked || (finished?.isNotEmpty ?? false),
      // Until it can be told whether he finished a workout, the step is left
      // out rather than shown open, and the list is never closed on that.
      workoutToday:
          (canTrain ?? false) && (workoutBoxChecked || finished != null),
    );
    if (canTrain == null ||
        !(workoutBoxChecked || finished != null) ||
        orders.any((step) => !step.done)) {
      return orders;
    }
    _ordersDone = true;
    await closeFirstOrders(store);
    return none;
  }

  /// Whether the list was over on an earlier day; see [firstStepsWereDone].
  /// [finished] is every workout he finished ([_finishedWorkouts]): one that
  /// checked no box has no event, and the day it was finished is on the
  /// workout itself. Each day he read is the day the order he gave that week
  /// showed him ([_couldTrainOn]). Null if the plan, the program, his
  /// workouts, a workout's event or the week of a day he read cannot be read.
  Future<bool?> _wereDone(
    List<LocalDate> readOn,
    List<WorkoutSummary>? finished,
    List<LocalDate> eventDates,
    bool historyIncomplete,
  ) async {
    if (readOn.isEmpty) return false;
    final store = ref.read(localStoreProvider);
    LocalDate? finishedOn;
    for (final date in [
      ...eventDates,
      for (final workout in finished ?? const <WorkoutSummary>[])
        if (workout.ownerId == store.ownerId && workout.finishedOn != null)
          workout.finishedOn!,
    ]) {
      if (finishedOn == null || date.compareTo(finishedOn) < 0) {
        finishedOn = date;
      }
    }
    final knownFinish = finishedOn;
    if (knownFinish != null &&
        readOn.any((day) => knownFinish.compareTo(day) <= 0)) {
      return true;
    }
    final library = ref.watch(workoutLibraryProvider).value;
    final stored = ref.watch(storedPlanProvider);
    if (library == null ||
        !stored.hasValue ||
        stored.hasError ||
        finished == null ||
        historyIncomplete) {
      return null;
    }
    final plan = stored.value;
    final couldTrain = <LocalDate, bool>{};
    try {
      for (final day in readOn) {
        // A day by the end of which he had finished one is settled already.
        if (finishedOn != null && finishedOn.compareTo(day) <= 0) continue;
        couldTrain[day] = await _couldTrainOn(library, plan, day);
      }
    } catch (_) {
      return null;
    }
    return firstStepsWereDone(
      readOn: readOn,
      firstWorkoutFinishedOn: finishedOn,
      couldTrainOn: (LocalDate day) => couldTrain[day] ?? true,
    );
  }

  /// Whether he could have started a workout on [day], an earlier day, as
  /// [canTrainTodayProvider] would have had it then: the day the order he
  /// gave that week shows, brought into line with the workouts of that week,
  /// and not one whose session he had begun on another day of it. Under his
  /// plan or, before he had one, the one Train would have given him then.
  /// Only what is stored is read: nothing here makes him a plan. Throws if
  /// the week cannot be read.
  Future<bool> _couldTrainOn(
    WorkoutLibrary library,
    WorkoutPlan? plan,
    LocalDate day,
  ) async {
    // Before he had a plan, the day followed the one Train would have given
    // him then, as [canTrainTodayProvider] has it.
    final then = plan == null || plan.start.compareTo(day) > 0
        ? WorkoutPlan.startingFor(day)
        : plan;
    final monday = mondayOf(day);
    final stored = await ref.watch(storedWeekOrderProvider(monday).future);
    final sessions = await Future.wait(
      weekSessionsOf(
        (LocalDate on) => ref.watch(sessionForDayProvider(on).future),
        monday,
      ),
    );
    final order = weekOrderUnder(
      library,
      then,
      day,
      stored,
      sessions: sessions,
    );
    if (sessionHeldOn(library, then, day, order, sessions) != null) {
      return false;
    }
    return library.dayFor(then, day, order).isTrain;
  }

  /// Every workout he finished, on any day, also one that checked no box:
  /// the optional fourth day's, done while that day is off (record
  /// `2026-12-05-rest-day-activity`, choice A). Null while they are still
  /// being read, and if they cannot be read: nothing here waits for them, and
  /// Today is worked out again when they arrive. A failed read is asked for
  /// again when he is back on Today ([askAgainForFirstOrders]).
  List<WorkoutSummary>? _finishedWorkouts(LocalDate today) {
    final upToToday = ref.watch(sessionsBeforeProvider(today.addDays(1)));
    final later = ref.watch(sessionsAfterProvider(today));
    if (upToToday.hasError || later.hasError) _askAgain = true;
    if (upToToday.isLoading ||
        later.isLoading ||
        !upToToday.hasValue ||
        upToToday.hasError ||
        !later.hasValue ||
        later.hasError) {
      return null;
    }
    return <WorkoutSummary>[
      for (final workout in <WorkoutSummary>[
        ...upToToday.requireValue,
        ...later.requireValue,
      ])
        if (workout.finished) workout,
    ];
  }

  /// The verse under the line of grace, or null; see [graceForYesterday].
  /// His workouts are read only where they could give it: he missed
  /// yesterday, and his boxes show nothing done on an earlier day. A workout
  /// finished on a day that is off checks no box.
  Devotional? _graceVerse(
    DevotionalLibrary library,
    Map<LocalDate, Set<String>> doneByDay,
    LocalDate today,
  ) {
    const rule = StreakRule.devotional;
    if (graceForYesterday(rule: rule, doneByDay: doneByDay, today: today)) {
      return library.withVerse(graceReference);
    }
    if (!missedYesterday(rule: rule, doneByDay: doneByDay, today: today)) {
      return null;
    }
    final store = ref.read(localStoreProvider);
    final finished = _finishedWorkouts(today);
    if (finished != null &&
        finished.any(
          (workout) =>
              workout.ownerId == store.ownerId &&
              (workout.finishedOn?.compareTo(today) ?? 0) < 0,
        )) {
      return library.withVerse(graceReference);
    }
    // The checked box is filed under the start date. Only known finish
    // dates can establish earlier activity while event history loads.
    final history = _workoutEventHistory(doneByDay);
    return history.dates.any((date) => date.compareTo(today) < 0)
        ? library.withVerse(graceReference)
        : null;
  }

  ({List<LocalDate> dates, bool pending, bool failed}) _workoutEventHistory(
    Map<LocalDate, Set<String>> doneByDay,
  ) {
    final dates = <LocalDate>[];
    var pending = false;
    var failed = false;
    for (final day in doneByDay.entries) {
      if (!day.value.contains(DayItems.workout)) continue;
      final state = ref.watch(_workoutEventDatesProvider(day.key));
      pending |= state.isLoading;
      failed |= state.hasError;
      if (!state.isLoading && !state.hasError) dates.addAll(state.requireValue);
    }
    if (failed) _askAgain = true;
    return (dates: dates, pending: pending, failed: failed);
  }

  static Future<List<LocalDate>> _workoutEventDates(
    LocalStore store,
    LocalDate filedDay,
  ) async {
    final events = await store.days.eventsFor(
      store.ownerId,
      filedDay,
      DayItems.workout,
    );
    // Two workouts can be filed together but finish on different dates.
    // Only confirmed, unsuperseded completions establish a finish date.
    final byId = {for (final event in events) event.id: event};
    final status = standingsOf(events, (id) => byId[id]);
    final replaced = {
      for (final event in events)
        if (status[event.id] == EventStanding.confirmed) event.replacesEventId,
    };
    return [
      for (final event in events)
        if (event.done &&
            status[event.id] == EventStanding.confirmed &&
            !replaced.contains(event.id))
          event.tapLocalDate,
    ];
  }

  /// The plan he had when Today was first opened, and the store it is from.
  LocalStore? _firstPlanFrom;
  Future<WorkoutPlan?>? _firstPlan;

  /// Whether he was new when Today was first opened, once that is known. It
  /// stays the answer while the app is open, whatever he does since.
  bool? _newMan;

  /// The day his plan could first not be read, if it could not.
  LocalDate? _planUnreadOn;

  /// Something about the first steps could not be read or kept: it is asked
  /// again when he is back on Today.
  bool _askAgain = false;

  /// The day whose training availability could not be read.
  LocalDate? _trainingUnreadOn;

  /// Asks for his plan before Today waits for anything else. Train makes him
  /// one as soon as he opens it, and a new man may open it before the app has
  /// worked out that he is new: that plan must not make him an old hand.
  void _askForFirstPlan(LocalStore store) {
    if (!identical(_firstPlanFrom, store)) {
      _firstPlan = null;
      _newMan = null;
      _planUnreadOn = null;
      _askAgain = false;
      _trainingUnreadOn = null;
      _ordersDone = false;
    }
    if (_firstPlan != null) return;
    _firstPlanFrom = store;
    final plan = ref.read(storedPlanProvider.future);
    // Its failure is met where it is awaited.
    plan.ignore();
    _firstPlan = plan;
  }

  /// Whether he is new: nothing done on an earlier day, and no plan when
  /// Today was first opened. Null if his plan cannot be read.
  Future<bool?> _isNewMan(
    LocalStore store,
    Map<LocalDate, Set<String>> doneByDay,
    LocalDate today,
  ) async {
    if (!_isCurrentStore(store)) return null;
    if (_newMan != null) return _newMan;
    final didSomething = doneByDay.entries.any(
      (MapEntry<LocalDate, Set<String>> day) =>
          day.value.isNotEmpty && day.key.compareTo(today) < 0,
    );
    if (didSomething) return _newMan = false;
    final WorkoutPlan? plan;
    try {
      plan = await _firstPlan;
    } catch (_) {
      if (_isCurrentStore(store)) _planUnreadOn ??= today;
      return null;
    }
    if (!_isCurrentStore(store)) return null;
    final unreadOn = _planUnreadOn;
    // Read only later, the plan may be the one Train has made him since.
    return _newMan =
        plan == null ||
        (unreadOn != null && plan == WorkoutPlan.startingFor(unreadOn));
  }

  /// Retries First orders reads or writes when Today is visible again.
  void askAgainForFirstOrders() {
    if (!identical(_firstPlanFrom, ref.read(localStoreProvider))) return;
    final unreadOn = _trainingUnreadOn;
    if (unreadOn != null && unreadOn == ref.read(todayDateProvider)) {
      _trainingUnreadOn = null;
      // Reading availability again would reuse any failed dependency.
      final monday = mondayOf(unreadOn);
      ref.invalidate(storedPlanProvider);
      ref.invalidate(workoutLibraryProvider);
      ref.invalidate(storedWeekOrderProvider(monday));
      for (var offset = 0; offset < 7; offset++) {
        ref.invalidate(sessionForDayProvider(monday.addDays(offset)));
      }
      ref.invalidate(canTrainTodayProvider);
    }
    if (!_askAgain) return;
    _askAgain = false;
    if (_planUnreadOn != null && _newMan == null) {
      _firstPlan = null;
      ref.invalidate(storedPlanProvider);
    }
    ref.invalidate(firstOrdersGoneProvider);
    ref.invalidate(sessionsBeforeProvider);
    ref.invalidate(sessionsAfterProvider);
    ref.invalidate(_workoutEventDatesProvider);
    ref.invalidateSelf();
  }

  /// Every step the list showed is done, so it is gone, whether or not that
  /// has been stored yet.
  bool _ordersDone = false;

  /// Puts the first steps away for good. False if that could not be stored.
  Future<bool> closeFirstOrders(LocalStore store) async {
    if (!_isCurrentStore(store)) return false;
    try {
      await store.settings.markFirstOrdersGone();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool _isCurrentStore(LocalStore store) =>
      ref.mounted && identical(store, ref.read(localStoreProvider));

  /// Loads again after an error.
  Future<void> retry() async {
    ref.invalidate(todayContentProvider);
    ref.invalidate(devotionalLibraryProvider);
    ref.invalidate(dayRecordProvider);
    ref.invalidate(doneByDayProvider);
    ref.invalidate(firstOrdersGoneProvider);
    ref.invalidate(sitOutHistoryProvider(ref.read(localStoreProvider)));
    ref.invalidate(canTrainTodayProvider);
    ref.invalidate(storedPlanProvider);
    ref.invalidate(dayWithoutWorkoutProvider);
    ref.invalidate(sessionsBeforeProvider);
    ref.invalidate(sessionsAfterProvider);
    ref.invalidate(_workoutEventDatesProvider);
    if (_planUnreadOn != null) _firstPlan = null;
    ref.invalidateSelf();
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  /// A retained button may only act on the same stored devotional state.
  bool canActOnDevotional(TodayView shown) {
    final store = ref.read(localStoreProvider);
    final current = state.value;
    return shown.belongsTo(store) &&
        current != null &&
        current.belongsTo(store) &&
        current.date == shown.date &&
        current.devotionalCompletion == shown.devotionalCompletion;
  }

  /// Records "Amen" for the reading on screen.
  ///
  /// A completion belongs to the local day of the tap (decision Q9). If
  /// that is no longer the shown day because midnight passed while the reading
  /// was open, the tap is refused and nothing is saved: he has not read
  /// today's reading, and yesterday's box is not checked late. The screen
  /// moves to today instead. Decided by the maintainer on 2026-11-12.
  Future<AmenOutcome> completeDevotional(TodayView shown) async {
    if (!canActOnDevotional(shown)) return AmenOutcome.failed;
    final store = shown.store;
    final now = ref.read(clockProvider).now();
    if (LocalDate.of(now) != shown.date) {
      ref.read(todayDateProvider.notifier).refresh();
      return AmenOutcome.newDay;
    }
    final saved = await _record(
      store,
      CompletionEvent.complete(
        id: ref.read(eventIdProvider)(),
        ownerId: store.ownerId,
        item: DayItems.devotional,
        tappedAt: now,
        replacesEventId: shown.devotionalCompletion?.latestEventId,
      ),
    );
    return saved ? AmenOutcome.saved : AmenOutcome.failed;
  }

  /// Records an undo of the completion on screen. It clears the box on the
  /// day that completion was recorded, also when the clock has moved to
  /// another day since. Returns false if it could not be saved.
  Future<bool> undoDevotional(TodayView shown) async {
    if (!canActOnDevotional(shown)) return false;
    final completion = shown.devotionalCompletion;
    if (completion == null || !completion.done) return true;
    final store = shown.store;
    return _record(
      store,
      CompletionEvent.undo(
        id: ref.read(eventIdProvider)(),
        ownerId: store.ownerId,
        item: DayItems.devotional,
        day: shown.record.day,
        completion: completion,
        tappedAt: ref.read(clockProvider).now(),
      ),
    );
  }

  Future<bool> _record(LocalStore store, CompletionEvent event) async {
    try {
      final outcome = await store.days.record(event);
      // Each tap has an id of its own, so one that is stored or named
      // already is another event's: this tap is not stored. He is told, and
      // his next tap has another id.
      if (outcome == RecordOutcome.duplicate ||
          outcome == RecordOutcome.idNamed) {
        return false;
      }
    } catch (_) {
      return false;
    }
    if (!ref.mounted || !identical(store, ref.read(localStoreProvider))) {
      return true;
    }
    // The tap read the clock; make the day on screen agree with it.
    ref.read(todayDateProvider.notifier).refresh();
    return true;
  }
}
