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
              title: _terms(challenge.name).toList(),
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

  final List<({ChallengeHit hit, List<String> title, Set<String> terms})>
  _entries;
  static final _separator = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
  static final _digits = RegExp(r'^\d+$');
  static final _apostrophes = RegExp("['’‘ʼ]");

  static Iterable<String> _terms(String text) => text
      .toLowerCase()
      .replaceAll(_apostrophes, '')
      .split(_separator)
      .where((term) => term.isNotEmpty);

  /// Keep each listed alternative intact. "None" and "Dumbbells or none"
  /// describe different equipment in the guide.
  late final List<String> equipment = List.unmodifiable(
    _entries.map((entry) => entry.hit.challenge.equipment).toSet().toList()
      ..sort(),
  );

  List<ChallengeHit> search(String query, {String? slot, String? equipment}) {
    final tokens = _terms(query).toList();
    final browsing =
        query.trim().isEmpty && (slot != null || equipment != null);
    if (tokens.isEmpty && !browsing) return const [];
    final phrase = tokens.join(' ');
    final words = tokens.toSet();
    const slots = {'family', 'iron', 'endure'};
    final numbered = words.any(_digits.hasMatch);
    // Bind an explicit “week 1” independently of numbers in a title,
    // as in “week 1 Foundation 50”. A bare 50 always means week 50.
    final at = tokens.indexOf('week');
    final week =
        at >= 0 && at + 1 < tokens.length && _digits.hasMatch(tokens[at + 1])
        ? tokens[at + 1]
        : null;
    // A title word can distinguish a slot name from part of the title,
    // or a number in the title from the week number.
    bool hasTitleWord(List<String> title) => words.any(
      (term) =>
          !_digits.hasMatch(term) &&
          !slots.contains(term) &&
          term != 'week' &&
          title.any((token) => token.startsWith(term)),
    );

    return [
      for (final entry in _entries)
        if ((slot == null || entry.hit.challenge.slot == slot) &&
            (equipment == null || entry.hit.challenge.equipment == equipment) &&
            (week == null || week == entry.hit.week.toString()) &&
            (phrase == entry.title.join(' ') ||
                words.every((word) {
                  if (_digits.hasMatch(word)) {
                    if (word == entry.hit.week.toString()) return true;
                    // A prefix like “found” can qualify a number from the name,
                    // even if equipment or season words are also supplied.
                    return entry.title.contains(word) &&
                        hasTitleWord(entry.title);
                  }
                  // “iron 34” means the Iron slot. In “week 34 Iron
                  // Sharpens Iron”, “Sharpens” identifies the Family title.
                  if (numbered && slots.contains(word)) {
                    return word == entry.hit.challenge.slot ||
                        (week != null &&
                            entry.title.contains(word) &&
                            hasTitleWord(entry.title));
                  }
                  return entry.terms.any((token) => token.startsWith(word));
                })))
          entry.hit,
    ];
  }
}
