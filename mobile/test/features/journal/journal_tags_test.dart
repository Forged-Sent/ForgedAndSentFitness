import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';

const LocalDate _dec31 = LocalDate(2026, 12, 31);

JournalEntry _entry(
  String id, {
  Set<JournalTag> tags = const <JournalTag>{},
  LocalDate? answeredOn,
}) => JournalEntry(
  id: id,
  ownerId: 'local-test',
  day: const LocalDate(2026, 12, 1),
  createdAtUtc: DateTime.utc(2026, 12, 1, 12),
  utcOffset: Duration.zero,
  text: 'sentinel-words',
  source: JournalSource.pen,
  prompt: '',
  revision: 1,
  tags: tags,
  answeredOn: answeredOn,
);

JournalChange _save(String text, {Set<JournalTag>? tags}) => JournalChange.save(
  id: 'c1',
  ownerId: 'local-test',
  entryId: 'j1',
  text: text,
  source: JournalSource.pen,
  at: DateTime(2026, 12, 31, 8),
  tags: tags,
);

JournalChange _mark({LocalDate? answeredOn}) => JournalChange.markAnswered(
  id: 'c2',
  ownerId: 'local-test',
  entryId: 'j1',
  at: DateTime(2027, 1, 1, 9),
  answeredOn: answeredOn,
);

JournalChange _reopen() => JournalChange.reopen(
  id: 'c3',
  ownerId: 'local-test',
  entryId: 'j1',
  at: DateTime(2027, 1, 1, 9),
);

void main() {
  group('the eight tags (record 2026-12-06-journal-tags-and-prayers, '
      'choice A)', () {
    test('are exactly the eight of the prototype, in its order and with its '
        'keys', () {
      expect(
        <(String, String)>[
          for (final tag in JournalTag.values) (tag.stored, tag.label),
        ],
        <(String, String)>[
          ('workout', 'Workout'),
          ('win', 'Win'),
          ('struggle', 'Struggle'),
          ('family', 'Family'),
          ('work', 'Work'),
          ('grateful', 'Grateful'),
          ('prayer', 'Prayer'),
          ('god', 'God showed me'),
        ],
      );
    });

    test('are read back only from their exact key', () {
      for (final tag in JournalTag.values) {
        expect(JournalTag.tryParse(tag.stored), tag);
      }
      for (final word in <String>[
        'Prayer',
        'prayer ',
        'God showed me',
        'godShowedMe',
        '',
        'sabbath',
      ]) {
        expect(JournalTag.tryParse(word), isNull, reason: word);
      }
    });

    test('are kept in the order they are listed, whatever order he picks', () {
      expect(
        JournalTag.ordered(<JournalTag>[
          JournalTag.prayer,
          JournalTag.win,
          JournalTag.prayer,
        ]).toList(),
        <JournalTag>[JournalTag.win, JournalTag.prayer],
      );
      expect(
        () => JournalTag.ordered(<JournalTag>[
          JournalTag.win,
        ]).add(JournalTag.work),
        throwsUnsupportedError,
      );
    });
  });

  group('a change', () {
    test('a save names no tags unless it is given them, and never takes one '
        'from its words', () {
      final change = _save('Dear God, I pray for my family. Prayer.');
      expect(change.tags, isNull);
      expect(change.marksPrayer, isFalse);
      expect(change.answeredOn, isNull);
      expect(
        _save(
          'Words.',
          tags: {JournalTag.prayer, JournalTag.family},
        ).tags!.toList(),
        <JournalTag>[JournalTag.family, JournalTag.prayer],
      );
    });

    test('"Mark answered" carries the local date of the tap, no words and no '
        'tags', () {
      final change = JournalChange.markAnswered(
        id: 'c2',
        ownerId: 'local-test',
        entryId: 'j1',
        at: DateTime(2026, 12, 31, 23, 59),
      );
      expect(change.kind, JournalChangeKind.save);
      expect(change.marksPrayer, isTrue);
      expect(change.answeredOn, _dec31);
      expect(change.text, isEmpty);
      expect(change.tags, isNull);
      expect(change.guarded, isFalse);
      expect(change.toString(), isNot(contains('2026-12-31')));

      // "Undo" of a reopening puts back the date it had.
      expect(_mark(answeredOn: _dec31).answeredOn, _dec31);
      expect(_mark().answeredOn, const LocalDate(2027, 1, 1));
    });

    test('reopening carries no date, and says what its writer knew', () {
      final change = JournalChange.reopen(
        id: 'c3',
        ownerId: 'local-test',
        entryId: 'j1',
        at: DateTime(2027, 1, 1, 9),
        knownChanges: {'c2'},
        baseRevision: 2,
      );
      expect(change.kind, JournalChangeKind.save);
      expect(change.marksPrayer, isTrue);
      expect(change.answeredOn, isNull);
      expect(change.text, isEmpty);
      expect(change.knownChanges!.toList(), <String>['c2']);
      expect(change.baseRevision, 2);
      expect(change.guarded, isTrue);
    });
  });

  group('what an entry holds after a change', () {
    final answered = JournalContent(
      text: 'old words',
      tags: {JournalTag.prayer, JournalTag.family},
      answeredOn: _dec31,
    );

    test('a new entry gets the tags it is saved with, or none, and is not '
        'answered', () {
      final none = JournalContent.after(_save('new'), null)!;
      expect(none.text, 'new');
      expect(none.tags, isEmpty);
      expect(none.answeredOn, isNull);
      final tagged = JournalContent.after(
        _save('new', tags: {JournalTag.prayer}),
        null,
      )!;
      expect(tagged.tags.toList(), <JournalTag>[JournalTag.prayer]);
      expect(tagged.answeredOn, isNull);
    });

    test('a save that names no tags keeps the tags and the answered date', () {
      final after = JournalContent.after(_save('new words'), answered)!;
      expect(after.text, 'new words');
      expect(after.tags.toList(), <JournalTag>[
        JournalTag.family,
        JournalTag.prayer,
      ]);
      expect(after.answeredOn, _dec31);
    });

    test('a save that keeps Prayer keeps the date; one that drops it clears '
        'it', () {
      final kept = JournalContent.after(
        _save('w', tags: {JournalTag.prayer}),
        answered,
      )!;
      expect(kept.answeredOn, _dec31);
      final dropped = JournalContent.after(
        _save('w', tags: {JournalTag.family}),
        answered,
      )!;
      expect(dropped.tags.toList(), <JournalTag>[JournalTag.family]);
      expect(dropped.answeredOn, isNull);
      final emptied = JournalContent.after(
        _save('w', tags: const <JournalTag>{}),
        answered,
      )!;
      expect(emptied.tags, isEmpty);
      expect(emptied.answeredOn, isNull);
    });

    test('a mark sets only the date, and only on a prayer', () {
      final reopened = JournalContent.after(_reopen(), answered)!;
      expect(reopened.text, 'old words');
      expect(reopened.tags.toList(), <JournalTag>[
        JournalTag.family,
        JournalTag.prayer,
      ]);
      expect(reopened.answeredOn, isNull);
      expect(
        JournalContent.after(_mark(), reopened)!.answeredOn,
        const LocalDate(2027, 1, 1),
      );
      final family = JournalContent(text: 'w', tags: {JournalTag.family});
      expect(JournalContent.after(_mark(), family), isNull);
      expect(JournalContent.after(_reopen(), family), isNull);
      expect(JournalContent.after(_mark(), JournalContent(text: 'w')), isNull);
      expect(JournalContent.after(_mark(), null), isNull);
    });

    test('an answered date cannot be held without the Prayer tag', () {
      expect(
        () => JournalContent(
          text: 'w',
          tags: {JournalTag.win},
          answeredOn: _dec31,
        ),
        throwsArgumentError,
      );
    });
  });

  test('Praying for and Answered hold only prayers, each in its place', () {
    final list = <JournalEntry>[
      _entry(
        'j5',
        tags: {JournalTag.prayer},
        answeredOn: const LocalDate(2026, 12, 20),
      ),
      _entry('j4', tags: {JournalTag.prayer}),
      _entry('j3', tags: {JournalTag.family}),
      _entry(
        'j2',
        tags: {JournalTag.prayer, JournalTag.win},
        answeredOn: const LocalDate(2026, 12, 25),
      ),
      _entry(
        'j1',
        tags: {JournalTag.prayer},
        answeredOn: const LocalDate(2026, 12, 20),
      ),
      _entry('j0'),
    ];
    expect(JournalPrayers.prayingFor(list).map((e) => e.id), <String>['j4']);
    // The most recently answered first; on the same day, in the order given.
    expect(JournalPrayers.answered(list).map((e) => e.id), <String>[
      'j2',
      'j5',
      'j1',
    ]);
    expect(list[2].isPrayer, isFalse);
    expect(list[5].tags, isEmpty);
  });

  test('printing an entry shows none of its tags or its answered date', () {
    final printed = _entry(
      'j1',
      tags: {JournalTag.prayer, JournalTag.godShowedMe},
      answeredOn: _dec31,
    ).toString();
    expect(printed, isNot(contains('rayer')));
    expect(printed, isNot(contains('god')));
    expect(printed, isNot(contains('2026-12-31')));
    final content = JournalContent(
      text: 'sentinel-words',
      tags: {JournalTag.prayer},
    ).toString();
    expect(content, isNot(contains('sentinel')));
    expect(content, isNot(contains('rayer')));
  });
}
