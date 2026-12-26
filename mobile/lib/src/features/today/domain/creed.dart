/// The rules for his creed: the one sentence he writes on the My Mission
/// box (record `2026-12-06-today-my-creed`, choice A).
abstract final class Creed {
  /// The prototype's limit on the sentence (`maxlength="80"`), in UTF-16
  /// code units.
  static const int maxLength = 80;

  /// The sentence as it is kept: on one line, without blank space around
  /// it. Null when nothing is written or it is too long.
  static String? clean(String typed) {
    final text = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty || text.length > maxLength) return null;
    return text;
  }
}
