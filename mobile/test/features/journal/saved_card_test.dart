import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart'
    show journalNotSavedNotice, savedEntryProvider;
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

class _StaleWatchJournal extends TestJournalRepository {
  bool emptyFirst = false;
  Completer<void>? watchGate;
  @override
  Stream<List<JournalEntry>> watchEntries(String ownerId) {
    final live = super.watchEntries(ownerId).asyncMap((entries) async {
      await watchGate?.future;
      return entries;
    });
    if (!emptyFirst) return live;
    emptyFirst = false;
    return _prependEmpty(live);
  }

  Stream<List<JournalEntry>> _prependEmpty(
    Stream<List<JournalEntry>> live,
  ) async* {
    yield const [];
    yield* live;
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('the saved card (built on choice A of the record '
      '2026-12-06-journal-after-a-save)', () {
    testWidgets('stale empty first watch cannot call a successful save gone', (
      tester,
    ) async {
      final journal = _StaleWatchJournal();
      await pumpApp(tester, store: testStore(journal: journal));
      await tester.tap(heroButton(FsHeroActionKind.journal));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Private new words.');
      final gate = journal.watchGate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      journal.emptyFirst = true;
      await tapVisible(tester, entrySave);
      expect(find.text(JournalEntryText.gone), findsNothing);
      journal.watchGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_words).data, 'Private new words.');
    });

    testWidgets(
      'returning to saved card cannot expose a deleted entry while watch lags',
      (tester) async {
        final journal = _StaleWatchJournal();
        final app = await pumpApp(tester, store: testStore(journal: journal));
        await _saveFromPen(tester, 'Private words before deletion.');
        final id = (await app.savedJournal(tester)).single.id;
        await openTab(tester, 'Walk');
        final gate = journal.watchGate = Completer<void>();
        addTearDown(() {
          if (!gate.isCompleted) gate.complete();
        });
        await journal.apply(
          JournalChange.delete(
            id: 'deleted-on-walk',
            ownerId: app.ownerId,
            entryId: id,
            at: referenceTime,
          ),
        );
        await tester.pump();
        await openTab(tester, 'Today');
        expect(find.text('Private words before deletion.'), findsNothing);
        expect(_words, findsNothing);
        journal.watchGate = null;
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text(JournalEntryText.gone), findsOneWidget);
      },
    );

    testWidgets('saved card callbacks cannot act from another tab', (
      tester,
    ) async {
      await pumpApp(tester);
      await _saveFromPen(tester, 'Private saved.');
      final oldDone = tester.widget<FsButton>(_done).onPressed!;
      final oldAnother = tester.widget<FsButton>(_another).onPressed!;
      await openTab(tester, 'Walk');
      oldDone();
      oldAnother();
      await tester.pumpAndSettle();
      expect(find.byType(JournalPage), findsOneWidget);
      await openTab(tester, 'Today');
      expect(_card, findsOneWidget);
      expect(find.text('Private saved.'), findsOneWidget);
    });

    testWidgets('old saved-card retry cannot restart a recovered read', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final app = await pumpApp(tester, store: testStore(journal: journal));
      await _saveFromPen(tester, 'Kept words.');
      final entry = (await app.savedJournal(tester)).single;
      final provider = savedEntryProvider(entry.id);
      final container = ProviderScope.containerOf(tester.element(_card));
      journal.failReads = true;
      container.invalidate(provider);
      await tester.pumpAndSettle();
      final retry = tester
          .widget<FsButton>(find.widgetWithText(FsButton, 'TRY AGAIN'))
          .onPressed!;
      journal.failReads = false;
      await tapVisible(tester, find.text('TRY AGAIN'));
      expect(find.text('Kept words.'), findsOneWidget);
      journal.failReads = true;
      retry();
      await tester.pumpAndSettle();
      expect(find.text('Kept words.'), findsOneWidget);
      expect(find.text('TRY AGAIN'), findsNothing);
    });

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

    testWidgets('the saved card follows a prayer move and Undo on Walk', (
      tester,
    ) async {
      final app = await pumpApp(tester);
      await tester.tap(heroButton(FsHeroActionKind.journal));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'For my family.');
      await tapVisible(tester, find.widgetWithText(FilterChip, 'Family'));
      await tapVisible(tester, find.widgetWithText(FilterChip, 'Prayer'));
      await tapVisible(tester, entrySave);
      expect(find.text('This prayer is under Praying for.'), findsOneWidget);
      final prayer = (await app.savedJournal(tester)).single;
      await openTab(tester, 'Walk');
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Praying for'));
      await tapVisible(tester, find.text('MARK ANSWERED'));
      expect((await app.savedJournal(tester)).single.isAnswered, isTrue);

      await openTab(tester, 'Today');
      expect(_card, findsOneWidget);
      expect(find.text('This prayer is under Praying for.'), findsNothing);
      expect(find.text('For my family.'), findsOneWidget);

      await openTab(tester, 'Walk');
      await tapVisible(tester, find.text('UNDO'));
      final reopened = (await app.savedJournal(tester)).single;
      expect(reopened.id, prayer.id);
      expect(reopened.isAnswered, isFalse);
      await openTab(tester, 'Today');
      expect(find.text('This prayer is under Praying for.'), findsOneWidget);
      await tapVisible(tester, _another);
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Prayer'))
            .selected,
        isFalse,
      );
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Family'))
            .selected,
        isFalse,
      );
    });

    testWidgets(
      'a saved card clears its private preview when the store changes',
      (tester) async {
        final journal = TestJournalRepository();
        final original = testStore(journal: journal);
        final newStore = LocalStore.inMemory(ownerId: 'replacement');
        final clock = TestClock();
        var next = 0;
        String nextId() => 'test-${++next}';
        Widget screen(LocalStore store) => ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            clockProvider.overrideWithValue(clock),
            eventIdProvider.overrideWithValue(nextId),
          ],
          child: MaterialApp(
            theme: FsTheme.dark,
            home: Scaffold(body: JournalEntryPage(onDone: () {})),
          ),
        );
        await tester.pumpWidget(screen(original));
        await tester.pumpAndSettle();
        await typeInto(tester, entryBox, 'Private words');
        await tapVisible(tester, entrySave);
        expect(find.text('Private words'), findsOneWidget);
        journal.failReads = true;
        ProviderScope.containerOf(
          tester.element(_card),
        ).invalidate(savedEntryProvider(journal.sent.single.entryId));
        await tester.pumpAndSettle();
        final retry = tester
            .widget<FsButton>(find.widgetWithText(FsButton, 'TRY AGAIN'))
            .onPressed!;
        await tester.pumpWidget(screen(newStore));
        await tester.pumpAndSettle();
        expect(_words, findsNothing);
        expect(find.text('Private words'), findsNothing);
        journal.failReads = false;
        retry();
        expect(find.text('TRY AGAIN'), findsNothing);
        expect(journal.attempts, 1);
        await tester.pumpWidget(screen(original));
        await tester.pumpAndSettle();
        expect(_words, findsNothing);
      },
    );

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

    testWidgets('back returns to Today and My journal opens the list', (
      tester,
    ) async {
      await pumpApp(tester);
      await _saveFromPen(tester, 'First entry.');
      await systemBack(tester);
      expect(find.byType(TodayPage), findsOneWidget);
      await _saveFromPen(tester, 'Second entry.');
      await tapVisible(tester, find.text('‹ BACK'));
      expect(find.byType(TodayPage), findsOneWidget);
      await _saveFromPen(tester, 'Third entry.');
      await tapVisible(tester, savedOpenJournal);
      expect(find.byType(JournalPage), findsOneWidget);
      expect(find.text('Third entry.'), findsOneWidget);
    });

    testWidgets('before a save, system Back, Back and Close from Today’s pen '
        'all return to Today', (tester) async {
      final app = await pumpApp(tester);
      final routes = <Future<void> Function()>[
        () => systemBack(tester),
        () => tapVisible(tester, find.text('‹ BACK')),
        () => tapVisible(
          tester,
          find.byKey(const ValueKey<String>('fs-entry-close')),
        ),
      ];
      for (final leave in routes) {
        await tester.tap(heroButton(FsHeroActionKind.journal));
        await tester.pumpAndSettle();
        await typeInto(tester, entryBox, 'Not saved.');
        await leave();
        expect(find.byType(TodayPage), findsOneWidget);
        expect(find.byType(JournalEntryPage), findsNothing);
        expect(find.byType(JournalPage), findsNothing);
      }
      expect(await app.savedJournal(tester), isEmpty);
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
      expect(tester.widget<Text>(_line).data, startsWith('Loading your entry'));
      expect(_words, findsNothing);

      journal.readGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_line).data, JournalEntryText.saved);
      expect(tester.widget<Text>(_words).data, 'On its way.');
    });

    testWidgets(
      'a failed saved-card reload hides the entry and retry finds the deletion',
      (tester) async {
        final journal = TestJournalRepository();
        final app = await pumpApp(tester, store: testStore(journal: journal));
        await tester.tap(heroButton(FsHeroActionKind.journal));
        await tester.pumpAndSettle();
        await typeInto(tester, entryBox, 'Private prayer.');
        await tapVisible(tester, find.widgetWithText(FilterChip, 'Prayer'));
        await tapVisible(tester, entrySave);
        final entry = (await app.savedJournal(tester)).single;
        final provider = savedEntryProvider(entry.id);
        final container = ProviderScope.containerOf(tester.element(_card));

        journal.failReads = true;
        await journal.apply(
          JournalChange.delete(
            id: 'deleted-by-another-view',
            ownerId: app.ownerId,
            entryId: entry.id,
            at: referenceTime,
          ),
        );
        container.invalidate(provider);
        await tester.pumpAndSettle();
        expect(find.text(JournalEntryText.saved), findsNothing);
        expect(_words, findsNothing);
        expect(find.text('This prayer is under Praying for.'), findsNothing);

        journal.failReads = false;
        final gate = journal.readGate = Completer<void>();
        await tapVisible(tester, find.text('TRY AGAIN'));
        expect(_words, findsNothing);
        expect(find.text(JournalEntryText.saved), findsNothing);
        journal.readGate = null;
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text(JournalEntryText.gone), findsOneWidget);
        expect(await app.savedJournal(tester), isEmpty);
        expect(journal.attempts, 2);
      },
    );

    testWidgets(
      'loading after a successful saved read does not retain its excerpt',
      (tester) async {
        final journal = TestJournalRepository();
        final app = await pumpApp(tester, store: testStore(journal: journal));
        await _saveFromPen(tester, 'Private saved words.');
        final entry = (await app.savedJournal(tester)).single;
        final gate = journal.readGate = Completer<void>();
        ProviderScope.containerOf(
          tester.element(_card),
        ).invalidate(savedEntryProvider(entry.id));
        await tester.pumpAndSettle();
        expect(_words, findsNothing);
        expect(find.text(JournalEntryText.saved), findsNothing);
        journal.readGate = null;
        gate.complete();
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(_words).data, 'Private saved words.');
      },
    );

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
