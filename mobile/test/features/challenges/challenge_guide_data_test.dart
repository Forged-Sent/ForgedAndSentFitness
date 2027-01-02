import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/challenges/data/challenge_guide_loader.dart';

// The source mixes three proposed scoring rules into activity descriptions.
// Nothing else in those six descriptions is changed.
String? _instructions(Object? value) {
  if (value == null) return null;
  final source = value as String;
  for (final tail in const [
    ' Ranked within the mode you choose.',
    ' Score is total reps.',
    ' Score is total reps plus plank seconds.',
  ]) {
    if (source.endsWith(tail))
      return source.substring(0, source.length - tail.length);
  }
  return source;
}

void main() {
  const loader = ChallengeGuideLoader();
  final seed =
      jsonDecode(File('../seed/weekly-challenges.json').readAsStringSync())
          as Map<String, dynamic>;
  final asset =
      jsonDecode(File('assets/content/challenge_guide.json').readAsStringSync())
          as Map<String, dynamic>;

  test('asset is exactly the allowlisted projection of all 156 challenges', () {
    final seasons = {
      for (final s in seed['seasons'] as List) s['id']: s['name'],
    };
    final weeks = seed['weeks'] as List;
    final projected = <Map<String, Object?>>[];
    for (final week in weeks) {
      final challenges = <Map<String, Object?>>[];
      for (final row in week['challenges'] as List) {
        challenges.add({
          'slot': row['slot'],
          'name': row['name'],
          'description': _instructions(row['description']),
          'equipment': row['equipment'],
          'scripture': row['scripture'],
          'scaleDown': row['scaleDown'],
          'alternate': _instructions(
            (row['alternate'] as Map?)?['description'],
          ),
          'target': row['target'],
          'unit': row['unit'],
        });
      }
      projected.add({
        'number': week['week'],
        'seasonName': seasons[week['season']],
        'challenges': challenges,
      });
    }
    expect(asset, {'weeks': projected});
    final guide = loader.fromJson(jsonEncode(asset));
    expect(guide.weeks.length, 52);
    expect(guide.weeks.expand((week) => week.challenges).length, 156);
    for (var i = 0; i < guide.weeks.length; i++) {
      final week = guide.weeks[i];
      expect(week.number, i + 1);
      expect(week.seasonName, projected[i]['seasonName']);
      final expected = projected[i]['challenges'] as List<Map<String, Object?>>;
      for (var j = 0; j < 3; j++) {
        final c = week.challenges[j];
        expect({
          'slot': c.slot,
          'name': c.name,
          'description': c.description,
          'equipment': c.equipment,
          'scripture': c.scripture,
          'scaleDown': c.scaleDown,
          'alternate': c.alternate,
          'target': c.target,
          'unit': c.unit,
        }, expected[j]);
      }
    }
    expect(() => guide.weeks.clear(), throwsUnsupportedError);
    expect(() => guide.weeks.first.challenges.clear(), throwsUnsupportedError);
  });

  test('rejects invalid, unordered and unexpected fields', () {
    Map<String, dynamic> copy() =>
        jsonDecode(jsonEncode(asset)) as Map<String, dynamic>;
    void rejects(void Function(Map<String, dynamic>) change) {
      final value = copy();
      change(value);
      expect(() => loader.fromJson(jsonEncode(value)), throwsFormatException);
    }

    rejects((v) => (v['weeks'] as List).removeLast());
    rejects((v) => v['weeks'][0]['number'] = 2);
    rejects((v) => v['weeks'][0]['challenges'][0]['slot'] = 'iron');
    rejects((v) => v['weeks'][0]['challenges'][0]['target'] = 'five');
    rejects((v) => v['weeks'][0]['challenges'][0]['name'] = '  ');
    rejects(
      (v) => v['weeks'][0]['challenges'][0]['alternate'] = {'description': 'x'},
    );
    rejects((v) => v['weeks'][0]['challenges'][0]['points'] = 50);
    rejects((v) => v['scoring'] = {});
    expect(() => loader.fromJson('not json'), throwsFormatException);
  });
}
