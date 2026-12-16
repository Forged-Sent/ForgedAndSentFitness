import '../../../core/local_date.dart';
import '../domain/fuel_day.dart';

/// The boundary between Fuel and wherever its data is kept.
///
/// Everything here is nutrition, so it is private: it has no method that
/// sends anything, and nothing here may be logged. Hydrate on Today is
/// worked out from it and is not recorded as a completion, which a later
/// build sends to his account.
abstract interface class FuelRepository {
  /// What he noted on [day]: at once, then again after every change.
  Stream<FuelDay> watchDay(String ownerId, LocalDate day);

  /// Adds [change] ounces to the day's total, or takes them away. The total
  /// is read and written in one step, so two quick taps both count.
  Future<void> changeWater(String ownerId, LocalDate day, int change);

  Future<void> setFasting(String ownerId, LocalDate day, bool fasting);

  /// The daily goal he set, in ounces, or null until he sets one. The app
  /// never gives him one.
  Stream<int?> watchWaterGoal(String ownerId);

  /// Stores his goal. Null takes it away.
  Future<void> setWaterGoal(String ownerId, int? goalOz);
}
