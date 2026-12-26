import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart'
    show journalNotSavedNotice;
import 'package:forged_and_sent/src/features/journal/presentation/write_it_down.dart'
    show WriteItDownText;
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import '../../support/fs_test_support.dart';

final Finder _card = find.byKey(const ValueKey<String>('fs-entry-saved'));
final Finder _line = find.byKey(const ValueKey<String>('fs-entry-saved-line'));
final Finder _words = find.byKey(
  const ValueKey<String>('fs-entry-saved-words'),
);
final Finder _done = find.byKey(const ValueKey<String>('fs-entry-saved-done'));
final Finder _another = find.byKey(
  const ValueKey<String>('fs-entry-saved-another'),
);
final Finder _newEntry = find.byKey(const ValueKey<String>('fs-journal-new'));

/// Opens a new entry from Today's pen, writes [text] and saves.
Future<void> _saveFromPen(WidgetTester tester, String text) async {
  await tester.tap(heroButton(FsHeroActionKind.journal));
  await tester.pumpAndSettle();
  await typeInto(tester, entryBox, text);
  await tapVisible(tester, entrySave);
}

void main() {
  setUpAll(loadAppFonts);

  group('the saved card (built on choice A of the open record '
      '2026-12-06-journal-after-a-save)', () {
    testWidgets('after a save from the pen it says the entry is saved, shows '
        'its start, and that only he can read it', (tester) async {
      final app = await pumpApp(tester);
      final long = '${'Squatted 225 for five. ' * 12}The end.';
      await _saveFromPen(tester, long);

      expect(_card, findsOneWidget);
      expect(tester.widget<Text>(_line).data, JournalEntryText.saved);
      expect(tester.widget<Text>(_words).data, journalPreview(long));
      expect(find.textContaining('The end.'), findsNothing);
      expect(find.text(JournalEntryText.onlyYou), findsOneWidget);
      expect(entryBox, findsNothing);
      expect((await app.savedJournal(tester)).single.text, long);
    });

    testWidgets('"Done" goes back to Today from its pen, and to the Journal '
        'page from "New entry"', (tester) async {
      await pumpApp(tester);
      await _saveFromPen(tester, 'From the pen.');
      await tapVisible(tester, _done);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(find.byType(JournalEntryPage), findsNothing);

      for (final walk in <bool>[false, true]) {
        walk ? await openTab(tester, 'Walk') : await openJournal(tester);
        await tester.tap(_newEntry);
        await tester.pumpAndSettle();
        await typeInto(tester, entryBox, 'From the list.');
        await tapVisible(tester, entrySave);
        expect(_card, findsOneWidget);
        await tapVisible(tester, _done);
        expect(find.byType(JournalPage), findsOneWidget);
        expect(find.byType(JournalEntryPage), findsNothing);
        final shell = tester.widget<FsShell>(find.byType(FsShell));
        expect(
          shell.destinations[shell.currentIndex].label,
          walk ? 'Walk' : 'Today',
        );
      }
    });

    testWidgets('"My journal", "‹ Back" and Android back go to the Journal '
        'page, with the entry at its top', (tester) async {
      final app = await pumpApp(tester);
      for (final (i, leave) in <Future<void> Function()>[
        () => tapVisible(tester, savedOpenJournal),
        () => tapVisible(tester, find.text('‹ BACK')),
        () => systemBack(tester),
      ].indexed) {
        app.clock.time = referenceTime.add(Duration(minutes: i));
        await _saveFromPen(tester, 'Entry number $i.');
        await leave();
        expect(find.byType(JournalPage), findsOneWidget);
        final rows = find.byWidgetPredicate((Widget widget) {
          final key = widget.key;
          return key is ValueKey<String> &&
              key.value.startsWith('fs-journal-entry-');
        });
        expect(rows, findsNWidgets(i + 1));
        expect(
          find.descendant(
            of: rows.first,
            matching: find.text('Entry number $i.'),
          ),
          findsOneWidget,
        );
        await openTab(tester, 'Today');
        expect(find.byType(TodayPage), findsOneWidget);
      }
    });

    testWidgets('"Write another" gives an empty box, and what he writes there '
        'is an entry of its own', (tester) async {
      final app = await pumpApp(tester);
      await _saveFromPen(tester, 'The first.');
      app.clock.time = referenceTime.add(const Duration(minutes: 5));
      await tapVisible(tester, _another);
      expect(_card, findsNothing);
      expect(tester.widget<TextField>(entryBox).controller!.text, isEmpty);

      await typeInto(tester, entryBox, 'The second.');
      await tapVisible(tester, entrySave);
      expect(tester.widget<Text>(_words).data, 'The second.');
      final entries = await app.savedJournal(tester);
      expect(entries.map((e) => e.text), <String>['The second.', 'The first.']);
      expect(entries.map((e) => e.id).toSet(), hasLength(2));
      expect(entries.map((e) => e.createdAtUtc).toSet(), hasLength(2));
    });

    testWidgets('a save that fails shows no card: his words stay in the box', (
      tester,
    ) async {
      final journal = TestJournalRepository()..failWrites = true;
      await pumpApp(tester, store: testStore(journal: journal));
      await _saveFromPen(tester, 'Will not save.');
      expect(_card, findsNothing);
      expect(
        tester.widget<TextField>(entryBox).controller!.text,
        'Will not save.',
      );
    });

    testWidgets('an entry he changed goes back to the Journal page as before, '
        'with no card', (tester) async {
      await pumpApp(tester);
      await _saveFromPen(tester, 'The first words.');
      await tapVisible(tester, savedOpenJournal);
      await tester.tap(find.text('The first words.'));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Other words.');
      await tapVisible(tester, entrySave);
      expect(_card, findsNothing);
      expect(find.byType(JournalPage), findsOneWidget);
    });

    testWidgets('if he deletes the entry on the other tab, the card he comes '
        'back to shows none of its words', (tester) async {
      final app = await pumpApp(tester);
      await _saveFromPen(tester, 'Words he takes back.');
      final id = (await app.savedJournal(tester)).single.id;
      await openTab(tester, 'Walk');
      await tester.runAsync(
        () => app.store.journal.apply(
          JournalChange.delete(
            id: 'gone',
            ownerId: app.ownerId,
            entryId: id,
            at: referenceTime,
          ),
        ),
      );
      await openTab(tester, 'Today');
      expect(_card, findsOneWidget);
      expect(find.textContaining('takes back'), findsNothing);
      expect(tester.widget<Text>(_line).data, JournalEntryText.gone);
    });

    testWidgets('deleted on the other tab before this one has heard that it '
        'was saved: the card says it is gone, and never shows the words', (
      tester,
    ) async {
      final journal = _SlowAnswer();
      final app = await pumpApp(tester, store: testStore(journal: journal));
      await tester.tap(heroButton(FsHeroActionKind.journal));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Words he takes back.');
      await tester.ensureVisible(entrySave);
      await tester.pumpAndSettle();
      final answer = journal.answer = Completer<void>();
      await tester.tap(entrySave);
      await tester.pump();
      // Stored, and the page has not been told.
      final id = (await app.savedJournal(tester)).single.id;
      expect(_card, findsNothing);
      await tester.tap(tab('Walk'));
      await tester.pumpAndSettle();
      journal.answer = null;
      await tester.runAsync(
        () => journal.apply(
          JournalChange.delete(
            id: 'gone',
            ownerId: app.ownerId,
            entryId: id,
            at: referenceTime,
          ),
        ),
      );
      answer.complete();
      await tester.pumpAndSettle();
      await openTab(tester, 'Today');
      expect(_card, findsOneWidget);
      expect(find.textContaining('takes back'), findsNothing);
      expect(tester.widget<Text>(_line).data, JournalEntryText.gone);
      expect(find.text(JournalEntryText.saved), findsNothing);
    });

    testWidgets('until the journal has answered, the card says nothing of the '
        'entry, neither saved nor gone', (tester) async {
      final journal = TestJournalRepository();
      await pumpApp(tester, store: testStore(journal: journal));
      await tester.tap(heroButton(FsHeroActionKind.journal));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'On its way.');
      final gate = journal.readGate = Completer<void>();
      await tapVisible(tester, entrySave);
      expect(_card, findsOneWidget);
      expect(tester.widget<Text>(_line).data, isEmpty);
      expect(_words, findsNothing);

      journal.readGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_line).data, JournalEntryText.saved);
      expect(tester.widget<Text>(_words).data, 'On its way.');
    });

    testWidgets('changed on the other tab, the card shows it as it is now', (
      tester,
    ) async {
      final app = await pumpApp(tester);
      await _saveFromPen(tester, 'As first saved.');
      final id = (await app.savedJournal(tester)).single.id;
      await openTab(tester, 'Walk');
      await tapVisible(
        tester,
        find.byKey(ValueKey<String>('fs-journal-entry-$id')),
      );
      await typeInto(tester, entryBox, 'As changed since.');
      await tapVisible(tester, entrySave);
      await openTab(tester, 'Today');
      expect(tester.widget<Text>(_words).data, 'As changed since.');
    });

    testWidgets('where nothing is kept after the app closes it does not say '
        '"Saved"', (tester) async {
      await pumpApp(tester, store: testStore(journal: _NotKept()));
      await _saveFromPen(tester, 'In a browser.');
      expect(tester.widget<Text>(_line).data, WriteItDownText.savedNotKept);
      expect(find.text(JournalEntryText.saved), findsNothing);
      expect(find.text(journalNotSavedNotice), findsOneWidget);
    });

    testWidgets('a screen reader is told it is saved, and is not read his '
        'words by that', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester);
      await _saveFromPen(tester, 'Ashamed of it.');
      final SemanticsNode node = tester.getSemantics(_line);
      expect(
        node,
        isSemantics(label: JournalEntryText.saved, isLiveRegion: true),
      );
      for (final (finder, label) in <(Finder, String)>[
        (_done, 'Done'),
        (_another, 'Write another'),
        (savedOpenJournal, 'My journal'),
      ]) {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(finder),
          isSemantics(label: label, isButton: true, hasTapAction: true),
        );
      }
      semantics.dispose();
    });

    testWidgets('it fits the smallest iPhone at its largest text', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(375, 667), textScale: 3.12);
      await openTab(tester, 'Walk');
      await tapVisible(tester, _newEntry);
      await typeInto(tester, entryBox, 'Forgiveness is harder than deadlifts.');
      await tapVisible(tester, entrySave);
      expect(_card, findsOneWidget);
      await tapVisible(tester, savedOpenJournal);
      expect(find.byType(JournalPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

/// A journal that stores a change at once and answers only when [answer]
/// completes.
class _SlowAnswer extends TestJournalRepository {
  Completer<void>? answer;

  @override
  Future<JournalOutcome> apply(JournalChange change) async {
    final outcome = await super.apply(change);
    await answer?.future;
    return outcome;
  }
}

/// A journal that keeps nothing once the app closes, as in the web preview.
class _NotKept extends TestJournalRepository {
  @override
  bool get durable => false;
}
