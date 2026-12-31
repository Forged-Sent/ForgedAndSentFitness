import 'help_catalog.dart';
import 'help_topic.dart';
import 'spelling_fallback.dart';

/// The help search: matches what he types against the bundled help. It runs
/// on the phone, keeps nothing and sends nothing.
abstract final class HelpSearch {
  /// The most answers one search shows.
  static const int maxResults = 6;

  static final _spelling = SpellingFallback(
    helpTopics.expand((topic) => topic.keywords.expand(_words)),
  );

  /// A suggestion to offer only when the regular search returned no answers.
  static String? suggestSpelling(String query) =>
      _spelling.correct(query.trim().toLowerCase());

  /// Words typed after this many characters are not read.
  static const int maxQueryLength = 80;

  /// Offered before he types.
  static const List<String> suggestions = <String>[
    'rest timer',
    'devotional',
    'journal',
    'Settings',
  ];

  /// Words that say nothing about which page he means.
  static const Set<String> _ignored = <String>{
    'the',
    'and',
    'how',
    'do',
    'does',
    'what',
    'where',
    'can',
    'my',
    'to',
    'an',
    'of',
    'in',
    'is',
    'for',
    'it',
    'on',
    'me',
    'app',
    'work',
    'works',
    'use',
    'find',
    'get',
    'make',
  };

  /// Up to [maxResults] answers for [query], best first. Every meaningful
  /// word he typed must start a word of the answer, its title or its search
  /// words. An empty or meaningless query finds nothing.
  static List<HelpTopic> search(
    String query, {
    List<HelpTopic> topics = helpTopics,
  }) {
    final limited = query.length > maxQueryLength
        ? query.substring(0, maxQueryLength)
        : query;
    final tokens = _words(
      limited,
    ).where((String w) => w.length >= 2 && !_ignored.contains(w)).toList();
    if (tokens.isEmpty) return const <HelpTopic>[];

    final scored = <({int score, int order, HelpTopic topic})>[];
    for (var i = 0; i < topics.length; i++) {
      final score = _score(tokens, topics[i]);
      if (score > 0) scored.add((score: score, order: i, topic: topics[i]));
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.order.compareTo(b.order);
    });
    return <HelpTopic>[for (final hit in scored.take(maxResults)) hit.topic];
  }

  static List<String> _words(String text) => text
      .toLowerCase()
      .replaceAll('’', '')
      .replaceAll('\u0027', '')
      .split(RegExp(r'[^a-z0-9]+'))
      .where((String w) => w.isNotEmpty)
      .toList();

  /// Zero unless every token matches something. A search word counts most,
  /// then the title, then the answer.
  static int _score(List<String> tokens, HelpTopic topic) {
    final keywords = <String>[for (final k in topic.keywords) ..._words(k)];
    final title = _words(topic.title);
    final answer = _words(topic.answer);
    var total = 0;
    for (final token in tokens) {
      final int best;
      if (keywords.contains(token)) {
        best = 5;
      } else if (keywords.any((String w) => _matches(w, token))) {
        best = 4;
      } else if (title.any((String w) => _matches(w, token))) {
        best = 3;
      } else if (answer.any((String w) => _matches(w, token))) {
        best = 1;
      } else {
        return 0;
      }
      total += best;
    }
    return total;
  }

  /// The typed [token] starts [word], or is its plain plural.
  static bool _matches(String word, String token) =>
      word.startsWith(token) ||
      (token.length > 3 &&
          token.endsWith('s') &&
          word.startsWith(token.substring(0, token.length - 1)));
}
