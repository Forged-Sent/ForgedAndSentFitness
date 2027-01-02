import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/clock.dart' show clockCheckInterval;
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/domain/on_this_day.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';

import '../../support/fs_test_support.dart';

final Finder _card = find.byKey(
  const ValueKey<String>('fs-journal-on-this-day'),
  skipOffstage: false,
);
final Finder _read = find.byKey(
  const ValueKey<String>('fs-journal-on-this-day-read'),
);

JournalEntry _entry(String id, LocalDate day, {int hour = 9}) => JournalEntry(
  id: id,
  ownerId: 'local-a',
  day: day,
  createdAtUtc: DateTime.utc(day.year, day.month, day.day, hour),
  utcOffset: Duration.zero,
  text: 'Words of $id.',
  source: JournalSource.pen,
  prompt: '',
  revision: 1,
);

void main() {
  setUpAll(loadAppFonts);

  group('which entry comes back', () {
    (String, String)? back(LocalDate today, List<JournalEntry> entries) {
      final found = onThisDay(entries, today);
      return found == null ? null : (found.entry.id, found.ago);
    }

    const today = LocalDate(2026, 11, 10);

    test('one of a year ago today, before one of a month ago', () {
      final entries = <JournalEntry>[
        _entry('month', const LocalDate(2026, 10, 10)),
        _entry('year', const LocalDate(2025, 11, 10)),
      ];
      expect(back(today, entries), ('year', 'one year ago'));
      expect(back(today, entries.take(1).toList()), ('month', 'one month ago'));
    });

    test('never one of another day, of today, or of two years ago', () {
      expect(
        back(today, <JournalEntry>[
          _entry('today', today),
          _entry('a', const LocalDate(2026, 10, 9)),
          _entry('b', const LocalDate(2026, 10, 11)),
          _entry('c', const LocalDate(2025, 11, 9)),
          _entry('d', const LocalDate(2024, 11, 10)),
        ]),
        isNull,
      );
    });

    test('of several that day, the one with the latest time', () {
      expect(
        back(today, <JournalEntry>[
          _entry('morning', const LocalDate(2025, 11, 10), hour: 7),
          _entry('evening', const LocalDate(2025, 11, 10), hour: 21),
          _entry('noon', const LocalDate(2025, 11, 10), hour: 12),
        ]),
        ('evening', 'one year ago'),
      );
    });

    test('in January a month ago is December of the year before', () {
      expect(
        back(const LocalDate(2027, 1, 5), <JournalEntry>[
          _entry('december', const LocalDate(2026, 12, 5)),
        ]),
        ('december', 'one month ago'),
      );
    });

    test('a day the month before did not have brings nothing back', () {
      final around = <JournalEntry>[
        _entry('feb 28', const LocalDate(2026, 2, 28)),
        _entry('mar 1', const LocalDate(2026, 3, 1)),
        _entry('mar 3', const LocalDate(2026, 3, 3)),
        _entry('apr 30', const LocalDate(2026, 4, 30)),
        _entry('may 1', const LocalDate(2026, 5, 1)),
      ];
      expect(back(const LocalDate(2026, 3, 31), around), isNull);
      expect(back(const LocalDate(2026, 5, 31), around), isNull);
    });

    test('February 29 brings back January 29, and nothing of a year ago; an '
        'entry of February 29 comes back on March 29', () {
      final entries = <JournalEntry>[
        _entry('feb 28', const LocalDate(2027, 2, 28)),
        _entry('mar 1', const LocalDate(2027, 3, 1)),
        _entry('jan 29', const LocalDate(2028, 1, 29)),
        _entry('leap', const LocalDate(2028, 2, 29)),
      ];
      expect(back(const LocalDate(2028, 2, 29), entries), (
        'jan 29',
        'one month ago',
      ));
      expect(back(const LocalDate(2028, 3, 29), entries), (
        'leap',
        'one month ago',
      ));
      expect(back(const LocalDate(2029, 2, 28), entries), isNull);
      expect(back(const LocalDate(2029, 3, 1), entries), isNull);
    });
  });

  group('on the Journal page (built on choice A of the record '
      '2026-12-06-journal-on-this-day)', () {
    const words = 'I was angry with my son and I am ashamed of it.';

    /// The app on November 10, 2026, with one entry written on [at].
    Future<(AppHarness, LocalStore)> withEntry(
      WidgetTester tester,
      DateTime at, {
      Size size = phone,
      double textScale = 1,
    }) async {
      final store = testStore();
      await tester.runAsync(
        () => store.journal.apply(
          JournalChange.save(
            id: 'seed',
            ownerId: store.ownerId,
            entryId: 'old',
            text: words,
            source: JournalSource.pen,
            at: at,
            prompt: '',
          ),
        ),
      );
      final app = await pumpApp(
        tester,
        store: store,
        size: size,
        textScale: textScale,
      );
      return (app, store);
    }

    testWidgets('the date and "Read it" stand above the list with none of his '
        'words, drawn or spoken; a tap opens the entry', (tester) async {
      final semantics = tester.ensureSemantics();
      await withEntry(tester, DateTime(2025, 11, 10, 21));
      await openJournal(tester);

      expect(_card, findsOneWidget);
      expect(
        find.text('On this day, one year ago, Nov 10, 2025'),
        findsOneWidget,
      );
      // The entry's own row in the list shows its start, as it always has.
      final row = find.byKey(const ValueKey<String>('fs-journal-entry-old'));
      expect(
        tester.getBottomLeft(_card).dy,
        lessThanOrEqualTo(tester.getTopLeft(row).dy),
      );
      expect(
        find.descendant(of: _card, matching: find.textContaining('angry')),
        findsNothing,
      );
      expect(
        tester.getSemantics(_read),
        isSemantics(
          label: 'Read what you wrote on Nov 10, 2025',
          isButton: true,
          hasTapAction: true,
        ),
      );

      // Of everything a screen reader finds on the page, only the entry's
      // own row in the list holds his words.
      final holding = <String>[];
      void collect(SemanticsNode node) {
        final spoken = '${node.label} ${node.value} ${node.hint}';
        if (spoken.contains('angry')) holding.add(node.label);
        node.visitChildren((SemanticsNode child) {
          collect(child);
          return true;
        });
      }

      collect(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      expect(holding, hasLength(1));
      expect(holding.single, startsWith('Open entry from '));

      await tapVisible(tester, _read);
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(tester.widget<TextField>(entryBox).controller!.text, words);
      semantics.dispose();
    });

    testWidgets(
      'Walk recalls a real SQLite entry after reopening a month and year later',
      (tester) async {
        final folder = Directory.systemTemp.createTempSync(
          'fs-journal-return-',
        );
        addTearDown(() => folder.deleteSync(recursive: true));
        LocalStore? store;
        addTearDown(() async => store?.close());
        Future<LocalStore> reopen() async {
          final opened = (await tester.runAsync(
            () => openLocalStoreIn(folder, background: false),
          ))!;
          store = opened;
          return opened;
        }

        final first = await reopen();
        const text = 'A private anniversary from the SQLite file.';
        await tester.runAsync(
          () => first.journal.apply(
            JournalChange.save(
              id: 'anniversary-save',
              ownerId: first.ownerId,
              entryId: 'anniversary',
              text: text,
              source: JournalSource.pen,
              at: DateTime(2025, 11, 10, 6),
            ),
          ),
        );
        await tester.runAsync(first.close);
        store = null;

        for (final (now, ago) in [
          (DateTime(2025, 12, 10, 8), 'one month ago'),
          (DateTime(2026, 11, 10, 8), 'one year ago'),
        ]) {
          final reopened = await reopen();
          await pumpApp(tester, store: reopened, clock: TestClock(now));
          await openTab(tester, 'Walk');
          expect(find.text('On this day, $ago, Nov 10, 2025'), findsOneWidget);
          expect(
            find.descendant(of: _card, matching: find.text(text)),
            findsNothing,
          );
          await tapVisible(tester, _read);
          expect(tester.widget<TextField>(entryBox).controller!.text, text);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          await tester.runAsync(reopened.close);
          store = null;
        }
      },
    );

    testWidgets('never on Today', (tester) async {
      await withEntry(tester, DateTime(2025, 11, 10, 21));
      expect(find.textContaining('On this day'), findsNothing);
      expect(find.textContaining('angry'), findsNothing);
    });

    testWidgets('a tag filter hides the anniversary and retires Read it', (
      tester,
    ) async {
      final (_, store) = await withEntry(tester, DateTime(2025, 11, 10, 9));
      await tester.runAsync(
        () => store.journal.apply(
          JournalChange.save(
            id: 'family-save',
            ownerId: store.ownerId,
            entryId: 'family',
            text: 'Synthetic family entry.',
            source: JournalSource.pen,
            at: DateTime(2026, 2, 3, 9),
            prompt: '',
            tags: {JournalTag.family},
          ),
        ),
      );
      await openTab(tester, 'Walk');
      final oldRead = tester.widget<FsButton>(_read).onPressed!;
      final family = find.widgetWithText(ChoiceChip, 'Family');
      await tapVisible(tester, family);
      expect(_card, findsNothing);
      oldRead();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
      expect(find.text(words), findsNothing);
      await tapVisible(tester, family);
      expect(_card, findsOneWidget);
      await tapVisible(tester, _read);
      expect(tester.widget<TextField>(entryBox).controller!.text, words);
    });

    testWidgets('Read it refuses a previous day before the clock tick', (
      tester,
    ) async {
      final (app, _) = await withEntry(tester, DateTime(2025, 11, 10, 9));
      await openJournal(tester);
      final read = tester.widget<FsButton>(_read).onPressed!;
      app.clock.time = DateTime(2026, 11, 11, 0, 0, 1);
      read();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
      expect(find.byType(JournalPage), findsOneWidget);
    });

    testWidgets('a deleted entry never comes back, and it goes as soon as he '
        'deletes it', (tester) async {
      final (_, store) = await withEntry(tester, DateTime(2026, 10, 10, 9));
      await openJournal(tester);
      expect(
        find.text('On this day, one month ago, Oct 10, 2026'),
        findsOneWidget,
      );
      await tester.runAsync(
        () => store.journal.apply(
          JournalChange.delete(
            id: 'gone',
            ownerId: store.ownerId,
            entryId: 'old',
            at: referenceTime,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
    });

    testWidgets('it goes at midnight with the page open', (tester) async {
      final (app, _) = await withEntry(tester, DateTime(2025, 11, 10, 21));
      await openJournal(tester);
      expect(_card, findsOneWidget);
      app.clock.time = DateTime(2026, 11, 11, 0, 0, 5);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();
      expect(find.byType(JournalPage), findsOneWidget);
      expect(_card, findsNothing);
    });

    testWidgets('with no anniversary, the list follows the view controls', (
      tester,
    ) async {
      await withEntry(tester, DateTime(2026, 11, 3, 9));
      await openJournal(tester);
      expect(_card, findsNothing);
      final row = find.byKey(const ValueKey<String>('fs-journal-entry-old'));
      final views = find.widgetWithText(ChoiceChip, 'Answered');
      expect(
        tester.getTopLeft(row).dy,
        greaterThan(tester.getBottomLeft(views).dy),
      );
    });

    testWidgets('it fits the smallest iPhone at its largest text', (
      tester,
    ) async {
      await withEntry(
        tester,
        DateTime(2025, 11, 10, 21),
        size: const Size(375, 667),
        textScale: 3.12,
      );
      await openTab(tester, 'Walk');
      await tester.scrollUntilVisible(
        _read,
        150,
        scrollable: find
            .descendant(
              of: find.byType(JournalPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
      // No line of the card is cut short.
      for (final element
          in find
              .descendant(of: _card, matching: find.byType(RichText))
              .evaluate()) {
        final paragraph = element.renderObject! as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(
          paragraph.size.height,
          greaterThanOrEqualTo(
            paragraph.getMaxIntrinsicHeight(paragraph.size.width) - 0.5,
          ),
        );
      }
      await tapVisible(tester, _read);
      expect(find.byType(JournalEntryPage), findsOneWidget);
    });
  });
}
