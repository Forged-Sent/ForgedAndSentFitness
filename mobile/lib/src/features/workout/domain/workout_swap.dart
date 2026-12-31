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

/// The seed has no unit field. Until 2026-12-15-swap-between-reps-and-time
/// is decided, only the known rep movements in the program's swap paths can
/// keep a rep prescription. Unknown movements, holds and timed work wait.
/// The picker and both stores apply the same rule, including on a late tap.
bool canKeepPrescription(SetMeasure measure, String movementId) =>
    measure == SetMeasure.reps && repSwapMovements.contains(movementId);

const Set<String> repSwapMovements = <String>{
  'Arnold Press',
  'Back Extension',
  'Back Squat',
  'Band Pull-Apart',
  'Barbell Curl',
  'Barbell Row',
  'Bench Press',
  'Box Squat',
  'Bulgarian Split Squat',
  'Cable Curl',
  'Cable Lateral Raise',
  'Cable Pull-Through',
  'Chest-Supported Row',
  'Chin-Up',
  'Close-Grip Bench Press',
  'Concentration Curl',
  'Curtsy Lunge',
  'Deadlift',
  'Decline Bench Press',
  'Deficit Deadlift',
  'Diamond Push-Up',
  'Dips',
  'Dumbbell Bench Press',
  'Dumbbell Pullover',
  'Dumbbell Row',
  'Face Pull',
  'Fist Push-Up',
  'Floor Press',
  'Forward Lunge',
  'Front Raise',
  'Front Squat',
  'Glute Bridge',
  'Goblet Squat',
  'Good Morning',
  'Hack Squat',
  'Hammer Curl',
  'Heel-Elevated Squat',
  'Hip Thrust',
  'Incline Bench Press',
  'Incline Curl',
  'Incline Dumbbell Press',
  'Inverted Row',
  'Kettlebell Swing',
  'Landmine Press',
  'Lat Pulldown',
  'Lateral Lunge',
  'Lateral Raise',
  'Lateral Step-Up',
  'Leg Curl',
  'Leg Press',
  'Machine Chest Press',
  'Meadows Row',
  'Neutral-Grip Pull-Up',
  'Nordic Hamstring Curl',
  'Overhead Press',
  'Overhead Triceps Extension',
  'Pallof Press',
  'Pause Bench Press',
  'Pause Deadlift',
  'Pause Squat',
  'Pendlay Row',
  'Pike Push-Up',
  'Pistol Squat',
  'Preacher Curl',
  'Pull-Up',
  'Push Press',
  'Push-Up',
  'Rack Pull',
  'Rear Delt Fly',
  'Reverse Hyperextension',
  'Reverse Lunge',
  'Romanian Deadlift',
  'Russian Twist',
  'Seated Cable Row',
  'Seated Dumbbell Press',
  'Shrug',
  'Single-Arm Cable Row',
  'Single-Leg Hip Thrust',
  'Single-Leg Romanian Deadlift',
  'Skull Crusher',
  'Slider Hamstring Curl',
  'Split Squat',
  'Standing Dumbbell Press',
  'Step-Up',
  'Stiff-Leg Deadlift',
  'Sumo Deadlift',
  'Sumo Squat',
  'T-Bar Row',
  'Tempo Squat',
  'Trap Bar Deadlift',
  'Triceps Kickback',
  'Triceps Pushdown',
  'Walking Lunge',
  'Wide-Grip Pull-Up',
  'Z Press',
  'Zercher Squat',
  'Zottman Curl',
};
