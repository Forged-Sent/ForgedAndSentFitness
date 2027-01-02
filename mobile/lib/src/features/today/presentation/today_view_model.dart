import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/event_id.dart';
import '../../../core/local_date.dart';
import '../../devotional/data/devotional_library.dart';
import '../../devotional/domain/devotional.dart';
import '../../workout/presentation/workout_view_model.dart'
    show dayWithoutWorkoutProvider, storedPlanProvider;
import '../data/today_content.dart';
import '../domain/completion_event.dart';
import '../domain/day_box.dart';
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
  });

  /// Identifies the repository instance that produced this view.
  final LocalStore store;

  final LocalDate date;
  final String missionLine;
  final List<BoxView> boxes;

  /// The day's saved state. An undo needs it: it names the completion it
  /// undoes and the day that completion was recorded on.
  final DayRecord record;

  /// Today's reading, or null if the bundled file has none for this date.
  final Devotional? reading;

  /// Decision Q6: consecutive days with the devotional done.
  final int streakDays;

  /// False where nothing is kept after the app closes (the web preview).
  final bool durable;

  /// How many boxes the day asks for. The Workout box of a day with no
  /// workout is not one of them, so it does not keep the day from being
  /// complete.
  int get total => boxes.where((b) => b.toDo).length;
  int get doneCount => boxes.where((b) => b.done).length;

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
  @override
  Future<TodayView> build() async {
    final date = ref.watch(todayDateProvider);
    final store = ref.watch(localStoreProvider);
    final content = await ref.watch(todayContentProvider.future);
    final library = await ref.watch(devotionalLibraryProvider.future);
    final record = await ref.watch(dayRecordProvider(date).future);
    final doneByDay = await ref.watch(doneByDayProvider.future);
    final noWorkout = await ref.watch(dayWithoutWorkoutProvider.future);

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
      streakDays: StreakRule.devotional.length(
        doneByDay: doneByDay,
        today: date,
      ),
      durable: store.days.durable,
    );
  }

  /// Loads again after an error.
  Future<void> retry() async {
    ref.invalidate(todayContentProvider);
    ref.invalidate(devotionalLibraryProvider);
    ref.invalidate(dayRecordProvider);
    ref.invalidate(doneByDayProvider);
    ref.invalidate(storedPlanProvider);
    ref.invalidate(dayWithoutWorkoutProvider);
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

  /// Keeps [creed] as his sentence, on the phone. Returns false if it could
  /// not be saved.
  Future<bool> saveCreed(String creed) async {
    try {
      await ref.read(localStoreProvider).settings.setCreed(creed);
    } catch (_) {
      return false;
    }
    return true;
  }

  /// Records "Mark complete" under his creed. It belongs to the local day of
  /// the tap (decision Q9). Unlike the reading, his creed is the same on
  /// every day, so a tap just after midnight checks the new day's box.
  Future<bool> completeCreed() {
    final store = ref.read(localStoreProvider);
    final now = ref.read(clockProvider).now();
    final view = state.value;
    final current =
        view != null && view.belongsTo(store) && view.date == LocalDate.of(now)
        ? view.record.items[DayItems.creed]
        : null;
    return _record(
      store,
      CompletionEvent.complete(
        id: ref.read(eventIdProvider)(),
        ownerId: store.ownerId,
        item: DayItems.creed,
        tappedAt: now,
        replacesEventId: current?.latestEventId,
      ),
    );
  }

  /// Records an undo of the creed's completion in [shown], the day the
  /// button he tapped was drawn from, by the same rule as [undoDevotional].
  Future<bool> undoCreed(TodayView shown) async {
    if (!identical(shown.store, ref.read(localStoreProvider))) return false;
    return _undo(DayItems.creed, shown);
  }

  /// Records an undo of the completion on screen. It clears the box on the
  /// day that completion was recorded, also when the clock has moved to
  /// another day since. Returns false if it could not be saved.
  Future<bool> undoDevotional(TodayView shown) async {
    if (!canActOnDevotional(shown)) return false;
    return _undo(DayItems.devotional, shown);
  }

  Future<bool> _undo(String item, TodayView shown) async {
    final completion = shown.record.items[item];
    if (completion == null || !completion.done) return true;
    final store = shown.store;
    return _record(
      store,
      CompletionEvent.undo(
        id: ref.read(eventIdProvider)(),
        ownerId: store.ownerId,
        item: item,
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
