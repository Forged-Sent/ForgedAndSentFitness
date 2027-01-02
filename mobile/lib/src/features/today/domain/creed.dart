/// The rules for his creed: the one sentence he writes on the My Mission
/// box (record `2026-12-06-today-my-creed`, choice A).
abstract final class Creed {
  /// The prototype's limit on the sentence (`maxlength="80"`), in UTF-16
  /// code units.
  static const int maxLength = 80;

  /// Whole strings that show nothing: blank space and format-only characters
  /// (zero-width space, joiners, direction marks, soft hyphen, fillers,
  /// variation selectors, byte order mark). A joiner next to a visible
  /// character is not matched, so emoji sequences and non-English writing
  /// are untouched.
  static final RegExp _blank = RegExp(
    r'^[\s\p{Cc}\p{Cf}\u034F\u115F\u1160\u17B4\u17B5\u180B-\u180F\u2065\u2800\u3164\uFE00-\uFE0F\uFFA0\u{E0100}-\u{E01EF}]*$',
    unicode: true,
  );

  static bool isBlank(String text) => _blank.hasMatch(text);

  /// The sentence as it is kept: on one line, without blank space around
  /// it. Null when nothing is written or it is too long.
  static String? clean(String typed) {
    final text = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.length > maxLength || isBlank(text)) {
      return null;
    }
    return text;
  }
}
