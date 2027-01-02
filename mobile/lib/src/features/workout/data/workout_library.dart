import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local_date.dart';
import '../../devotional/data/devotional_library.dart' show assetBundleProvider;
import '../domain/prescription.dart';
import '../domain/week_order.dart';
import '../domain/workout_plan.dart';

/// The workout content bundled with the app. Nothing is fetched at runtime.
///
/// Three files, each kept identical to its source by a test:
/// - `workouts_forged.json`: the Forged program's 365 plan days, a copy of
///   the `Forged` list in the repository's `seed/workouts.json`;
/// - `movements.json`: a copy of `seed/movements.json`, read here only for
///   each movement's name per equipment setup, whether a set of it needs a
///   weight there (`weightByEquipment`), its pattern and its muscles;
/// - `workout_prayer.json`: the lines of `WORKOUT_PRAYER` inside
///   `index.html`, which exist nowhere else.
///
/// Build step S3 bundles the Forged program only.
class WorkoutLibrary {
  WorkoutLibrary._({
    required this.days,
    required this.movements,
    required Map<String, Map<String, String>> names,
    required Map<String, Map<String, WeightMode>> weights,
    required this.prayerLines,
  }) : _names = names,
       _weights = weights;

  static const String workoutsAsset = 'assets/content/workouts_forged.json';
  static const String movementsAsset = 'assets/content/movements.json';
  static const String prayerAsset = 'assets/content/workout_prayer.json';

  /// The only program in the bundle.
  static const String program = WorkoutPlan.defaultProgram;

  factory WorkoutLibrary.fromJson({
    required String workouts,
    required String movements,
    required String prayer,
  }) {
    final days = <PlannedWorkout>[
      for (final entry
          in (json.decode(workouts) as List<dynamic>)
              .cast<Map<String, dynamic>>())
        PlannedWorkout(
          superset: readSupersetMark(
            entry['superset'],
            (entry['exercises'] as List<dynamic>).length,
          ),
          day: (entry['day'] as num).toInt(),
          week: (entry['week'] as num).toInt(),
          templateDay: (entry['templateDay'] as num).toInt(),
          sessionType: entry['sessionType'] as String,
          title: entry['title'] as String,
          minutes: (entry['minutes'] as num).toInt(),
          exercises: List<PlannedExercise>.unmodifiable(<PlannedExercise>[
            for (final exercise
                in (entry['exercises'] as List<dynamic>).cast<List<dynamic>>())
              PlannedExercise(
                movementId: exercise[0] as String,
                prescription: exercise[1] as String,
              ),
          ]),
        ),
    ];
    final names = <String, Map<String, String>>{
      for (final entry
          in (json.decode(movements) as Map<String, dynamic>).entries)
        entry.key:
            ((entry.value as Map<String, dynamic>)['byEquipment']
                        as Map<String, dynamic>? ??
                    const <String, dynamic>{})
                .cast<String, String>(),
    };
    final movementList = <Movement>[
      for (final entry
          in (json.decode(movements) as Map<String, dynamic>).entries)
        Movement(
          id: entry.key,
          pattern:
              (entry.value as Map<String, dynamic>)['pattern'] as String? ?? '',
          muscles:
              (entry.value as Map<String, dynamic>)['muscles'] as String? ?? '',
        ),
    ];
    final weights = <String, Map<String, WeightMode>>{
      for (final entry
          in (json.decode(movements) as Map<String, dynamic>).entries)
        entry.key: <String, WeightMode>{
          for (final setup
              in ((entry.value as Map<String, dynamic>)['weightByEquipment']
                          as Map<String, dynamic>? ??
                      const <String, dynamic>{})
                  .entries)
            setup.key: _weightMode(entry.key, setup.key, setup.value),
        },
    };
    final lines = (json.decode(prayer) as Map<String, dynamic>)['lines'];
    return WorkoutLibrary._(
      days: List<PlannedWorkout>.unmodifiable(days),
      movements: List<Movement>.unmodifiable(movementList),
      names: names,
      weights: weights,
      prayerLines: List<String>.unmodifiable(
        (lines as List<dynamic>).cast<String>(),
      ),
    );
  }

  static Future<WorkoutLibrary> load(AssetBundle bundle) async {
    return WorkoutLibrary.fromJson(
      workouts: await bundle.loadString(workoutsAsset),
      movements: await bundle.loadString(movementsAsset),
      prayer: await bundle.loadString(prayerAsset),
    );
  }

  /// The program's plan days, in order.
  final List<PlannedWorkout> days;

  /// Every movement of the library, in the file's order.
  final List<Movement> movements;

  final Map<String, Map<String, String>> _names;

  final Map<String, Map<String, WeightMode>> _weights;

  /// The workout prayer, one paragraph per entry. The last is "Amen."
  final List<String> prayerLines;

  /// The name a movement is shown by for [equipment]: the prototype's
  /// `moveName`. A movement the library does not know keeps its own name.
  String nameFor(String movementId, String equipment) =>
      _names[movementId]?[equipment] ?? movementId;

  /// Whether a set of [movementId] needs a weight for [equipment], as
  /// `seed/movements.json` says in the movement's `weightByEquipment`.
  ///
  /// A movement or setup the file says nothing for may take a weight and
  /// never needs one: the box is there, and reps alone log the set. The
  /// bundled file has a value for every movement and setup, which a test
  /// holds it to, so this is only for content that is missing.
  WeightMode weightModeOf(String movementId, String equipment) =>
      _weights[movementId]?[equipment] ?? WeightMode.optional;

  /// What [plan] holds for [date], in the order he gave that week's days:
  /// [order], which must be the order of the week [date] is in. Without one
  /// it is the plan's own order.
  PlanDay dayFor(WorkoutPlan plan, LocalDate date, [WeekOrder? order]) {
    assert(order == null || order.monday == mondayOf(date));
    return planDayFor(plan, days, order?.sourceOf(date) ?? date);
  }
}

/// What the list he adds an exercise from says of one movement.
class Movement {
  const Movement({
    required this.id,
    required this.pattern,
    required this.muscles,
  });

  /// The movement's key in the library. Its shown name depends on his
  /// equipment: [WorkoutLibrary.nameFor].
  final String id;

  /// For example `Squat` or `Horizontal pull`.
  final String pattern;

  /// For example `Quads, glutes`.
  final String muscles;
}

/// One value of `weightByEquipment`: `required`, `optional` or `none`, the
/// names of [WeightMode]. Any other value is a mistake in the file, and is
/// said by movement and setup.
WeightMode _weightMode(String movementId, String setup, Object? value) {
  for (final mode in WeightMode.values) {
    if (mode.name == value) return mode;
  }
  throw FormatException(
    'movements.json: "$movementId" has weightByEquipment "$setup": '
    '"$value"; use one of ${WeightMode.values.map((m) => m.name).join(', ')}',
  );
}

final workoutLibraryProvider = FutureProvider<WorkoutLibrary>(
  (ref) => WorkoutLibrary.load(ref.watch(assetBundleProvider)),
);
