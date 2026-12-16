import 'prescription.dart';
import 'workout_session.dart';

/// A lift whose heaviest working set beats every earlier day's: the new
/// weight and the one it beat, both in pounds.
class PersonalRecord {
  const PersonalRecord({required this.weightLb, required this.beforeLb});

  final double weightLb;
  final double beforeLb;
}

/// The heaviest working set of each movement in [session], in pounds, by
/// movement id.
///
/// A working set here is one that counts as logged on a lift done for reps,
/// with a weight above zero. Left out: a timed set, an exercise only marked
/// done, a set entered halfway, and a set with no weight, so a movement
/// done with body weight alone has no entry. A movement that stands twice
/// in the session has one entry, its heaviest.
Map<String, double> heaviestWorkingSets(WorkoutSession session) {
  final heaviest = <String, double>{};
  for (final exercise in session.exercises) {
    if (exercise.measure != SetMeasure.reps) continue;
    for (final set in exercise.sets) {
      final weight = set.weightLb ?? 0;
      if (weight <= 0 || !exercise.isLogged(set)) continue;
      final best = heaviest[exercise.movementId];
      if (best == null || weight > best) {
        heaviest[exercise.movementId] = weight;
      }
    }
  }
  return heaviest;
}

/// The personal records of [session], by the id of the exercise the record
/// was made in: each movement whose heaviest working set is heavier than
/// [earlier] holds for it. Where a movement stands twice in the session,
/// the first exercise that holds the heaviest set has the record.
///
/// [earlier] is the heaviest working set of each movement over the finished
/// workouts of every earlier day. A movement with none there has nothing to
/// beat, so the first time he does a lift is no record; the same weight
/// again is none either. A workout still in progress has no records yet.
Map<String, PersonalRecord> personalRecords(
  WorkoutSession session,
  Map<String, double> earlier,
) {
  if (!session.finished) return const <String, PersonalRecord>{};
  final heaviest = heaviestWorkingSets(session);
  final marked = <String>{};
  final records = <String, PersonalRecord>{};
  for (final exercise in session.exercises) {
    final movement = exercise.movementId;
    final weight = heaviest[movement];
    final before = earlier[movement];
    if (weight == null || before == null || weight <= before) continue;
    final here =
        exercise.measure == SetMeasure.reps &&
        exercise.sets.any(
          (set) => set.weightLb == weight && exercise.isLogged(set),
        );
    if (!here || !marked.add(movement)) continue;
    records[exercise.id] = PersonalRecord(weightLb: weight, beforeLb: before);
  }
  return records;
}
