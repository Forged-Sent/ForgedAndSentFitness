import 'prescription.dart';
import 'workout_plan.dart';

/// One exercise of the list he adds one from: a name as his equipment has
/// it, and the movement of the library that stands behind it.
class ExerciseChoice {
  ExerciseChoice({
    required this.movementId,
    required this.name,
    required this.detail,
    required this.weightMode,
    required this.inWorkout,
    List<String> aliases = const [],
    List<String> alternateMovementIds = const [],
  }) : _exactNames = {
         name,
         movementId,
         ...alternateMovementIds,
       }.map(_phrase).toSet(),
       _literal = _fold([name, ...aliases].join(' ')),
       _compact = [name, ...aliases].map(_compactField).join(' ');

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

  // Spaces separate independent fields, even in the compact index.
  // "barbellcurl" can match "Barbell Curl", but a name cannot run into
  // a muscle or the next alternate name.
  final Set<String> _exactNames;
  final String _literal;
  final String _compact;

  /// Whether the query names the row exactly as it appears on screen.
  bool matchesDisplayNameExactly(String query) =>
      _phrase(name) == _phrase(query);

  /// A full display name or library movement name, including movements
  /// represented by this same equipment row.
  bool matchesNameExactly(String query) => _exactNames.contains(_phrase(query));

  /// A full name with joiners omitted, such as "pullup" for "Pull-Up".
  bool matchesCompactName(String query) {
    final compact = _compactField(query);
    return compact.isNotEmpty &&
        _exactNames.any((name) => _compactField(name) == compact);
  }

  /// Every word has to occur, in any order. A query of punctuation alone
  /// stays literal, so a lone dash never becomes an empty match.
  bool matches(String query) => _containsAll(_words(query));

  bool _containsAll(List<({String literal, String compact})> words) =>
      words.every(
        (word) => word.compact.isEmpty
            ? _literal.contains(word.literal)
            : _compact.contains(word.compact),
      );

  /// Tokenize a search once for the entire picker.
  static List<ExerciseChoice> matching(
    Iterable<ExerciseChoice> choices,
    String query,
  ) {
    final words = _words(query);
    return [
      for (final c in choices)
        if (c._containsAll(words)) c,
    ];
  }
}

final _dash = RegExp('[‐‑‒–—−]');
final _apostrophe = RegExp('[‘’ʼ]');
final _space = RegExp(r'\s+');
final _joiner = RegExp(r"[-'\s]");

String _fold(String text) =>
    text.toLowerCase().replaceAll(_dash, '-').replaceAll(_apostrophe, "'");

String _phrase(String text) => _fold(text).trim().replaceAll(_space, ' ');

String _compactField(String text) => _fold(text).replaceAll(_joiner, '');

List<({String literal, String compact})> _words(String query) => [
  for (final word in _fold(query).split(_space))
    if (word.isNotEmpty) (literal: word, compact: word.replaceAll(_joiner, '')),
];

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
        alternateMovementIds: [for (final m in same) m.id],
        aliases: <String>[
          for (final m in same) ...<String>[m.id, m.pattern, m.muscles],
        ],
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
