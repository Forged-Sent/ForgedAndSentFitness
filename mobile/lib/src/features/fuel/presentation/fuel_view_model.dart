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
/// Null if Fuel cannot be read. Today must still open then, and Fuel is
/// where that failure shows.
final hydrateProvider = FutureProvider<({int waterOz, int? goalOz})?>((
  ref,
) async {
  final today = ref.watch(todayDateProvider);
  try {
    final day = await ref.watch(fuelDayProvider(today).future);
    final goal = await ref.watch(waterGoalProvider.future);
    return (waterOz: day.waterOz, goalOz: goal);
  } catch (_) {
    return null;
  }
});

/// Everything the Fuel tab shows.
class FuelView {
  const FuelView({
    required this.date,
    required this.day,
    required this.goalOz,
    required this.durable,
  });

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
    return FuelView(
      date: date,
      day: await ref.watch(fuelDayProvider(date).future),
      goalOz: await ref.watch(waterGoalProvider.future),
      durable: store.days.durable,
    );
  }

  /// Adds [change] ounces to [shownDay], the day on screen.
  Future<FuelChange> changeWater(LocalDate shownDay, int change) => _change(
    shownDay,
    (fuel, owner) => fuel.changeWater(owner, shownDay, change),
  );

  Future<FuelChange> setFasting(LocalDate shownDay, bool fasting) => _change(
    shownDay,
    (fuel, owner) => fuel.setFasting(owner, shownDay, fasting),
  );

  /// A change belongs to the local day of the tap (Q9). If midnight passed
  /// while the page was open, the tap was meant for a day that is over: it
  /// is not saved on either day, as Amen is not.
  Future<FuelChange> _change(
    LocalDate shownDay,
    Future<void> Function(FuelRepository fuel, String ownerId) change,
  ) async {
    final store = ref.read(localStoreProvider);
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
