import '../domain/prescription.dart';
import '../domain/workout_swap.dart';
import 'seed_alternates.dart';
import 'workout_library.dart';

/// The words a lift's name may not hold under a reason, and the equipment
/// setup whose name is used where the member's own does, if there is one. A full gym calls
/// the seed's "Floor Press" a "Barbell Floor Press", which is no answer to
/// "No Barbell"; with dumbbells it is a "Dumbbell Floor Press".
///
/// The seed's reasons are for its own names, those of a full gym. In other
/// setups its "Machine Chest Press" is a "Dumbbell Bench Press", and no
/// setup has a name for it that is an answer to "No Bench": it is left out.
const Map<String, (List<String> words, String? setup)> _missing =
    <String, (List<String>, String?)>{
      'No Barbell': (<String>['Barbell'], 'Dumbbells Only'),
      'No Bench': (<String>['Bench', 'bench'], null),
      'No Cable or Machine': (
        <String>['Cable', 'Machine'],
        'Home Gym (Barbell + Dumbbells)',
      ),
    };

/// Whether the seed lists any alternate for [movementId] that is not in
/// [without], under missing equipment or low impact.
bool hasAlternates(
  String movementId, {
  required Set<String> without,
  SetMeasure measure = SetMeasure.reps,
}) =>
    canKeepPrescription(measure, movementId) &&
    (swapAlternates[movementId] ?? const <String, List<String>>{}).values.any(
      (List<String> ids) => ids.any(
        (String id) =>
            !without.contains(id) && canKeepPrescription(measure, id),
      ),
    );

/// What he can pick in place of [movementId]: the seed's alternates under
/// each reason, missing equipment first, named for [equipment]. The
/// movements in [without], which the session holds already or the plan has
/// today, are left out, and so is a reason with nothing left under it.
List<SwapGroup> alternatesFor(
  WorkoutLibrary library,
  String movementId,
  String equipment, {
  required Set<String> without,
  SetMeasure measure = SetMeasure.reps,
}) {
  if (!canKeepPrescription(measure, movementId)) return const <SwapGroup>[];
  final listed = swapAlternates[movementId];
  if (listed == null) return const <SwapGroup>[];
  final groups = <SwapGroup>[];
  for (final (reason, note) in swapReasons) {
    final lifts = <SwapLift>[];
    for (final id in listed[reason] ?? const <String>[]) {
      if (without.contains(id) || !canKeepPrescription(measure, id)) continue;
      final lift = _liftFor(library, id, equipment, reason);
      if (lift != null) lifts.add(lift);
    }
    if (lifts.isEmpty) continue;
    groups.add(SwapGroup(title: reason, note: note, lifts: lifts));
  }
  return groups;
}

SwapLift? _liftFor(
  WorkoutLibrary library,
  String id,
  String equipment,
  String reason,
) {
  final missing = _missing[reason];
  bool needsIt(String setup) =>
      missing != null &&
      missing.$1.any((String w) => library.nameFor(id, setup).contains(w));
  final setup = needsIt(equipment) ? missing!.$2 : equipment;
  if (setup == null || needsIt(setup)) return null;
  return SwapLift(
    movementId: id,
    name: library.nameFor(id, setup),
    weightMode: library.weightModeOf(id, setup),
  );
}

/// Every same-unit replacement that can follow [original], including a
/// second swap. A planned lift is reserved for its own exercise and can
/// never be an intermediate step. The seed contains cycles.
Set<String> swapDestinations(String original, Set<String> reserved) {
  final pending = <String>[original];
  final result = <String>{};
  while (pending.isNotEmpty) {
    final groups = swapAlternates[pending.removeLast()];
    if (groups == null) continue;
    for (final id in groups.values.expand((ids) => ids)) {
      if (!reserved.contains(id) &&
          repSwapMovements.contains(id) &&
          result.add(id)) {
        pending.add(id);
      }
    }
  }
  return result;
}
