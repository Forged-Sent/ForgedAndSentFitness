import 'prescription.dart';
import 'workout_plan.dart';

/// One exercise of the list he adds one from: a name as his equipment has
/// it, and the movement of the library that stands behind it.
class ExerciseChoice {
  const ExerciseChoice({
    required this.movementId,
    required this.name,
    required this.detail,
    required this.weightMode,
    required this.inWorkout,
    required String searchText,
  }) : _searchText = searchText;

  /// The movement the exercise is added as. "Last time" finds it by this.
  final String movementId;

  /// The name shown for his equipment.
  final String name;

  /// What kind of movement it is and what it works, for example
  /// `Squat · Quads, glutes`.
  final String detail;

  /// Whether a set of it needs a weight, with his equipment.
  final WeightMode weightMode;

  /// True if today's workout already has it.
  final bool inWorkout;

  /// Everything a search looks in, in small letters.
  final String _searchText;

  /// Whether every word of [query] is in the name, the kind, the muscles,
  /// or a name the library has for it. An empty search finds everything.
  bool matches(String query) => query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .every((String word) => _searchText.contains(word));
}

/// A movement of the library as the list needs it.
typedef ListedMovement = ({
  String id,
  String name,
  String pattern,
  String muscles,
  WeightMode weightMode,
});

/// The library's entry for a day without a workout. It is not an exercise.
const String _restDayMovement = 'Rest Day';

/// The list he adds an exercise from, sorted by name.
///
/// With less equipment several movements of the library come down to the
/// same exercise: with dumbbells only, Back Squat and Goblet Squat are both
/// "Dumbbell Goblet Squat". Such an exercise is listed once. It is added as
/// the movement his program uses, if it uses one of them, so that what he
/// logged for it there is its "last time" here; if not, as the first in the
/// library. It counts as [ExerciseChoice.inWorkout] if any of them is.
///
/// [inProgram] are the movements of his program, and [inWorkout] those of
/// the workout he is doing.
List<ExerciseChoice> exerciseChoices(
  Iterable<ListedMovement> movements, {
  required Set<String> inProgram,
  required Set<String> inWorkout,
}) {
  final byName = <String, List<ListedMovement>>{};
  for (final movement in movements) {
    if (movement.id == _restDayMovement) continue;
    byName.putIfAbsent(movement.name, () => <ListedMovement>[]).add(movement);
  }
  final choices = <ExerciseChoice>[];
  for (final entry in byName.entries) {
    final same = entry.value;
    final chosen = same.firstWhere(
      (m) => inProgram.contains(m.id),
      orElse: () => same.first,
    );
    choices.add(
      ExerciseChoice(
        movementId: chosen.id,
        name: entry.key,
        detail: <String>[
          chosen.pattern,
          chosen.muscles,
        ].where((String part) => part.isNotEmpty).join(' · '),
        weightMode: chosen.weightMode,
        inWorkout: same.any((m) => inWorkout.contains(m.id)),
        searchText: <String>[
          entry.key,
          for (final m in same) ...<String>[m.id, m.pattern, m.muscles],
        ].join(' ').toLowerCase(),
      ),
    );
  }
  choices.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return List<ExerciseChoice>.unmodifiable(choices);
}

/// Every movement the plan days of a program use.
Set<String> movementsOf(Iterable<PlannedWorkout> days) => <String>{
  for (final day in days)
    for (final exercise in day.exercises) exercise.movementId,
};
