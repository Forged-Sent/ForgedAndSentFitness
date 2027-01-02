import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/challenges/data/challenge_guide_loader.dart';
import 'package:forged_and_sent/src/features/challenges/domain/challenge_index.dart';

void main() {
  final guide = const ChallengeGuideLoader().fromJson(
    File(ChallengeGuideLoader.asset).readAsStringSync(),
  );
  final index = ChallengeIndex(guide);
  test('browse exactly the type and listed equipment across all weeks', () {
    final all = [
      for (final week in guide.weeks)
        for (final challenge in week.challenges)
          (week: week.number, challenge: challenge),
    ];
    final labels = all.map((hit) => hit.challenge.equipment).toSet().toList()
      ..sort();
    expect(index.equipment, labels);
    for (final slot in [null, 'family', 'iron', 'endure']) {
      for (final label in [null, ...labels]) {
        if (slot == null && label == null) continue;
        final selected = all.where(
          (hit) =>
              (slot == null || hit.challenge.slot == slot) &&
              (label == null || hit.challenge.equipment == label),
        );
        expect(
          index.search('', slot: slot, equipment: label),
          selected,
          reason: '$slot / $label',
        );
        expect(index.search('  ', slot: slot, equipment: label), selected);
      }
    }
    expect(index.search('', equipment: 'None'), hasLength(88));
    expect(index.search('', slot: 'iron', equipment: 'Backpack'), hasLength(1));
    expect(index.search('', slot: 'family', equipment: 'Backpack'), isEmpty);
  });

  test(
    'filters always narrow existing search including numbers and punctuation',
    () {
      for (final query in [
        'iron',
        'week 2',
        'pull',
        'Iron Sharpens Iron',
        'found 50',
        '---',
        'week 52',
      ]) {
        final plain = index.search(query);
        for (final slot in ['family', 'iron', 'endure']) {
          expect(
            index.search(query, slot: slot),
            plain.where((item) => item.challenge.slot == slot),
            reason: '$slot / $query',
          );
          expect(
            index.search(query, slot: slot, equipment: 'None'),
            plain.where(
              (item) =>
                  item.challenge.slot == slot &&
                  item.challenge.equipment == 'None',
            ),
          );
        }
      }
    },
  );
  test('explicit weeks preserve title words that also name a slot', () {
    for (final week in guide.weeks) {
      for (final entry in week.challenges) {
        for (final query in [
          'week ${week.number} ${entry.name}',
          '${entry.name} week ${week.number}',
        ]) {
          expect(
            index.search(query).map((hit) => hit.challenge),
            contains(same(entry)),
            reason: query,
          );
        }
      }
    }
    for (final query in [
      'week 34 Iron Sharpens Iron',
      'iron sharp week 34',
      'Iron Sharpens Iron 34',
      '34 Iron Sharpens Iron',
      'sharpens iron 34',
    ]) {
      expect(index.search(query).single.challenge.slot, 'family');
      expect(index.search(query, slot: 'iron'), isEmpty);
    }
    expect(index.search('week 35 Iron Sharpens Iron'), isEmpty);
    expect(index.search('week 34 iron').single.challenge.slot, 'iron');
    expect(index.search('iron 34').single.challenge.slot, 'iron');
  });

  test('numbered titles work with partial words and equipment', () {
    expect(index.search('found 50').single.week, 1);
    expect(index.search('Pull-Up 10 bar').single.week, 2);
    expect(index.search('iron 34').single.challenge.slot, 'iron');
    expect(index.search('week 50 found'), isEmpty);
    expect(index.search('week 1 foundation 50').single.week, 1);
  });
  test(
    'the exact title of every challenge, including Foundation 50, always works',
    () {
      for (final week in guide.weeks) {
        for (final entry in week.challenges) {
          expect(
            index.search(entry.name).map((r) => r.challenge),
            contains(same(entry)),
            reason: entry.name,
          );
        }
      }
      expect(
        index.search('Iron Sharpens Iron').single.challenge.slot,
        'family',
      );
      expect(index.search('iron 34').single.challenge.slot, 'iron');
    },
  );

  test(
    'numbers only select the exact week, without matching names, units or dates',
    () {
      for (final week in guide.weeks) {
        final hits = index.search('week ${week.number}');
        expect(hits.map((h) => h.week).toSet(), {week.number});
        expect(hits.map((h) => h.challenge.slot), ['family', 'iron', 'endure']);
        for (final entry in week.challenges) {
          expect(
            index
                .search('${entry.slot.toUpperCase()} ${week.number}')
                .single
                .challenge,
            same(entry),
          );
        }
      }
      for (final term in ['', '  ', '---', '0', '53', '1234']) {
        expect(index.search(term), isEmpty);
      }
    },
  );
  test(
    'the equipment, season and title are searchable together in any order',
    () {
      expect(
        index.search('pray watch fam').first.challenge.name,
        'Watch and Pray',
      );
      expect(
        index.search('bar pull up').first.challenge.equipment.toLowerCase(),
        contains('bar'),
      );
      expect(
        index.search('watchful 1 iron').single.challenge.name,
        'Foundation 50',
      );
      expect(
        index.search('watchful watchful 1 iron').single.challenge.name,
        'Foundation 50',
      );
    },
  );
}
