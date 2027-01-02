import 'dart:convert';

import '../../../core/local_date.dart';
import '../domain/journal_entry.dart';

/// Turns an entry's text into what is written to the database, and back.
///
/// Decision Q8: entries are device-only and not encrypted for the pilot,
/// and the design must not need a rework to encrypt them later. This is
/// the one place the stored form of the text is decided. Each row records
/// the [format] it was written in, so a later codec that encrypts can
/// still read rows written by this one, and re-write them.
abstract interface class JournalBodyCodec {
  /// The name written beside every row this codec stores.
  String get format;

  String encode(String text);

  /// Reads a row written in [format]. Throws a [JournalFormatException] if
  /// this codec cannot read that format.
  String decode(String stored, String format);
}

/// The text as typed. The pilot's codec.
class PlainJournalBodyCodec implements JournalBodyCodec {
  const PlainJournalBodyCodec();

  static const String plainFormat = 'plain-v1';

  @override
  String get format => plainFormat;

  @override
  String encode(String text) => text;

  @override
  String decode(String stored, String format) {
    if (format != plainFormat) throw JournalFormatException(format);
    return stored;
  }
}

/// A row is stored in a form this build cannot read. The message names the
/// format and never the contents.
class JournalFormatException implements Exception {
  const JournalFormatException(this.format);

  final String format;

  @override
  String toString() =>
      'JournalFormatException: cannot read a journal entry stored as '
      '"$format".';
}

/// An entry's content as it is written to its row.
typedef JournalStoredContent = ({String body, String format});

/// Writes an entry's whole content (his words, the tags he picked and the
/// date he marked a prayer answered) as one text, passes that text through
/// a [JournalBodyCodec], and reads it back.
///
/// Record `2026-12-06-journal-tags-and-prayers`, choice A: the tags and the
/// answered date are part of the entry's content. They go through the same
/// codec as the words, so a codec that encrypts covers them; they sit in
/// the same column, so the delete that empties the body clears them in the
/// same statement; and no other column, and no row of the change list,
/// holds them. No new column is needed: the row's format names the form.
///
/// The format says how to read a row, never its body:
///
/// * `entry-v2/` and then the codec's format, which this build writes for
///   every save, tagged or not, so the format says nothing of whether an
///   entry has tags. The codec's text is a JSON object with `text`, `tags`
///   (the [JournalTag.stored] word of each, in [JournalTag] order) and, for
///   an answered prayer only, `answeredOn` (`YYYY-MM-DD`).
/// * The codec's format alone, as on every row written before tags. The
///   codec's text is all his words, whatever they look like, and the entry
///   has no tags. A tag is never read out of his words.
///
/// A row this build would not have written (one it cannot parse, with a
/// missing or unknown field, an unknown or repeated tag, a date that is not
/// a real day, or a date on an entry not tagged Prayer) is a
/// [JournalFormatException] that names the format and quotes nothing. It is
/// never read half right, so no save can re-write it without the parts this
/// build could not read.
class JournalContentCodec {
  const JournalContentCodec(this.codec);

  /// What the content's text passes through on its way to the row.
  final JournalBodyCodec codec;

  /// Begins the format of every row this codec writes.
  static const String prefix = 'entry-v2/';

  static const String _text = 'text';
  static const String _tags = 'tags';
  static const String _answeredOn = 'answeredOn';

  /// The format written beside every row this codec stores.
  String get format => '$prefix${codec.format}';

  JournalStoredContent encode(JournalContent content) {
    final answeredOn = content.answeredOn;
    final text = jsonEncode(<String, Object>{
      _text: content.text,
      _tags: <String>[for (final tag in content.tags) tag.stored],
      if (answeredOn != null) _answeredOn: answeredOn.iso,
    });
    return (body: codec.encode(text), format: format);
  }

  /// Reads a row written in [format], by this codec or before tags.
  JournalContent decode(String body, String format) {
    if (!format.startsWith(prefix)) {
      // Written before tags: all of it is his words.
      return JournalContent(text: codec.decode(body, format));
    }
    final String text;
    try {
      text = codec.decode(body, format.substring(prefix.length));
    } on JournalFormatException {
      throw JournalFormatException(format);
    }
    final Object? content;
    try {
      // This version has just one object. Reject duplicate fields before
      // a later value can silently replace words or an answer date.
      final fields = <String>{};
      content = jsonDecode(
        text,
        reviver: (Object? key, Object? value) {
          if (key is String && !fields.add(key)) {
            throw JournalFormatException(format);
          }
          return value;
        },
      );
    } catch (_) {
      // The parser's message quotes what it could not read: his words.
      throw JournalFormatException(format);
    }
    if (content is! Map<String, Object?> ||
        content.keys.any(
          (key) => key != _text && key != _tags && key != _answeredOn,
        )) {
      throw JournalFormatException(format);
    }
    final words = content[_text];
    final storedTags = content[_tags];
    if (words is! String || storedTags is! List<Object?>) {
      throw JournalFormatException(format);
    }
    final tags = <JournalTag>{};
    for (final stored in storedTags) {
      final tag = stored is String ? JournalTag.tryParse(stored) : null;
      if (tag == null || !tags.add(tag)) throw JournalFormatException(format);
    }
    LocalDate? answeredOn;
    if (content.containsKey(_answeredOn)) {
      final stored = content[_answeredOn];
      if (stored is! String || !tags.contains(JournalTag.prayer)) {
        throw JournalFormatException(format);
      }
      try {
        answeredOn = LocalDate.parse(stored);
      } on FormatException {
        throw JournalFormatException(format);
      }
    }
    return JournalContent(text: words, tags: tags, answeredOn: answeredOn);
  }
}
