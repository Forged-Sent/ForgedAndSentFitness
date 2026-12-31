import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/workout/data/seed_alternates.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_alternates.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_swap.dart';

import '../../support/fs_test_support.dart' show loadBundledWorkoutLibrary;

void main() {
  late Map<String, dynamic> seed;
  late WorkoutLibrary library;

  setUpAll(() {
    seed =
        json.decode(File('../seed/alternates.json').readAsStringSync())
            as Map<String, dynamic>;
    library = loadBundledWorkoutLibrary();
  });

  List<SwapGroup> groups(
    String movement, {
    String equipment = 'Full Gym',
    Set<String> without = const <String>{},
  }) => alternatesFor(library, movement, equipment, without: without);

  Map<String, List<String>> ids(List<SwapGroup> groups) =>
      <String, List<String>>{
        for (final group in groups)
          group.title: <String>[for (final l in group.lifts) l.movementId],
      };

  test('the copy in the app says what seed/alternates.json says, for missing '
      'equipment and low impact only', () {
    final reasons = (seed['reasons'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .where((r) => r['type'] == 'Equipment' || r['type'] == 'Impact');
    final kept = <String>[for (final r in reasons) r['id'] as String];
    final expected = <String, Map<String, List<String>>>{};
    for (final entry in (seed['alternates'] as Map<String, dynamic>).entries) {
      final listed = entry.value as Map<String, dynamic>;
      final mine = <String, List<String>>{
        for (final reason in kept)
          if ((listed[reason] as List<dynamic>?)?.isNotEmpty ?? false)
            reason: (listed[reason] as List<dynamic>).cast<String>(),
      };
      if (mine.isNotEmpty) expected[entry.key] = mine;
    }

    expect(swapDisclaimer, seed['disclaimer']);
    expect(swapReasons, <(String, String)>[
      for (final r in reasons) (r['id'] as String, r['note'] as String),
    ]);
    expect(swapAlternates, expected);
    expect(kept, <String>[
      'No Barbell',
      'No Bench',
      'No Pull-Up Bar',
      'No Cable or Machine',
      'Low Impact',
    ]);
  });

  test('pending a decision, holds cannot inherit reps or vice versa', () {
    expect(ids(groups('Leg Press'))['No Cable or Machine'], <String>[
      'Goblet Squat',
      'Split Squat',
      'Sumo Squat',
    ]);
    final pallof = ids(groups('Pallof Press'))['No Cable or Machine'] ?? [];
    expect(pallof, isNot(contains('Plank')));
    expect(pallof, isNot(contains('Side Plank')));
  });

  test('no body area and no discomfort is ever a reason', () {
    final titles = <String>{
      for (final movement in swapAlternates.keys)
        for (final group in groups(movement)) group.title,
    };
    for (final reason
        in (seed['reasons'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      if (reason['type'] == 'Injury' || reason['type'] == 'General') {
        expect(titles, isNot(contains(reason['id'])));
      }
    }
  });

  test('a lift\'s alternates come under their reason, with the name and '
      'weight rule of his equipment', () {
    final squat = groups('Back Squat');
    expect(squat.map((g) => g.title), <String>['No Barbell']);
    expect(ids(squat)['No Barbell'], <String>[
      'Goblet Squat',
      'Sumo Squat',
      'Hack Squat',
      'Leg Press',
    ]);
    final goblet = squat.single.lifts.first;
    expect(goblet.name, library.nameFor('Goblet Squat', 'Full Gym'));
    expect(goblet.weightMode, WeightMode.required);
  });

  test('under a missing bar or machine no lift\'s name asks for it, for any '
      'movement and any equipment', () {
    for (final equipment in <String>[
      'Full Gym',
      'Dumbbells Only',
      'Bodyweight Only',
      'Home Gym (Barbell + Dumbbells)',
    ]) {
      for (final movement in swapAlternates.keys) {
        for (final group in groups(movement, equipment: equipment)) {
          for (final lift in group.lifts) {
            if (group.title == 'No Barbell') {
              expect(lift.name, isNot(contains('Barbell')), reason: movement);
            }
            if (group.title == 'No Bench') {
              expect(
                lift.name.toLowerCase(),
                isNot(contains('bench')),
                reason: '$movement, $equipment',
              );
            }
            if (group.title == 'No Pull-Up Bar') {
              expect(
                lift.name,
                isNot(matches('Pull-Up|Chin-Up|Hanging|Parallel Bar')),
                reason: '$movement, $equipment',
              );
            }
            if (group.title == 'No Cable or Machine') {
              expect(lift.name, isNot(contains('Cable')), reason: movement);
              expect(lift.name, isNot(contains('Machine')), reason: movement);
            }
          }
        }
      }
    }
  });

  test('leaving those out leaves the others: known lifts, by name', () {
    List<String> named(String movement, String reason, String equipment) =>
        <String>[
          for (final group in groups(movement, equipment: equipment))
            if (group.title == reason)
              for (final lift in group.lifts) lift.name,
        ];
    expect(named('Back Squat', 'No Barbell', 'Full Gym'), <String>[
      'Dumbbell Goblet Squat',
      'Dumbbell Sumo Squat',
      'Hack Squat Machine',
      'Leg Press Machine',
    ]);
    const home = 'Home Gym (Barbell + Dumbbells)';
    for (final equipment in <String>['Full Gym', 'Dumbbells Only', home]) {
      expect(
        named('Close-Grip Bench Press', 'No Barbell', equipment),
        contains('Dumbbell Floor Press'),
        reason: equipment,
      );
      expect(
        named('Bench Press', 'No Bench', equipment),
        contains('Push-Up'),
        reason: equipment,
      );
    }
  });

  test('a lift that has alternates has some to show, with any equipment', () {
    for (final equipment in <String>[
      'Full Gym',
      'Dumbbells Only',
      'Bodyweight Only',
      'Home Gym (Barbell + Dumbbells)',
    ]) {
      for (final movement in swapAlternates.keys) {
        if (!hasAlternates(movement, without: const <String>{})) continue;
        expect(
          groups(movement, equipment: equipment),
          isNotEmpty,
          reason: '$movement, $equipment',
        );
      }
    }
  });

  test('and so has every lift of the program on its own day, where "Alt" '
      'stands', () {
    for (final equipment in <String>[
      'Full Gym',
      'Dumbbells Only',
      'Bodyweight Only',
      'Home Gym (Barbell + Dumbbells)',
    ]) {
      for (final day in library.days) {
        final held = <String>{for (final e in day.exercises) e.movementId};
        for (final lift in held) {
          if (!hasAlternates(lift, without: held)) continue;
          expect(
            groups(lift, equipment: equipment, without: held),
            isNotEmpty,
            reason: '$lift, day ${day.day}, $equipment',
          );
        }
      }
    }
  });

  test('a movement the session holds already is left out, and a reason with '
      'nothing left goes', () {
    expect(
      ids(
        groups('Back Squat', without: <String>{'Goblet Squat', 'Leg Press'}),
      )['No Barbell'],
      <String>['Sumo Squat', 'Hack Squat'],
    );
    const all = <String>{
      'Goblet Squat',
      'Sumo Squat',
      'Hack Squat',
      'Leg Press',
    };
    expect(groups('Back Squat', without: all), isEmpty);
    expect(hasAlternates('Back Squat', without: all), isFalse);
    expect(hasAlternates('Back Squat', without: const <String>{}), isTrue);
    expect(hasAlternates('No such lift', without: const <String>{}), isFalse);
  });
}
