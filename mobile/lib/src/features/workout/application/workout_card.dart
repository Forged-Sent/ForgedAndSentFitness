import 'dart:convert';

import '../../../core/local_date.dart';
import '../data/workout_library.dart';
import '../domain/personal_record.dart';
import '../domain/prescription.dart';
import '../domain/workout_plan.dart';
import '../domain/workout_session.dart';

/// Names for a card are resolved from the bundled movement catalog. The
/// ordinary workout library can fall back to an unknown movement's raw ID.
class WorkoutCardCatalog {
  WorkoutCardCatalog._(this._names);

  factory WorkoutCardCatalog.fromJson(String json) {
    final source = jsonDecode(json) as Map<String, dynamic>;
    return WorkoutCardCatalog._({
      for (final MapEntry(key: id, value: movement) in source.entries)
        id:
            ((movement as Map<String, dynamic>)['byEquipment']
                        as Map<String, dynamic>? ??
                    const {})
                .cast<String, String>(),
    });
  }

  final Map<String, Map<String, String>> _names;

  String? _nameOf(SessionExercise exercise) {
    final names = _names[exercise.movementId];
    if (names == null) return null;
    for (final name in names.values) {
      if (name == exercise.name) return name;
    }
    return names[WorkoutPlan.defaultEquipment];
  }
}

/// The only data offered to the on-device card renderer (Workout-Q17).
/// It holds no reference to the workout, exercise IDs or private text.
class WorkoutCard {
  WorkoutCard._({
    required this.title,
    required this.day,
    required this.duration,
    required this.volumeLb,
    required Iterable<WorkoutCardExercise> exercises,
  }) : exercises = List<WorkoutCardExercise>.unmodifiable(exercises);

  final String? title;
  final LocalDate day;
  final Duration duration;
  final int volumeLb;
  final List<WorkoutCardExercise> exercises;
}

class WorkoutCardExercise {
  WorkoutCardExercise._({
    required this.name,
    required this.weightPr,
    required this.volumePr,
    required Iterable<WorkoutCardSet> sets,
  }) : sets = List<WorkoutCardSet>.unmodifiable(sets);

  final String name;
  final bool weightPr;
  final bool volumePr;
  final List<WorkoutCardSet> sets;
}

class WorkoutCardSet {
  const WorkoutCardSet._({
    required this.measure,
    required this.amount,
    required this.weightLb,
    required this.isWarmUp,
    required this.addedWeight,
  });

  final SetMeasure measure;

  /// Reps or seconds. A tick has no numeric amount.
  final int? amount;
  final double? weightLb;
  final bool isWarmUp;
  final bool addedWeight;
}

/// Projects the saved snapshot for the current owner. [records] is the
/// summary's result for that same workout, already computed by Workout-Q16.
/// An unavailable library leaves the title off and unresolved names generic.
WorkoutCard? projectWorkoutCard(
  WorkoutSession? session, {
  required String ownerId,
  required WorkoutLibrary? library,
  required WorkoutCardCatalog? catalog,
  required Map<String, PersonalRecord> records,
}) {
  if (session == null || session.ownerId != ownerId || !session.finished) {
    return null;
  }
  final exercises = <WorkoutCardExercise>[];
  for (final exercise in session.exercises) {
    final counted = exercise.countedSets;
    if (counted.isEmpty) continue;
    final record = records[exercise.id];
    exercises.add(
      WorkoutCardExercise._(
        name: catalog?._nameOf(exercise) ?? 'Another exercise',
        weightPr: record?.weight != null,
        volumePr: record?.volume != null,
        sets: counted.map((set) => _cardSet(exercise, set)),
      ),
    );
  }
  return WorkoutCard._(
    title: _planTitle(session, library),
    day: session.day,
    duration: session.elapsedAt(session.finishedAtUtc!),
    volumeLb: session.totals.volumeLb,
    exercises: exercises,
  );
}

WorkoutCardSet _cardSet(SessionExercise exercise, SessionSet set) {
  final isTick = exercise.measure == SetMeasure.tick;
  final load = set.weightLb;
  final weight = !isTick && load != null && load > 0 ? load : null;
  return WorkoutCardSet._(
    measure: exercise.measure,
    amount: isTick ? null : set.reps,
    weightLb: weight,
    isWarmUp: set.isWarmUp,
    addedWeight: weight != null && exercise.weightMode != WeightMode.required,
  );
}

String? _planTitle(WorkoutSession session, WorkoutLibrary? library) {
  // The personal-workout storage format uses a sentinel outside the plan.
  const ownWorkout = 'Member workout';
  if (session.program == ownWorkout &&
      session.sessionType == ownWorkout &&
      session.planDay == 0 &&
      session.planWeek == 0) {
    return 'My own workout';
  }
  if (library == null || session.program != WorkoutLibrary.program) return null;
  for (final day in library.days) {
    if (day.day == session.planDay &&
        day.week == session.planWeek &&
        day.sessionType == session.sessionType) {
      return day.title;
    }
  }
  return null;
}
