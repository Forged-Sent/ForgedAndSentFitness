import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/challenge_guide.dart';

/// Loads only the display projection, without reading or writing member data.
class ChallengeGuideLoader {
  const ChallengeGuideLoader();

  static const asset = 'assets/content/challenge_guide.json';

  Future<ChallengeGuide> load(AssetBundle bundle) async =>
      fromJson(await bundle.loadString(asset));

  ChallengeGuide fromJson(String text) {
    final root = _object(jsonDecode(text), {'weeks'});
    final rawWeeks = _list(root['weeks']);
    if (rawWeeks.length != 52) throw const FormatException('Invalid guide');
    final weeks = <ChallengeWeek>[];
    for (var i = 0; i < rawWeeks.length; i++) {
      final week = _object(rawWeeks[i], {'number', 'seasonName', 'challenges'});
      if (week['number'] is! int || week['number'] != i + 1) {
        throw const FormatException('Invalid guide');
      }
      final entries = _list(week['challenges']);
      const slots = ['family', 'iron', 'endure'];
      if (entries.length != slots.length)
        throw const FormatException('Invalid guide');
      final challenges = <GuideChallenge>[];
      for (var j = 0; j < slots.length; j++) {
        final row = _object(entries[j], {
          'slot',
          'name',
          'description',
          'equipment',
          'scripture',
          'scaleDown',
          'alternate',
          'target',
          'unit',
        });
        if (row['slot'] != slots[j] ||
            row['target'] is! num ||
            !(row['target'] as num).isFinite ||
            (row['target'] as num) < 0) {
          throw const FormatException('Invalid guide');
        }
        challenges.add(
          GuideChallenge(
            slot: slots[j],
            name: _text(row['name']),
            description: _text(row['description']),
            equipment: _text(row['equipment']),
            scripture: _optional(row['scripture']),
            scaleDown: _optional(row['scaleDown']),
            alternate: _optional(row['alternate']),
            target: row['target'] as num,
            unit: _text(row['unit']),
          ),
        );
      }
      weeks.add(
        ChallengeWeek(
          number: i + 1,
          seasonName: _text(week['seasonName']),
          challenges: challenges,
        ),
      );
    }
    return ChallengeGuide(weeks: weeks);
  }
}

Map<String, dynamic> _object(Object? value, Set<String> keys) {
  if (value is! Map<String, dynamic> ||
      value.length != keys.length ||
      !value.keys.toSet().containsAll(keys)) {
    throw const FormatException('Invalid guide');
  }
  return value;
}

List<dynamic> _list(Object? value) {
  if (value is! List<dynamic>) throw const FormatException('Invalid guide');
  return value;
}

String _text(Object? value) {
  if (value is! String || value.trim().isEmpty)
    throw const FormatException('Invalid guide');
  return value;
}

String? _optional(Object? value) => value == null ? null : _text(value);
