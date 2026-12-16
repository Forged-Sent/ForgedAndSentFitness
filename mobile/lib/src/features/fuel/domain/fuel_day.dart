/// The most water one day can hold, and the highest goal, in fluid ounces:
/// three digits, what the number box takes. A limit of the box, not advice.
const int maxWaterOz = 999;

/// The prototype's step: one tap on "+8" or "-8".
const int waterStepOz = 8;

/// What he noted in Fuel for one local day. Private: it stays on this
/// phone, is in no log, and is never scored (`AGENTS.md`, Q3).
class FuelDay {
  const FuelDay({this.waterOz = 0, this.fasting = false});

  /// What he drank, in fluid ounces, from 0 to [maxWaterOz].
  final int waterOz;

  /// Whether he marked the day as a fast, for himself.
  final bool fasting;

  @override
  bool operator ==(Object other) =>
      other is FuelDay && other.waterOz == waterOz && other.fasting == fasting;

  @override
  int get hashCode => Object.hash(waterOz, fasting);
}

/// A day's total after [change] ounces more, or fewer. Never below nothing
/// and never over [maxWaterOz].
int waterAfter(int waterOz, int change) =>
    (waterOz + change).clamp(0, maxWaterOz);

/// Whether the total has reached the goal he set. Never, without one.
bool waterGoalMet({required int waterOz, required int? goalOz}) =>
    goalOz != null && goalOz > 0 && waterOz >= goalOz;
