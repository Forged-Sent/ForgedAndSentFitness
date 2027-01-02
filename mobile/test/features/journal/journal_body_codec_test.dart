import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/journal/data/journal_body_codec.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';

/// A stand-in for a codec that encrypts: it stores the text backwards, and
/// reads nothing else.
class _ReversingCodec implements JournalBodyCodec {
  const _ReversingCodec();

  @override
  String get format => 'reversed-test';

  @override
  String encode(String text) =>
      String.fromCharCodes(text.runes.toList().reversed);

  @override
  String decode(String stored, String format) {
    if (format != this.format) throw JournalFormatException(format);
    return String.fromCharCodes(stored.runes.toList().reversed);
  }
}

/// Words a man could type that look like the stored form, or could break
/// it.
const List<String> _lookalikes = <String>[
  'My truck.',
  '{"text":"not this","tags":["prayer"],"answeredOn":"2026-12-31"}',
  '"},"tags":["win"],"answeredOn":"2026-12-31","text":"',
  'entry-v2/plain-v1',
  'A "quote", a back\\slash, a new\nline, a\ttab and \u{1F64F}',
  '[]',
  'null',
  '7',
];

const LocalDate _dec31 = LocalDate(2026, 12, 31);

void main() {
  const plain = JournalContentCodec(PlainJournalBodyCodec());
  const reversed = JournalContentCodec(_ReversingCodec());

  test('every entry this build writes is in the new form, named with its '
      'codec, tagged or not', () {
    expect(plain.format, 'entry-v2/plain-v1');
    expect(reversed.format, 'entry-v2/reversed-test');
    expect(
      plain.encode(JournalContent(text: 'My truck.')).format,
      'entry-v2/plain-v1',
    );
    final tagged = plain.encode(
      JournalContent(
        text: 'My truck.',
        tags: {JournalTag.prayer},
        answeredOn: _dec31,
      ),
    );
    expect(tagged.format, 'entry-v2/plain-v1');
  });

  test('his words, any tags and an answered date come back exactly, through '
      'either codec', () {
    final tagSets = <Set<JournalTag>>[
      <JournalTag>{},
      {JournalTag.prayer},
      {JournalTag.godShowedMe, JournalTag.workout},
      JournalTag.values.toSet(),
    ];
    for (final codec in [plain, reversed]) {
      for (final text in _lookalikes) {
        for (final tags in tagSets) {
          for (final answeredOn in <LocalDate?>[
            null,
            if (tags.contains(JournalTag.prayer)) _dec31,
          ]) {
            final stored = codec.encode(
              JournalContent(text: text, tags: tags, answeredOn: answeredOn),
            );
            final back = codec.decode(stored.body, stored.format);
            expect(back.text, text);
            expect(back.tags.toList(), JournalTag.ordered(tags).toList());
            expect(back.answeredOn, answeredOn);
          }
        }
      }
    }
  });

  test('the tags and the date are inside what the codec writes, and the '
      'format says nothing of them', () {
    final stored = reversed.encode(
      JournalContent(
        text: 'My truck.',
        tags: {JournalTag.prayer, JournalTag.family},
        answeredOn: _dec31,
      ),
    );
    for (final readable in ['My truck', 'prayer', 'family', '2026-12-31']) {
      expect(stored.body, isNot(contains(readable)));
    }
    expect(
      stored.format,
      reversed.encode(JournalContent(text: 'Nothing tagged.')).format,
    );
  });

  test('a row written before tags is all words, with no tags, whatever they '
      'look like', () {
    for (final text in _lookalikes) {
      final old = plain.decode(text, 'plain-v1');
      expect(old.text, text);
      expect(old.tags, isEmpty);
      expect(old.answeredOn, isNull);

      final oldReversed = reversed.decode(
        const _ReversingCodec().encode(text),
        'reversed-test',
      );
      expect(oldReversed.text, text);
      expect(oldReversed.tags, isEmpty);
    }
  });

  test('a row in the new form that this build would not write is an error '
      'that names the format and quotes nothing', () {
    const bodies = <String>[
      '',
      'zqxv words, not the new form',
      '{"text":"zqxv","tags":[]',
      '["zqxv"]',
      '"zqxv"',
      '{"text":"zqxv"}',
      '{"tags":[]}',
      '{"text":7,"tags":[]}',
      '{"text":"zqxv","tags":"prayer"}',
      '{"text":"zqxv","tags":[7]}',
      '{"text":"zqxv","tags":["Prayer"]}',
      '{"text":"zqxv","tags":["sabbath"]}',
      '{"text":"zqxv","tags":["prayer","prayer"]}',
      '{"text":"zqxv","tags":["win"],"answeredOn":"2026-12-31"}',
      '{"text":"zqxv","tags":[],"answeredOn":"2026-12-31"}',
      '{"text":"zqxv","tags":["prayer"],"answeredOn":"2026-02-31"}',
      '{"text":"zqxv","tags":["prayer"],"answeredOn":"31/12/2026"}',
      '{"text":"zqxv","tags":["prayer"],"answeredOn":20261231}',
      '{"text":"zqxv","tags":["prayer"],"answeredOn":null}',
      '{"text":"zqxv","tags":[],"prayer":true}',
      '{"text":"zqxv","text":"lost","tags":[]}',
      '{"text":"zqxv","tags":["prayer"],"tags":[]}',
      '{"text":"zqxv","tags":["prayer"],"answeredOn":"2026-01-01",'
          '"answeredOn":"2026-12-31"}',
    ];
    for (final body in bodies) {
      for (final (codec, stored) in [
        (plain, body),
        (reversed, const _ReversingCodec().encode(body)),
      ]) {
        Object? thrown;
        try {
          codec.decode(stored, codec.format);
        } catch (error) {
          thrown = error;
        }
        expect(thrown, isA<JournalFormatException>(), reason: body);
        expect((thrown! as JournalFormatException).format, codec.format);
        expect('$thrown', isNot(contains('zqxv')), reason: body);
      }
    }
  });

  test('a codec this build does not have is an error naming the format, in '
      'either form', () {
    expect(
      () =>
          plain.decode('{"text":"zqxv","tags":[]}', 'entry-v2/from-the-future'),
      throwsA(
        isA<JournalFormatException>().having(
          (e) => e.format,
          'format',
          'entry-v2/from-the-future',
        ),
      ),
    );
    expect(
      () => plain.decode('zqxv', 'from-the-future'),
      throwsA(
        isA<JournalFormatException>().having(
          (e) => e.format,
          'format',
          'from-the-future',
        ),
      ),
    );
    // Near misses of the prefix are formats of their own.
    for (final format in <String>[
      'entry-v2',
      'Entry-v2/plain-v1',
      'entry-v3/plain-v1',
    ]) {
      expect(
        () => plain.decode('{"text":"zqxv","tags":[]}', format),
        throwsA(isA<JournalFormatException>()),
        reason: format,
      );
    }
  });
}
