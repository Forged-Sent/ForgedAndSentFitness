import 'dart:async';

import '../../../core/local_date.dart';
import '../domain/fuel_day.dart';
import 'fuel_repository.dart';

/// Fuel held in memory only: the web preview and widget tests.
class MemoryFuelRepository implements FuelRepository {
  final Map<(String, LocalDate), FuelDay> _days =
      <(String, LocalDate), FuelDay>{};
  final Map<String, int> _goals = <String, int>{};
  // Told at once, so each listener reads what that change left and not
  // what a later one did: every change is told, as the store on a phone
  // tells it.
  final StreamController<void> _changes = StreamController<void>.broadcast(
    sync: true,
  );

  FuelDay _day(String ownerId, LocalDate day) =>
      _days[(ownerId, day)] ?? const FuelDay();

  Stream<T> _watch<T>(T Function() read) => Stream<T>.multi((controller) {
    controller.add(read());
    final changes = _changes.stream.listen((_) => controller.add(read()));
    controller.onCancel = changes.cancel;
  }).distinct();

  @override
  Stream<FuelDay> watchDay(String ownerId, LocalDate day) =>
      _watch(() => _day(ownerId, day));

  @override
  Future<void> changeWater(String ownerId, LocalDate day, int change) async {
    final now = _day(ownerId, day);
    _days[(ownerId, day)] = FuelDay(
      waterOz: waterAfter(now.waterOz, change),
      fasting: now.fasting,
    );
    _changes.add(null);
  }

  @override
  Future<void> setFasting(String ownerId, LocalDate day, bool fasting) async {
    _days[(ownerId, day)] = FuelDay(
      waterOz: _day(ownerId, day).waterOz,
      fasting: fasting,
    );
    _changes.add(null);
  }

  @override
  Stream<int?> watchWaterGoal(String ownerId) => _watch(() => _goals[ownerId]);

  @override
  Future<void> setWaterGoal(String ownerId, int? goalOz) async {
    if (goalOz == null || goalOz <= 0) {
      _goals.remove(ownerId);
    } else {
      _goals[ownerId] = waterAfter(goalOz, 0);
    }
    _changes.add(null);
  }
}
