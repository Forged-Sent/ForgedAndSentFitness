import 'prescription.dart';

/// A movement he can do in place of one of the session's: what the
/// session's row holds of it once he picks it.
class SwapLift {
  const SwapLift({
    required this.movementId,
    required this.name,
    required this.weightMode,
  });

  final String movementId;
  final String name;

  /// Whether a set of it needs a weight.
  final WeightMode weightMode;
}

/// The lifts he can pick under one heading of the list: a reason, such as
/// "No Barbell", with what the list says of it.
class SwapGroup {
  const SwapGroup({
    required this.title,
    required this.note,
    required this.lifts,
  });

  final String title;
  final String note;
  final List<SwapLift> lifts;
}
