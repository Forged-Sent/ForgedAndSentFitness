import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';

import '../../support/fs_test_support.dart';

/// The four equipment setups every movement in `seed/movements.json` names.
const List<String> _setups = <String>[
  'Full Gym',
  'Home Gym (Barbell + Dumbbells)',
  'Dumbbells Only',
  'Bodyweight Only',
];

/// Values in `weightByEquipment` changed on purpose after the field was
/// added, by movement and setup, each with the value it has now. Empty:
/// every value is the one the name rule gave. A change to a value adds its
/// movement and setup here, in the same pull request, so the test below
/// keeps showing that nothing else moved.
const Map<(String, String), WeightMode> _changedOnPurpose =
    <(String, String), WeightMode>{};

/// `seed/movements.json`, read from the repository. Tests run in `mobile/`.
Map<String, dynamic> _seedMovements() =>
    json.decode(File('../seed/movements.json').readAsStringSync())
        as Map<String, dynamic>;

/// A library built from [movements] alone, with no plan days and no prayer.
WorkoutLibrary _libraryOf(Map<String, Object?> movements) =>
    WorkoutLibrary.fromJson(
      workouts: '[]',
      movements: json.encode(movements),
      prayer: '{"lines": []}',
    );

void main() {
  final seed = _seedMovements();
  final library = loadBundledWorkoutLibrary();

  group('whether a set needs a weight comes from seed/movements.json', () {
    test('the bundled copy gives the same values as seed/, also where the '
        'app would fall back', () {
      // Compared as written, so a value missing from the copy cannot hide
      // behind the fallback of weightModeOf.
      final bundled =
          json.decode(File(WorkoutLibrary.movementsAsset).readAsStringSync())
              as Map<String, dynamic>;
      expect(bundled.keys, unorderedEquals(seed.keys));
      for (final MapEntry(key: id, value: movement) in seed.entries) {
        expect(
          (bundled[id] as Map<String, dynamic>)['weightByEquipment'],
          (movement as Map<String, dynamic>)['weightByEquipment'],
          reason: id,
        );
      }
    });

    test('every movement gives one of the three values for each of its four '
        'setups, and for no other', () {
      for (final MapEntry(key: id, value: movement) in seed.entries) {
        final fields = movement as Map<String, dynamic>;
        final names = fields['byEquipment'] as Map<String, dynamic>;
        final weights = fields['weightByEquipment'] as Map<String, dynamic>?;

        expect(names.keys, unorderedEquals(_setups), reason: id);
        expect(weights, isNotNull, reason: '$id has no weightByEquipment');
        expect(weights!.keys, unorderedEquals(_setups), reason: id);
        for (final value in weights.values) {
          expect(
            <String>['required', 'optional', 'none'],
            contains(value),
            reason: id,
          );
        }
      }
    });

    test('every value is the one the name rule gave when the field was '
        'added, for every name in the file', () {
      final names = <String>{};
      final counts = <WeightMode, int>{};
      var pairs = 0;
      for (final MapEntry(key: id, value: movement) in seed.entries) {
        final fields = movement as Map<String, dynamic>;
        final byEquipment = fields['byEquipment'] as Map<String, dynamic>;
        final inSeed = fields['weightByEquipment'] as Map<String, dynamic>;
        final bodyweightName = byEquipment['Bodyweight Only'] as String;
        for (final setup in _setups) {
          final shown = byEquipment[setup] as String;
          final expected =
              _changedOnPurpose[(id, setup)] ??
              _nameRuleAt4f26f6e(
                shownName: shown,
                bodyweightName: bodyweightName,
              );
          final given = library.weightModeOf(id, setup);

          // What the app reads is what seed/ says, and both are the rule's.
          expect(given.name, inSeed[setup], reason: '$id, $setup: "$shown"');
          expect(given, expected, reason: '$id, $setup: "$shown"');
          pairs++;
          names.add(shown);
          counts[given] = (counts[given] ?? 0) + 1;
        }
      }

      // The file as it stood when the field was added: 218 movements, four
      // setups each, 438 different names. A change to the movements
      // changes these numbers in the same pull request.
      expect(seed, hasLength(218));
      expect(pairs, 872);
      expect(names, hasLength(438));
      expect(counts, <WeightMode, int>{
        WeightMode.required: 396,
        WeightMode.none: 460,
        WeightMode.optional: 16,
      });
    });

    test('the app reads the value, not the name', () {
      // Each name says the opposite of its value, by the old rule.
      final names = <String, String>{
        for (final setup in _setups) setup: 'Band Pull-Apart',
      };
      final fromFile = _libraryOf(<String, Object?>{
        'Band Pull-Apart': <String, Object?>{
          'byEquipment': names,
          'weightByEquipment': <String, String>{
            'Full Gym': 'none',
            'Home Gym (Barbell + Dumbbells)': 'optional',
            'Dumbbells Only': 'none',
            'Bodyweight Only': 'required',
          },
        },
      });

      expect(
        _nameRuleAt4f26f6e(
          shownName: 'Band Pull-Apart',
          bodyweightName: 'Band Pull-Apart',
        ),
        WeightMode.required,
      );
      expect(
        fromFile.weightModeOf('Band Pull-Apart', 'Full Gym'),
        WeightMode.none,
      );
      expect(
        fromFile.weightModeOf(
          'Band Pull-Apart',
          'Home Gym (Barbell + Dumbbells)',
        ),
        WeightMode.optional,
      );
      expect(
        fromFile.weightModeOf('Band Pull-Apart', 'Bodyweight Only'),
        WeightMode.required,
      );
    });

    test('a movement or setup the file says nothing for may take a weight '
        'and never needs one', () {
      final sparse = _libraryOf(<String, Object?>{
        'Barbell Curl': <String, Object?>{
          'byEquipment': <String, String>{'Full Gym': 'Barbell Curl'},
        },
      });

      expect(
        sparse.weightModeOf('Barbell Curl', 'Full Gym'),
        WeightMode.optional,
      );
      expect(
        library.weightModeOf('Not a movement', 'Full Gym'),
        WeightMode.optional,
      );
      expect(
        library.weightModeOf('Back Squat', 'Not a setup'),
        WeightMode.optional,
      );
    });

    test('a value that is not one of the three is refused, by movement and '
        'setup', () {
      expect(
        () => _libraryOf(<String, Object?>{
          'Back Squat': <String, Object?>{
            'byEquipment': <String, String>{'Full Gym': 'Barbell Back Squat'},
            'weightByEquipment': <String, String>{'Full Gym': 'heavy'},
          },
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Back Squat'),
              contains('Full Gym'),
              contains('heavy'),
            ),
          ),
        ),
      );
    });

    test('a loaded lift needs one', () {
      for (final movement in <String>[
        'Back Squat',
        'Bench Press',
        'Deadlift',
        'Barbell Row',
        'Cable Curl',
      ]) {
        expect(
          library.weightModeOf(movement, 'Full Gym'),
          WeightMode.required,
          reason: movement,
        );
      }
    });

    test('a bodyweight move does not', () {
      for (final movement in <String>['Plank', 'Bird Dog', 'Deep Squat Hold']) {
        expect(
          library.weightModeOf(movement, 'Full Gym'),
          WeightMode.none,
          reason: movement,
        );
      }
    });

    test('a pull-up may take added weight, and never needs it', () {
      expect(library.nameFor('Pull-Up', 'Full Gym'), contains('Pull-Up'));
      expect(library.weightModeOf('Pull-Up', 'Full Gym'), WeightMode.optional);
    });

    test('every movement of the Forged program resolves to a name and a '
        'value of its own', () {
      for (final day in library.days) {
        for (final exercise in day.exercises) {
          final movement = seed[exercise.movementId] as Map<String, dynamic>?;
          expect(movement, isNotNull, reason: exercise.movementId);
          final name =
              (movement!['byEquipment'] as Map<String, dynamic>)['Full Gym']
                  as String?;
          final weight =
              (movement['weightByEquipment']
                  as Map<String, dynamic>?)?['Full Gym'];

          // Its own name from seed/, not the id the library falls back to.
          expect(name?.trim(), isNotEmpty, reason: exercise.movementId);
          expect(
            library.nameFor(exercise.movementId, 'Full Gym'),
            name,
            reason: exercise.movementId,
          );
          expect(weight, isNotNull, reason: exercise.movementId);
          expect(
            library.weightModeOf(exercise.movementId, 'Full Gym').name,
            weight,
            reason: exercise.movementId,
          );
        }
      }
    });
  });

  group('the frozen copy of the name rule', () {
    test('a name with no clue is decided by what a man with no equipment '
        'would do instead', () {
      expect(
        _nameRuleAt4f26f6e(
          shownName: 'Zercher Carry',
          bodyweightName: 'Bear Hug',
        ),
        WeightMode.required,
      );
      expect(
        _nameRuleAt4f26f6e(
          shownName: 'Cossack Squat',
          bodyweightName: 'Cossack Squat',
        ),
        WeightMode.none,
      );
    });

    test('a pull-up may take a weight unless it is assisted or scapular', () {
      for (final (name, mode) in <(String, WeightMode)>[
        ('Pull-Up', WeightMode.optional),
        ('Parallel Bar Dip', WeightMode.optional),
        ('Scapular Pull-Up', WeightMode.none),
        ('Push-Up', WeightMode.none),
      ]) {
        expect(
          _nameRuleAt4f26f6e(shownName: name, bodyweightName: 'Push-Up'),
          mode,
          reason: name,
        );
      }
    });
  });
}

// The rule the app used until the field was added: the prototype's
// `needsWeight` and `canAddWeight` (index.html), as `weightModeFor` in
// `lib/src/features/workout/domain/prescription.dart` held it at commit
// 4f26f6e. Frozen here, and only here, so the test above can show that the
// field says what the rule said. Do not use it anywhere else and do not
// change it: a value changed on purpose goes in [_changedOnPurpose].
final RegExp _loaded = RegExp(
  r'barbell|dumbbell|kettlebell|cable|machine|weighted|loaded|plate|sled|'
  r'landmine|\bez\b|trap bar|medicine ball|backpack|band|pulldown|'
  r'press(?!-)|smith|hack|sandbag|bike|rower|rowing|ski|treadmill',
  caseSensitive: false,
);
final RegExp _bodyweight = RegExp(
  r'pull-up|chin-up|push-up|\bdip|plank|burpee|inverted row|hanging|'
  r'bodyweight|air squat|crawl|climber|hold|bridge|crunch|sit-up|jumping|'
  r'jack|high knees|shadow|sprawl|hollow|bird dog|dead bug|superman|'
  r'wall sit|pistol|nordic|leg raise|knee raise|skater|broad jump|box jump|'
  r'jump squat|tuck jump|bear|inchworm|stretch|rotation',
  caseSensitive: false,
);
final RegExp _bodyweightMore = RegExp(
  r'bounding|road ride|brisk walk|l-sit|slider hamstring|thoracic extension|'
  r'ab wheel|battle rope|dead hang|elliptical|reverse hyperextension|'
  r'prone back extension|back extension \(45',
  caseSensitive: false,
);
final RegExp _canAddWeight = RegExp(
  r'pull-up|chin-up|\bdips?\b|back extension \(45',
  caseSensitive: false,
);
final RegExp _neverAddWeight = RegExp(
  r'scapular|assisted|band',
  caseSensitive: false,
);

WeightMode _nameRuleAt4f26f6e({
  required String shownName,
  required String bodyweightName,
}) {
  final bool needsWeight;
  if (_loaded.hasMatch(shownName)) {
    needsWeight = true;
  } else if (_bodyweight.hasMatch(shownName) ||
      _bodyweightMore.hasMatch(shownName)) {
    needsWeight = false;
  } else {
    needsWeight = shownName != bodyweightName;
  }
  if (needsWeight) return WeightMode.required;
  return _canAddWeight.hasMatch(shownName) &&
          !_neverAddWeight.hasMatch(shownName)
      ? WeightMode.optional
      : WeightMode.none;
}
