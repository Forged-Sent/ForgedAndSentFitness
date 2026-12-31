/// A conservative single-edit fallback over public Help keywords.
class SpellingFallback {
  /// Shortest accepted word, for both keywords and queries.
  static const int minLength = 5;

  /// Longest accepted word, for both keywords and queries.
  static const int maxLength = 64;

  final List<String> _keywords;

  SpellingFallback._(this._keywords);

  /// Builds a fallback from [keywords]. Malformed keywords are ignored and
  /// duplicates are collapsed. The input iterable is read once and never
  /// modified or retained.
  factory SpellingFallback(Iterable<String> keywords) {
    final seen = <String>{};
    final kept = <String>[];
    for (final keyword in keywords) {
      if (isValidWord(keyword) && seen.add(keyword)) {
        kept.add(keyword);
      }
    }
    return SpellingFallback._(List<String>.unmodifiable(kept));
  }

  /// True when [word] is 5..64 characters, all in a-z.
  static bool isValidWord(String word) {
    final n = word.length;
    if (n < minLength || n > maxLength) return false;
    for (var i = 0; i < n; i++) {
      final c = word.codeUnitAt(i);
      if (c < 0x61 || c > 0x7a) return false;
    }
    return true;
  }

  /// Returns the unique keyword exactly one typo away from [query], or null if
  /// the query is malformed, is an exact match or a prefix of a keyword, has no
  /// near keyword, or has more than one.
  String? correct(String query) {
    if (!isValidWord(query)) return null;

    String? found;
    for (final keyword in _keywords) {
      if (keyword.startsWith(query)) return null;
      if ((keyword.length - query.length).abs() > 1) continue;
      if (_oneEdit(query, keyword)) {
        // A second distinct candidate is enough to rule out a suggestion.
        if (found != null) return null;
        found = keyword;
      }
    }
    return found;
  }

  /// True when [q] and [c] differ by exactly one edit. Identical strings
  /// return false. Lengths must already be within 1 of each other.
  static bool _oneEdit(String q, String c) {
    final qn = q.length;
    final cn = c.length;
    final shorter = qn < cn ? qn : cn;
    var i = 0;
    while (i < shorter && q.codeUnitAt(i) == c.codeUnitAt(i)) {
      i++;
    }

    if (qn == cn) {
      if (i == qn) return false; // identical
      if (_tailEquals(q, i + 1, c, i + 1)) return true; // substitution
      return i + 1 < qn &&
          q.codeUnitAt(i) == c.codeUnitAt(i + 1) &&
          q.codeUnitAt(i + 1) == c.codeUnitAt(i) &&
          _tailEquals(q, i + 2, c, i + 2); // adjacent transposition
    }
    if (qn == cn + 1) return _tailEquals(q, i + 1, c, i); // extra letter
    if (cn == qn + 1) return _tailEquals(q, i, c, i + 1); // missing letter
    return false;
  }

  static bool _tailEquals(String a, int ai, String b, int bi) {
    if (a.length - ai != b.length - bi) return false;
    while (ai < a.length) {
      if (a.codeUnitAt(ai++) != b.codeUnitAt(bi++)) return false;
    }
    return true;
  }
}
