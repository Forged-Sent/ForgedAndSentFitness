import 'challenge_guide.dart';

/// Only catalog fields can contribute hits. Week numbers are matched as
/// whole numbers. No member activity, challenge results or search history.
typedef ChallengeHit = ({int week, GuideChallenge challenge});

class ChallengeIndex {
  ChallengeIndex(ChallengeGuide guide)
    : _entries = [
        for (final week in guide.weeks)
          for (final challenge in week.challenges)
            (
              hit: (week: week.number, challenge: challenge),
              title: _terms(challenge.name).join(' '),
              terms: _terms(
                [
                  'week',
                  week.seasonName,
                  challenge.name,
                  challenge.slot,
                  challenge.equipment,
                ].join(' '),
              ).toSet(),
            ),
      ];

  final List<({ChallengeHit hit, String title, Set<String> terms})> _entries;
  static final _separator = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
  static final _digits = RegExp(r'^\d+$');
  static final _apostrophes = RegExp("['’‘ʼ]");

  static Iterable<String> _terms(String text) => text
      .toLowerCase()
      .replaceAll(_apostrophes, '')
      .split(_separator)
      .where((term) => term.isNotEmpty);

  List<ChallengeHit> search(String query) {
    final tokens = _terms(query).toList();
    if (tokens.isEmpty) return const [];
    final phrase = tokens.join(' ');
    final words = tokens.toSet();
    final numbered = words.any(_digits.hasMatch);
    // A complete title like Foundation 50 names a challenge. A bare 50
    // selects week 50. With a week number, a slot is unambiguous even
    // when a Family challenge has the word Iron in its title.
    const slots = {'family', 'iron', 'endure'};
    return [
      for (final entry in _entries)
        if (phrase == entry.title ||
            words.every((word) {
              if (_digits.hasMatch(word))
                return word == entry.hit.week.toString();
              if (numbered && slots.contains(word))
                return word == entry.hit.challenge.slot;
              return entry.terms.any((token) => token.startsWith(word));
            }))
          entry.hit,
    ];
  }
}
