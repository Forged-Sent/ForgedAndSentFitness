import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/local_date.dart';
import '../data/fuel_repository.dart';
import '../domain/fuel_day.dart';

/// What he noted on one local day, straight from the store.
final fuelDayProvider = StreamProvider.family<FuelDay, LocalDate>((ref, day) {
  final store = ref.watch(localStoreProvider);
  return store.fuel.watchDay(store.ownerId, day);
}, retry: (retryCount, error) => null);

/// The daily water goal he set, or null until he sets one.
final waterGoalProvider = StreamProvider<int?>((ref) {
  final store = ref.watch(localStoreProvider);
  return store.fuel.watchWaterGoal(store.ownerId);
}, retry: (retryCount, error) => null);

/// What Today's Hydrate box is worked out from: today's total and his goal.
/// It is not waited for: while Fuel is being read, or cannot be, the rest
/// of Today stands. Fuel is where a failure shows.
final hydrateProvider = Provider<AsyncValue<({int waterOz, int? goalOz})>>((
  ref,
) {
  final day = ref.watch(fuelDayProvider(ref.watch(todayDateProvider)));
  final goal = ref.watch(waterGoalProvider);
  // One that is known to have failed is said at once: the other may never
  // answer, and "Loading" would then stand for good.
  if ((day.hasError && !day.isLoading) || (goal.hasError && !goal.isLoading)) {
    return AsyncError(StateError('Fuel could not be read.'), StackTrace.empty);
  }
  // A value kept from before a new reading may be another man's.
  if (day.isLoading || goal.isLoading) return const AsyncLoading();
  return switch ((day, goal)) {
    (AsyncData(value: final day), AsyncData(value: final goalOz)) => AsyncData((
      waterOz: day.waterOz,
      goalOz: goalOz,
    )),
    _ => AsyncError(StateError('Fuel could not be read.'), StackTrace.empty),
  };
});

/// Everything the Fuel tab shows.
class FuelView {
  const FuelView({
    required this.ownerId,
    required this.date,
    required this.day,
    required this.goalOz,
    required this.durable,
  });

  final String ownerId;
  final LocalDate date;
  final FuelDay day;
  final int? goalOz;

  /// False where nothing is kept after the app closes (the web preview).
  final bool durable;

  bool get goalMet => waterGoalMet(waterOz: day.waterOz, goalOz: goalOz);
}

/// What came of a change he made in Fuel.
enum FuelChange {
  saved,

  /// The day had turned since the page was drawn. Nothing was saved, and
  /// the page now shows the new day.
  newDay,

  /// It could not be saved, and nothing changed.
  failed,

  /// It was asked for from another man's page: the file open now is not
  /// the one that page showed. Nothing was saved, and nothing is said.
  notHis,
}

final fuelViewModelProvider = AsyncNotifierProvider<FuelViewModel, FuelView>(
  FuelViewModel.new,
  retry: (retryCount, error) => null,
);

class FuelViewModel extends AsyncNotifier<FuelView> {
  @override
  Future<FuelView> build() async {
    final date = ref.watch(todayDateProvider);
    final store = ref.watch(localStoreProvider);
    // Both are asked for before either is waited on, and the first to fail
    // fails the page: a reading that never answers does not hide one that
    // is known to have failed.
    final dayRead = ref.watch(fuelDayProvider(date).future);
    final goalRead = ref.watch(waterGoalProvider.future);
    final read = await Future.wait<Object?>(<Future<Object?>>[
      dayRead,
      goalRead,
    ], eagerError: true);
    return FuelView(
      ownerId: store.ownerId,
      date: date,
      day: read[0]! as FuelDay,
      goalOz: read[1] as int?,
      durable: store.days.durable,
    );
  }

  /// Adds [change] ounces to [shownDay], the day on screen, for
  /// [shownOwner], the man whose day it is.
  Future<FuelChange> changeWater(
    String shownOwner,
    LocalDate shownDay,
    int change,
  ) => _change(
    shownOwner,
    shownDay,
    (fuel, owner) => fuel.changeWater(owner, shownDay, change),
  );

  Future<FuelChange> setFasting(
    String shownOwner,
    LocalDate shownDay,
    bool fasting,
  ) => _change(
    shownOwner,
    shownDay,
    (fuel, owner) => fuel.setFasting(owner, shownDay, fasting),
  );

  /// A change belongs to the local day of the tap (Q9). If midnight passed
  /// while the page was open, the tap was meant for a day that is over: it
  /// is not saved on either day, as Amen is not.
  ///
  /// It belongs to the man whose day the page showed, too. A button kept
  /// from his page and pressed when another man's file is open writes
  /// nothing: his tap is not the other man's water.
  Future<FuelChange> _change(
    String shownOwner,
    LocalDate shownDay,
    Future<void> Function(FuelRepository fuel, String ownerId) change,
  ) async {
    final store = ref.read(localStoreProvider);
    if (store.ownerId != shownOwner) return FuelChange.notHis;
    if (LocalDate.of(ref.read(clockProvider).now()) != shownDay) {
      ref.read(todayDateProvider.notifier).refresh();
      return FuelChange.newDay;
    }
    try {
      await change(store.fuel, store.ownerId);
      return FuelChange.saved;
    } catch (_) {
      return FuelChange.failed;
    }
  }

  /// Loads again after an error.
  Future<void> retry() async {
    ref.invalidate(fuelDayProvider);
    ref.invalidate(waterGoalProvider);
    ref.invalidateSelf();
    await future.then<void>((_) {}, onError: (Object _) {});
  }
}

/// The saving of his water goal. It outlives the Settings page, so a save
/// that fails after he has left is told when he is back.
final waterGoalSaveProvider =
    NotifierProvider<WaterGoalSave, ({bool saving, bool failed})>(
      WaterGoalSave.new,
    );

class WaterGoalSave extends Notifier<({bool saving, bool failed})> {
  @override
  ({bool saving, bool failed}) build() {
    // Another store is another man's goal.
    ref.watch(localStoreProvider);
    return (saving: false, failed: false);
  }

  /// Saves [goalOz], or removes the goal, and says whether it is stored.
  /// One at a time: while one is being saved, another is not taken.
  Future<bool> save(int? goalOz) async {
    if (state.saving) return false;
    final store = ref.read(localStoreProvider);
    state = (saving: true, failed: state.failed);
    var saved = true;
    try {
      await store.fuel.setWaterGoal(store.ownerId, goalOz);
    } catch (_) {
      saved = false;
    }
    if (ref.mounted && identical(store, ref.read(localStoreProvider))) {
      state = (saving: false, failed: !saved);
    }
    return saved;
  }
}
