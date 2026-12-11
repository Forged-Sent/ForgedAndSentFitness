import 'package:flutter/widgets.dart';

/// A short text, in a place of a known width, whose words are never broken
/// across lines.
///
/// Where every word fits in [width], this is a plain [Text]: it is laid out
/// and drawn exactly as one would be, and may still go onto a second line
/// between two words. Where the widest word is wider than [width], as "SET"
/// is in a set row's narrow column at the largest text sizes, the whole
/// text is drawn smaller, by just enough for that word to fit; a `Text`
/// would break the word in two.
///
/// Whatever holds it must not let it be wider than [width].
class FsWholeWords extends StatelessWidget {
  const FsWholeWords(
    this.text, {
    super.key,
    required this.style,
    required this.width,
    this.semanticsLabel,
  });

  final String text;
  final TextStyle style;

  /// The room the text has from side to side, in logical pixels.
  final double width;

  /// What a screen reader says in place of [text].
  final String? semanticsLabel;

  /// How wide the widest word of [text] is drawn in [style] at the text
  /// size of [context], as a [Text] there would draw it: with the same
  /// inherited style, bold text, letter spacing, text size and locale.
  /// Each word is measured on its own.
  static double widestWord(BuildContext context, String text, TextStyle style) {
    var effective = style.inherit
        ? DefaultTextStyle.of(context).style.merge(style)
        : style;
    if (MediaQuery.boldTextOf(context)) {
      effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    // The phone's own letter spacing, where it sets one, as `Text` takes it.
    final letterSpacing = MediaQuery.maybeLetterSpacingOverrideOf(context);
    if (letterSpacing != null) {
      effective = effective.copyWith(letterSpacing: letterSpacing);
    }
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    );
    var widest = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      painter
        ..text = TextSpan(text: word, style: effective)
        ..layout();
      if (painter.width > widest) widest = painter.width;
    }
    painter.dispose();
    return widest;
  }

  @override
  Widget build(BuildContext context) {
    final plain = Text(text, semanticsLabel: semanticsLabel, style: style);
    final widest = widestWord(context, text, style);
    if (widest <= width) return plain;
    // Laid out as wide as its widest word, so that word stays on one line
    // and the others break around it as they would, then drawn smaller to
    // fit the room.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.topStart,
      child: SizedBox(width: widest.ceilToDouble(), child: plain),
    );
  }
}
