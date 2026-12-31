import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/challenges/data/challenge_guide_loader.dart';
import 'package:forged_and_sent/src/features/challenges/domain/challenge_index.dart';

void main() {
  final guide = const ChallengeGuideLoader().fromJson(
    File(ChallengeGuideLoader.asset).readAsStringSync(),
  );
  final index = ChallengeIndex(guide);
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
