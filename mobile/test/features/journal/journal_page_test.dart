import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_page_bar.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/journal/data/drift_journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart'
    show journalEntriesProvider;
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

import '../../support/fs_test_support.dart';

/// A journal whose list can lag behind what is committed, and whose direct
/// read can be held or refused.
class _LaggingRead extends TestJournalRepository {
  Future<void>? watchGate;
  Future<void>? entryGate;
  bool failEntryRead = false;
  int entryReads = 0;

  @override
  Stream<List<JournalEntry>> watchEntries(String ownerId) =>
      super.watchEntries(ownerId).asyncMap((entries) async {
        await watchGate;
        return entries;
      });

  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    entryReads++;
    if (failEntryRead) throw StateError('The test refused this read.');
    final snapshot = await super.entry(ownerId, entryId);
    await entryGate;
    return snapshot;
  }
}

class _HeldFailingRead extends _LaggingRead {
  final failureGate = Completer<void>();
  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    await failureGate.future;
    throw StateError('synthetic read failure');
  }
}

class _HeldEditorRead extends _LaggingRead {
  final editorGate = Completer<void>();
  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    final snapshot = await super.entry(ownerId, entryId);
    if (entryReads == 2) await editorGate.future;
    return snapshot;
  }
}

/// An entry from one month before the test's today.
Future<void> _seedAnniversary(LocalStore store) async {
  await store.journal.apply(
    JournalChange.save(
      id: 'seed-old',
      ownerId: store.ownerId,
      entryId: 'old',
      text: 'Private old words.',
      source: JournalSource.pen,
      at: DateTime(2026, 10, 10, 9),
      tags: const {JournalTag.family},
    ),
  );
}

JournalChange _changeAnniversary(LocalStore store, {required bool delete}) =>
    delete
    ? JournalChange.delete(
        id: 'delete-old',
        ownerId: store.ownerId,
        entryId: 'old',
        at: referenceTime,
      )
    : JournalChange.save(
        id: 'edit-old',
        ownerId: store.ownerId,
        entryId: 'old',
        text: 'Newer words.',
        source: JournalSource.pen,
        at: referenceTime,
      );

final Finder _readIt = find.byKey(
  const ValueKey<String>('fs-journal-on-this-day-read'),
);

const String _changedText =
    'This entry has changed or was removed. Check your journal.';

/// Puts an entry straight into the store, as if saved on [at].
Future<void> _seed(
  WidgetTester tester,
  LocalStore store,
  String entryId,
  String text, {
  required DateTime at,
  JournalSource source = JournalSource.pen,
  String prompt = '',
}) async {
  await tester.runAsync(
    () => store.journal.apply(
      JournalChange.save(
        id: 'seed-$entryId',
        ownerId: store.ownerId,
        entryId: entryId,
        text: text,
        source: source,
        at: at,
        prompt: prompt,
      ),
    ),
  );
}

Finder _row(String entryId) =>
    find.byKey(ValueKey<String>('fs-journal-entry-$entryId'));

String _typed(WidgetTester tester) =>
    tester.widget<TextField>(entryBox).controller!.text;

String? _message(WidgetTester tester) => entryMessage.evaluate().isEmpty
    ? null
    : tester.widget<Text>(entryMessage).data;

final Finder _newEntry = find.byKey(const ValueKey<String>('fs-journal-new'));

void main() {
  setUpAll(loadAppFonts);

  group('the Journal page', () {
    test('the cut in a long entry never splits a character in two', () {
      // 219 letters, then an emoji that is two code units long, then more.
      final text = '${'a' * 219}\u{1F64F} and more';
      expect(text.codeUnitAt(219), inInclusiveRange(0xD800, 0xDBFF));
      expect(journalPreview(text), '${'a' * 219}\u{1F64F}…');
      // A flag is two characters to Unicode and one to him.
      final flag = '${'a' * 219}\u{1F1FA}\u{1F1F8} and more';
      expect(journalPreview(flag), '${'a' * 219}\u{1F1FA}\u{1F1F8}…');
      // Plain text is cut where the prototype cuts it, and an entry of
      // exactly the limit is shown whole.
      expect(journalPreview('b' * 300), '${'b' * journalPreviewLength}…');
      expect(journalPreview('b' * journalPreviewLength), 'b' * 220);
    });

    testWidgets('with nothing written says how to start', (tester) async {
      await pumpApp(tester);
      await openJournal(tester);

      expect(find.byType(JournalPage), findsOneWidget);
      expect(find.text('MY JOURNAL'), findsOneWidget);
      expect(find.text(journalEmptyText), findsOneWidget);
    });

    testWidgets('lists his entries newest first, with when each was written', (
      tester,
    ) async {
      final store = testStore();
      // Today is Tuesday, November 10, half past seven.
      await _seed(
        tester,
        store,
        'j1',
        'A week ago.',
        at: DateTime(2026, 11, 3, 6),
      );
      await _seed(
        tester,
        store,
        'j2',
        'Yesterday evening.',
        at: DateTime(2026, 11, 9, 21),
      );
      await _seed(
        tester,
        store,
        'j3',
        'Under the reading.',
        at: DateTime(2026, 11, 10, 6, 45),
        source: JournalSource.devotional,
        prompt: 'A question.',
      );
      await _seed(
        tester,
        store,
        'j4',
        'From the pen.',
        at: DateTime(2026, 11, 10, 7, 5),
      );
      await pumpApp(tester, store: store);
      await openJournal(tester);

      expect(find.text('TODAY · 7:05 AM'), findsOneWidget);
      expect(find.text('TODAY · DEVOTIONAL'), findsOneWidget);
      expect(find.text('YESTERDAY'), findsOneWidget);
      expect(find.text('TUE, NOV 3'), findsOneWidget);
      final tops = <String, double>{
        for (final id in <String>['j4', 'j3', 'j2', 'j1'])
          id: tester.getTopLeft(_row(id)).dy,
      };
      expect(tops['j4']!, lessThan(tops['j3']!));
      expect(tops['j3']!, lessThan(tops['j2']!));
      expect(tops['j2']!, lessThan(tops['j1']!));
      expect(find.text(journalEmptyText), findsNothing);
    });

    testWidgets('shows the start of a long entry, as the prototype does', (
      tester,
    ) async {
      final store = testStore();
      await _seed(
        tester,
        store,
        'j1',
        'a' * 300,
        at: DateTime(2026, 11, 10, 7),
      );
      await pumpApp(tester, store: store);
      await openJournal(tester);

      expect(find.text('${'a' * 220}…'), findsOneWidget);
    });

    testWidgets('Back returns to Today; so does Android back', (tester) async {
      await pumpApp(tester);
      await openJournal(tester);
      await tester.tap(find.widgetWithText(FsButton, '‹ BACK'));
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);

      await openJournal(tester);
      await systemBack(tester);
      expect(find.byType(TodayPage), findsOneWidget);
    });

    testWidgets('is opened from Settings', (tester) async {
      await pumpApp(tester);
      await openSettings(tester);
      expect(find.byType(SettingsPage), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-settings-journal')),
      );
      expect(find.byType(JournalPage), findsOneWidget);
    });
  });

  group('the Walk tab is the same journal (decided 2026-11-17)', () {
    testWidgets('it lists the entries the Journal page under Today lists', (
      tester,
    ) async {
      final app = await pumpApp(tester);
      await _seed(
        tester,
        app.store,
        'j1',
        'Squatted 225 for five.',
        at: DateTime(2026, 11, 9, 18),
      );

      await openTab(tester, 'Walk');

      expect(find.byType(JournalPage), findsOneWidget);
      expect(find.text('MY JOURNAL'), findsOneWidget);
      expect(_row('j1'), findsOneWidget);
      expect(find.text('Squatted 225 for five.'), findsOneWidget);
      // It is the tab's first page: Walk is the tab he is on, and there is
      // no Back to show.
      final shell = tester.widget<FsShell>(find.byType(FsShell));
      expect(shell.destinations[shell.currentIndex].label, 'Walk');
      expect(find.text('‹ BACK'), findsNothing);

      // The same entry, from Today, Settings, "Open my journal".
      await openTab(tester, 'Today');
      await openJournal(tester);
      expect(_row('j1'), findsOneWidget);
      expect(find.text('‹ BACK'), findsOneWidget);
    });

    testWidgets('a new entry written there is saved and listed there', (
      tester,
    ) async {
      final app = await pumpApp(tester);
      await openTab(tester, 'Walk');
      expect(find.byKey(const ValueKey<String>('fs-journal-empty')), findsOne);

      await tester.tap(_newEntry);
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsOneWidget);
      await typeInto(tester, entryBox, 'Written from the Walk tab.');
      await saveNewEntry(tester);

      // Back on the Walk tab's journal, not under Today.
      expect(find.byType(JournalPage), findsOneWidget);
      expect(find.text('Written from the Walk tab.'), findsOneWidget);
      final shell = tester.widget<FsShell>(find.byType(FsShell));
      expect(shell.destinations[shell.currentIndex].label, 'Walk');
      expect(
        (await app.savedJournal(tester)).single.text,
        'Written from the Walk tab.',
      );
    });

    testWidgets('an entry opened there can be changed and deleted, and '
        'Android back returns to the list', (tester) async {
      final app = await pumpApp(tester);
      await _seed(
        tester,
        app.store,
        'j1',
        'As it was.',
        at: DateTime(2026, 11, 9, 18),
      );
      await openTab(tester, 'Walk');

      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      expect(_typed(tester), 'As it was.');
      await systemBack(tester);
      expect(find.byType(JournalPage), findsOneWidget);

      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'As it is now.');
      await tapVisible(tester, entrySave);
      expect(find.text('As it is now.'), findsOneWidget);

      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await tapVisible(tester, entryDelete);
      await tapVisible(tester, entryDelete);
      expect(find.byType(JournalPage), findsOneWidget);
      expect(await app.savedJournal(tester), isEmpty);
      final shell = tester.widget<FsShell>(find.byType(FsShell));
      expect(shell.destinations[shell.currentIndex].label, 'Walk');
    });
  });

  for (final sameOwner in [false, true]) {
    testWidgets(
      'an armed editor cannot show or submit a draft to a replacement store (same owner $sameOwner)',
      (tester) async {
        final first = testStore();
        final other = testStore();
        final second = LocalStore(
          ownerId: sameOwner ? first.ownerId : 'other-member',
          days: other.days,
          journal: other.journal,
          settings: other.settings,
          workouts: other.workouts,
          close: other.close,
        );
        await pumpApp(tester, store: first);
        final at = DateTime(2026, 11, 9, 18);
        await _seed(tester, first, 'j1', 'Original entry.', at: at);
        await _seed(tester, second, 'j1', 'Other entry.', at: at);
        await openJournal(tester);
        await tapVisible(tester, _row('j1'));
        await typeInto(tester, entryBox, 'First store draft.');
        await tapVisible(tester, entryDelete);
        final confirm = tester.widget<FsButton>(entryDelete).onPressed!;
        final save = tester.widget<FsButton>(entrySave).onPressed!;
        final next = await pumpApp(tester, store: second);
        expect(find.text('First store draft.'), findsNothing);
        expect(entryDelete, findsNothing);
        expect(entrySave, findsNothing);
        confirm();
        save();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect((await next.savedJournal(tester)).single.text, 'Other entry.');
      },
    );
  }

  for (final deleting in [false, true]) {
    testWidgets(
      'a late ${deleting ? "delete" : "save"} cannot close another store’s journal',
      (tester) async {
        final pending = Completer<void>();
        final journal = TestJournalRepository();
        final first = testStore(journal: journal);
        await pumpApp(tester, store: first);
        await _seed(
          tester,
          first,
          'j1',
          'Original entry.',
          at: DateTime(2026, 11, 9, 18),
        );
        await openJournal(tester);
        await tapVisible(tester, _row('j1'));
        journal.answerGate = pending;
        if (deleting) {
          await tapVisible(tester, entryDelete);
          await tapVisible(tester, entryDelete);
        } else {
          await typeInto(tester, entryBox, 'Draft awaiting reply.');
          await tapVisible(tester, entrySave);
        }
        expect(journal.attempts, 2);
        final next = await pumpApp(tester, store: testStore());
        expect(entryBox, findsNothing);
        await tapVisible(tester, find.text('‹ BACK'));
        await tapVisible(tester, _newEntry);
        await typeInto(tester, entryBox, 'Another store draft.');
        pending.complete();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_typed(tester), 'Another store draft.');
        expect(await next.savedJournal(tester), isEmpty);
      },
    );
  }

  group('the same entry open on the Walk tab and under Today', () {
    testWidgets('old delete confirmation keeps the newer revision and draft', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final app = await pumpApp(tester, store: testStore(journal: journal));
      await _seed(
        tester,
        app.store,
        'j1',
        'Original words.',
        at: DateTime(2026, 11, 9, 18),
      );
      await openJournal(tester);
      await tapVisible(tester, _row('j1'));
      await typeInto(tester, entryBox, 'Unstored Today words.');
      await tapVisible(tester, entryDelete);

      await openTab(tester, 'Walk');
      await tapVisible(tester, _row('j1'));
      await typeInto(tester, entryBox, 'Newer Walk words.');
      await tapVisible(tester, entrySave);
      await openTab(tester, 'Today');
      expect(_typed(tester), 'Unstored Today words.');
      await tapVisible(tester, entryDelete);

      expect((await app.savedJournal(tester)).map((entry) => entry.text), [
        'Newer Walk words.',
      ]);
      expect(_typed(tester), 'Unstored Today words.');
      expect(
        _message(tester),
        'This entry changed. Reopen it before deleting.',
      );
      journal.failWrites = true;
      await tapVisible(tester, entrySave);
      expect(
        _message(tester),
        '${JournalEntryText.failed} ${JournalEntryText.deleteChanged}',
      );
      expect(_typed(tester), 'Unstored Today words.');
      journal.failWrites = false;
      await tapVisible(tester, entrySave);
      expect(_message(tester), JournalEntryText.separate);
      expect(_typed(tester), 'Unstored Today words.');
      expect((await app.savedJournal(tester)).single.text, 'Newer Walk words.');

      await tapVisible(tester, find.byKey(const ValueKey('fs-entry-close')));
      await tapVisible(tester, _row('j1'));
      expect(_typed(tester), 'Newer Walk words.');
      await tapVisible(tester, entryDelete);
      expect((await app.savedJournal(tester)).single.text, 'Newer Walk words.');
      await tapVisible(tester, entryDelete);
      expect(await app.savedJournal(tester), isEmpty);
    });

    testWidgets('delete accepts this editor’s save when its answer was lost', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final app = await pumpApp(tester, store: testStore(journal: journal));
      await _seed(
        tester,
        app.store,
        'j1',
        'Original words.',
        at: DateTime(2026, 11, 9, 18),
      );
      await openJournal(tester);
      await tapVisible(tester, _row('j1'));
      await typeInto(tester, entryBox, 'My edit.');
      journal.throwAfterStoring = true;
      await tapVisible(tester, entrySave);
      expect(_message(tester), JournalEntryText.failed);
      expect((await app.savedJournal(tester)).single.text, 'My edit.');
      journal.throwAfterStoring = false;
      await tapVisible(tester, entryDelete);
      await tapVisible(tester, entryDelete);
      expect(await app.savedJournal(tester), isEmpty);
    });

    // Each tab keeps its own pages, so one entry can be open in both.
    Future<AppHarness> openInBoth(WidgetTester tester) async {
      final app = await pumpApp(tester);
      await _seed(
        tester,
        app.store,
        'j1',
        'As both pages opened it.',
        at: DateTime(2026, 11, 9, 18),
      );
      // Open on the Walk tab, and typed over, but not saved.
      await openTab(tester, 'Walk');
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Typed on the Walk tab.');

      // Open under Today as well, changed there and saved.
      await openTab(tester, 'Today');
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      expect(_typed(tester), 'As both pages opened it.');
      await typeInto(tester, entryBox, 'Saved under Today.');
      await tapVisible(tester, entrySave);
      expect(
        (await app.savedJournal(tester)).single.text,
        'Saved under Today.',
      );

      // Back on the Walk tab, the page still holds what he typed there.
      await openTab(tester, 'Walk');
      expect(_typed(tester), 'Typed on the Walk tab.');
      return app;
    }

    testWidgets('a save from the page that is out of date does not replace '
        'the newer words: it says so and keeps what he typed', (tester) async {
      final app = await openInBoth(tester);

      await tapVisible(tester, entrySave);

      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(_message(tester), JournalEntryText.separate);
      expect(_typed(tester), 'Typed on the Walk tab.');
      final entry = (await app.savedJournal(tester)).single;
      expect(entry.text, 'Saved under Today.');
      expect(entry.revision, 2);
      // The page is no longer that entry's: there is nothing here to delete.
      expect(entryDelete, findsNothing);
    });

    testWidgets('saving again keeps both: his words become a new entry', (
      tester,
    ) async {
      final app = await openInBoth(tester);
      await tapVisible(tester, entrySave);
      expect(_message(tester), JournalEntryText.separate);

      await tapVisible(tester, entrySave);

      expect(find.byType(JournalPage), findsOneWidget);
      final entries = await app.savedJournal(tester);
      expect(entries.map((e) => e.text).toSet(), <String>{
        'Saved under Today.',
        'Typed on the Walk tab.',
      });
      expect(entries.firstWhere((e) => e.id == 'j1').revision, 2);
    });
  });

  group('editing an entry (P06 acceptance 3)', () {
    testWidgets('opens with his words and saves the change to the same entry', (
      tester,
    ) async {
      final store = testStore();
      await _seed(
        tester,
        store,
        'j1',
        'As first written.',
        at: DateTime(2026, 11, 9, 21),
        source: JournalSource.devotional,
        prompt: 'What possession has too much of your heart?',
      );
      final app = await pumpApp(tester, store: store);
      await openJournal(tester);

      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(find.text('Edit your entry'), findsOneWidget);
      expect(find.text('MON, NOV 9 · 9:00 PM'), findsOneWidget);
      expect(
        find.text('What possession has too much of your heart?'),
        findsOneWidget,
      );
      expect(_typed(tester), 'As first written.');

      await typeInto(tester, entryBox, 'As changed.');
      await tapVisible(tester, entrySave);

      // Back on the list, which shows the change.
      expect(find.byType(JournalPage), findsOneWidget);
      expect(find.text('As changed.'), findsOneWidget);
      expect(find.text('As first written.'), findsNothing);
      final entry = (await app.savedJournal(tester)).single;
      expect(entry.id, 'j1');
      expect(entry.text, 'As changed.');
      expect(entry.revision, 2);
      expect(entry.editedAtUtc, referenceTime.toUtc());
      // Where and when it was first written do not change.
      expect(entry.source, JournalSource.devotional);
      expect(entry.createdAtUtc, DateTime(2026, 11, 9, 21).toUtc());
    });

    testWidgets('a failed save keeps his text on screen and the retry works', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final store = testStore(journal: journal);
      await _seed(
        tester,
        store,
        'j1',
        'As first written.',
        at: DateTime(2026, 11, 9, 21),
      );
      final app = await pumpApp(tester, store: store);
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();

      journal.failWrites = true;
      await typeInto(tester, entryBox, 'A change that fails first.');
      await tapVisible(tester, entrySave);

      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(_message(tester), JournalEntryText.failed);
      expect(_typed(tester), 'A change that fails first.');
      expect((await app.savedJournal(tester)).single.text, 'As first written.');

      journal.failWrites = false;
      await tapVisible(tester, entrySave);

      expect(find.byType(JournalPage), findsOneWidget);
      final entries = await app.savedJournal(tester);
      expect(entries, hasLength(1));
      expect(entries.single.text, 'A change that fails first.');
    });

    testWidgets('a save that was stored without its answer is not "somewhere '
        'else": other words from the same page still change the entry', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final store = testStore(journal: journal);
      await _seed(
        tester,
        store,
        'j1',
        'As first written.',
        at: DateTime(2026, 11, 9, 21),
      );
      final app = await pumpApp(tester, store: store);
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();

      journal.throwAfterStoring = true;
      await typeInto(tester, entryBox, 'Stored, answer lost.');
      await tapVisible(tester, entrySave);
      expect(_message(tester), JournalEntryText.failed);
      expect((await app.savedJournal(tester)).single.revision, 2);

      journal.throwAfterStoring = false;
      await typeInto(tester, entryBox, 'Stored, answer lost. And more.');
      await tapVisible(tester, entrySave);

      expect(find.byType(JournalPage), findsOneWidget);
      final entry = (await app.savedJournal(tester)).single;
      expect(entry.id, 'j1');
      expect(entry.text, 'Stored, answer lost. And more.');
      expect(entry.revision, 3);
    });

    testWidgets('emptying it is not a save', (tester) async {
      final store = testStore();
      await _seed(
        tester,
        store,
        'j1',
        'Still here.',
        at: DateTime(2026, 11, 9, 21),
      );
      final app = await pumpApp(tester, store: store);
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();

      await typeInto(tester, entryBox, '  ');
      await tapVisible(tester, entrySave);

      expect(_message(tester), JournalEntryText.empty);
      expect((await app.savedJournal(tester)).single.text, 'Still here.');
    });

    testWidgets('Close leaves the entry as it was', (tester) async {
      final store = testStore();
      await _seed(
        tester,
        store,
        'j1',
        'Unchanged.',
        at: DateTime(2026, 11, 9, 21),
      );
      final app = await pumpApp(tester, store: store);
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Typed, then closed.');

      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-entry-close')),
      );

      expect(find.byType(JournalPage), findsOneWidget);
      expect((await app.savedJournal(tester)).single.text, 'Unchanged.');
      // Opening it again shows what is saved, not what was typed.
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      expect(_typed(tester), 'Unchanged.');
    });

    testWidgets('Android back from an entry returns to the list', (
      tester,
    ) async {
      final store = testStore();
      await _seed(
        tester,
        store,
        'j1',
        'Unchanged.',
        at: DateTime(2026, 11, 9, 21),
      );
      await pumpApp(tester, store: store);
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();

      await systemBack(tester);

      expect(find.byType(JournalPage), findsOneWidget);
    });

    testWidgets('one entry\'s words never appear in another entry\'s box', (
      tester,
    ) async {
      final store = testStore();
      await _seed(
        tester,
        store,
        'j1',
        'The first.',
        at: DateTime(2026, 11, 8, 21),
      );
      await _seed(
        tester,
        store,
        'j2',
        'The second.',
        at: DateTime(2026, 11, 9, 21),
      );
      await pumpApp(tester, store: store);
      await openJournal(tester);

      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Typed into the first.');
      await systemBack(tester);
      await tester.tap(_row('j2'));
      await tester.pumpAndSettle();

      expect(_typed(tester), 'The second.');
    });
  });

  group('deleting an entry (P06 acceptance 3)', () {
    testWidgets('takes a second tap, then the entry is gone', (tester) async {
      final store = testStore();
      await _seed(
        tester,
        store,
        'j1',
        'To be deleted.',
        at: DateTime(2026, 11, 9, 21),
      );
      await _seed(
        tester,
        store,
        'j2',
        'To be kept.',
        at: DateTime(2026, 11, 8, 21),
      );
      final app = await pumpApp(tester, store: store);
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<FsButton>(entryDelete).label,
        JournalEntryText.delete,
      );

      // One tap only asks.
      await tapVisible(tester, entryDelete);
      expect(
        tester.widget<FsButton>(entryDelete).label,
        JournalEntryText.deleteSure,
      );
      expect(await app.savedJournal(tester), hasLength(2));

      await tapVisible(tester, entryDelete);

      expect(find.byType(JournalPage), findsOneWidget);
      expect(find.text('To be deleted.'), findsNothing);
      expect(find.text('To be kept.'), findsOneWidget);
      expect((await app.savedJournal(tester)).single.id, 'j2');
    });

    testWidgets('a delete that fails says so and leaves the entry', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final store = testStore(journal: journal);
      await _seed(
        tester,
        store,
        'j1',
        'Still here.',
        at: DateTime(2026, 11, 9, 21),
      );
      final app = await pumpApp(tester, store: store);
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();

      journal.failWrites = true;
      await tapVisible(tester, entryDelete);
      await tapVisible(tester, entryDelete);

      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(_message(tester), JournalEntryText.deleteFailed);
      expect(_typed(tester), 'Still here.');
      expect(await app.savedJournal(tester), hasLength(1));

      // It asks again before it deletes.
      journal.failWrites = false;
      await tapVisible(tester, entryDelete);
      expect(await app.savedJournal(tester), hasLength(1));
      await tapVisible(tester, entryDelete);
      expect(await app.savedJournal(tester), isEmpty);
      expect(find.text(journalEmptyText), findsOneWidget);
    });
  });

  group('a new entry from the pen', () {
    testWidgets('on Today opens an empty entry and saves it', (tester) async {
      final app = await pumpApp(tester);

      await tester.tap(heroButton(FsHeroActionKind.journal));
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(find.text('Journal'), findsOneWidget);
      expect(find.text('TUE, NOV 10 · 7:30 AM'), findsOneWidget);
      expect(find.text(JournalEntryText.private), findsOneWidget);
      expect(_typed(tester), isEmpty);
      // There is nothing to delete yet.
      expect(entryDelete, findsNothing);

      await typeInto(tester, entryBox, 'Squatted 225 for five.');
      await saveNewEntry(tester);

      expect(find.byType(JournalPage), findsOneWidget);
      expect(find.text('Squatted 225 for five.'), findsOneWidget);
      final entry = (await app.savedJournal(tester)).single;
      expect(entry.source, JournalSource.pen);
      expect(entry.prompt, isEmpty);
      expect(entry.createdAtUtc, referenceTime.toUtc());
    });

    testWidgets(
      'a failed save keeps the text; retries make exactly one entry',
      (tester) async {
        final journal = TestJournalRepository()..failWrites = true;
        final app = await pumpApp(tester, store: testStore(journal: journal));
        await openJournal(tester);
        await tester.tap(_newEntry);
        await tester.pumpAndSettle();

        await typeInto(tester, entryBox, 'Will not save at first.');
        await tapVisible(tester, entrySave);
        await tapVisible(tester, entrySave);

        expect(_message(tester), JournalEntryText.failed);
        expect(_typed(tester), 'Will not save at first.');
        expect(await app.savedJournal(tester), isEmpty);

        journal.failWrites = false;
        await saveNewEntry(tester);

        expect(find.byType(JournalPage), findsOneWidget);
        expect(await app.savedJournal(tester), hasLength(1));
        expect(journal.sent, hasLength(3));
        expect(journal.sent.map((c) => c.entryId).toSet(), hasLength(1));
      },
    );

    testWidgets('he cannot leave while a save is on its way, so a failure '
        'still finds his words and tells him', (tester) async {
      final journal = TestJournalRepository()..gate = Completer<void>();
      final app = await pumpApp(tester, store: testStore(journal: journal));
      await openJournal(tester);
      await tester.tap(_newEntry);
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Slow to save, then refused.');
      await tester.ensureVisible(entrySave);
      await tester.pumpAndSettle();
      await tester.tap(entrySave);
      await tester.pump();
      expect(journal.attempts, 1);

      // Android's back button, and Back in the page's own bar: neither
      // leaves the page while the save has not answered.
      await systemBack(tester);
      expect(find.byType(JournalEntryPage), findsOneWidget);
      await tester.ensureVisible(find.text('‹ BACK'));
      await tester.pump();
      await tester.tap(find.text('‹ BACK'));
      await tester.pump();
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(find.byType(JournalPage), findsNothing);

      // The save is refused. He is still here, with his words and the line.
      journal.failWrites = true;
      journal.gate!.complete();
      journal.gate = null;
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(_message(tester), JournalEntryText.failed);
      expect(_typed(tester), 'Slow to save, then refused.');
      expect(await app.savedJournal(tester), isEmpty);

      // Now nothing is on its way, and Back works again.
      await systemBack(tester);
      expect(find.byType(JournalEntryPage), findsNothing);
    });

    testWidgets(
      'a save that was stored after all is not stored twice by the retry',
      (tester) async {
        final journal = TestJournalRepository()..throwAfterStoring = true;
        final app = await pumpApp(tester, store: testStore(journal: journal));
        await openJournal(tester);
        await tester.tap(_newEntry);
        await tester.pumpAndSettle();
        await typeInto(tester, entryBox, 'Stored, answer lost.');
        await tapVisible(tester, entrySave);
        expect(_message(tester), JournalEntryText.failed);

        journal.throwAfterStoring = false;
        await saveNewEntry(tester);

        expect(find.byType(JournalPage), findsOneWidget);
        final entry = (await app.savedJournal(tester)).single;
        expect(entry.revision, 1);
        expect(journal.sent.map((c) => c.id).toSet(), hasLength(1));
        expect(
          await tester.runAsync(
            () => journal.changesFor(app.ownerId, entry.id),
          ),
          hasLength(1),
        );
      },
    );

    testWidgets('with nothing written is not saved', (tester) async {
      final app = await pumpApp(tester);
      await openJournal(tester);
      await tester.tap(_newEntry);
      await tester.pumpAndSettle();

      await tapVisible(tester, entrySave);

      expect(_message(tester), JournalEntryText.empty);
      expect(await app.savedJournal(tester), isEmpty);
    });
  });

  group('what he typed is never lost', () {
    for (final tabLabel in <String>['Today', 'Walk']) {
      testWidgets('tapping the $tabLabel tab he is already on, while a save '
          'is on its way, does not close the entry: a failure still finds '
          'his words and tells him', (tester) async {
        final journal = TestJournalRepository()..gate = Completer<void>();
        final app = await pumpApp(tester, store: testStore(journal: journal));
        if (tabLabel == 'Today') {
          await openJournal(tester);
        } else {
          await openTab(tester, 'Walk');
        }
        await tester.tap(_newEntry);
        await tester.pumpAndSettle();
        await typeInto(tester, entryBox, 'Slow to save, then refused.');
        await tester.ensureVisible(entrySave);
        await tester.pumpAndSettle();
        await tester.tap(entrySave);
        await tester.pump();
        expect(journal.attempts, 1);

        // The tab he is on. With nothing on its way this returns the tab
        // to its first page.
        await tester.tap(tab(tabLabel));
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsOneWidget);

        // The save is refused. He is still here, with his words and the line.
        journal.failWrites = true;
        journal.gate!.complete();
        journal.gate = null;
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsOneWidget);
        expect(_message(tester), JournalEntryText.failed);
        expect(_typed(tester), 'Slow to save, then refused.');
        expect(await app.savedJournal(tester), isEmpty);

        // Now nothing is on its way, and the tab goes to its first page.
        await tester.tap(tab(tabLabel));
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsNothing);
      });
    }

    testWidgets('tapping another tab while a save is on its way is not '
        'stopped, and the entry page is as he left it when he comes back', (
      tester,
    ) async {
      final journal = TestJournalRepository()..gate = Completer<void>();
      await pumpApp(tester, store: testStore(journal: journal));
      await openTab(tester, 'Walk');
      await tester.tap(_newEntry);
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Slow to save, then refused.');
      await tester.ensureVisible(entrySave);
      await tester.pumpAndSettle();
      await tester.tap(entrySave);
      await tester.pump();

      await tester.tap(tab('Today'));
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);
      journal.failWrites = true;
      journal.gate!.complete();
      journal.gate = null;
      await tester.pumpAndSettle();

      await openTab(tester, 'Walk');
      expect(_message(tester), JournalEntryText.failed);
      expect(_typed(tester), 'Slow to save, then refused.');
    });

    for (final deletes in <bool>[false, true]) {
      testWidgets('a ${deletes ? 'delete' : 'change'} stored after he went to '
          'another tab does not take him away from there', (tester) async {
        final journal = TestJournalRepository();
        final app = await pumpApp(tester, store: testStore(journal: journal));
        await _seed(
          tester,
          app.store,
          'j1',
          'As it was.',
          at: DateTime(2026, 11, 9, 18),
        );
        await openTab(tester, 'Walk');
        await tester.tap(_row('j1'));
        await tester.pumpAndSettle();
        journal.gate = Completer<void>();
        if (deletes) {
          await tapVisible(tester, entryDelete);
          await tapVisible(tester, entryDelete);
        } else {
          await typeInto(tester, entryBox, 'As it is.');
          await tapVisible(tester, entrySave);
        }
        await openTab(tester, 'Today');
        journal.gate!.complete();
        journal.gate = null;
        await tester.pumpAndSettle();
        expect(find.byType(TodayPage), findsOneWidget);
        expect(
          (await app.savedJournal(tester)).map((entry) => entry.text),
          deletes ? isEmpty : <String>['As it is.'],
        );

        // The page he left has nothing more to say, and goes.
        await openTab(tester, 'Walk');
        expect(find.byType(JournalEntryPage), findsNothing);
        expect(find.byType(JournalPage), findsOneWidget);
      });
    }

    testWidgets('Back while a slow save waits, after the entry was deleted on '
        'the other tab, does not lose the words that save is refused', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final app = await pumpApp(tester, store: testStore(journal: journal));
      await _seed(
        tester,
        app.store,
        'j1',
        'As both pages opened it.',
        at: DateTime(2026, 11, 9, 18),
      );
      await openTab(tester, 'Walk');
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Typed on the Walk tab.');
      final gate = journal.gate = Completer<void>();
      await tapVisible(tester, entrySave);
      journal.gate = null;

      await openTab(tester, 'Today');
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await tapVisible(tester, entryDelete);
      await tapVisible(tester, entryDelete);
      expect(await app.savedJournal(tester), isEmpty);

      await openTab(tester, 'Walk');
      await tester.tap(
        find.descendant(
          of: find.byType(FsPageBar),
          matching: find.byType(FsButton),
        ),
      );
      await tester.pumpAndSettle();
      await systemBack(tester);
      expect(find.byType(JournalEntryPage), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_message(tester), JournalEntryText.separate);
      expect(_typed(tester), 'Typed on the Walk tab.');
      await tapVisible(tester, entrySave);
      expect(
        (await app.savedJournal(tester)).single.text,
        'Typed on the Walk tab.',
      );
    });

    testWidgets('Back in the same moment as a save fails does not take his '
        'words away before he is told', (tester) async {
      final journal = TestJournalRepository()..gate = Completer<void>();
      await pumpApp(tester, store: testStore(journal: journal));
      await openTab(tester, 'Walk');
      await tester.tap(_newEntry);
      await tester.pumpAndSettle();
      await typeInto(tester, entryBox, 'Refused.');
      await tapVisible(tester, entrySave);
      journal.failWrites = true;
      journal.gate!.complete();
      // The answer is in; no frame has been drawn since.
      await tester.idle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(_message(tester), JournalEntryText.failed);
      expect(_typed(tester), 'Refused.');
    });

    // Each tab keeps its own pages, so one entry can be open in both.
    Future<AppHarness> deletedOnTheOtherTab(
      WidgetTester tester, {
      required String? typed,
      bool tagOnly = false,
      bool setController = false,
      bool saveInFlight = false,
      TestJournalRepository? repository,
    }) async {
      final journal = repository ?? TestJournalRepository();
      final app = await pumpApp(tester, store: testStore(journal: journal));
      await _seed(
        tester,
        app.store,
        'j1',
        'As both pages opened it.',
        at: DateTime(2026, 11, 9, 18),
      );
      await openTab(tester, 'Walk');
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      if (setController) {
        // Normal typing is limited, but the controller can hold longer text.
        tester.widget<TextField>(entryBox).controller!.text = typed!;
        await tester.pumpAndSettle();
      } else if (typed != null) {
        await typeInto(tester, entryBox, typed);
      }

      if (tagOnly) {
        await tapVisible(tester, find.widgetWithText(FilterChip, 'Family'));
      }
      Completer<void>? gate;
      if (saveInFlight) {
        gate = journal.gate = Completer<void>();
        await tapVisible(tester, entrySave);
        journal.gate = null;
      }

      // Open under Today as well, and deleted there.
      await openTab(tester, 'Today');
      await openJournal(tester);
      await tester.tap(_row('j1'));
      await tester.pumpAndSettle();
      await tapVisible(tester, entryDelete);
      await tapVisible(tester, entryDelete);
      expect(await app.savedJournal(tester), isEmpty);

      await openTab(tester, 'Walk');
      gate?.complete();
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('deleting an untouched padded legacy entry discards its box', (
      tester,
    ) async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final base = testStore();
      final store = LocalStore(
        ownerId: base.ownerId,
        days: base.days,
        journal: DriftJournalRepository(database),
        settings: base.settings,
        workouts: base.workouts,
        close: database.close,
      );
      await _seed(
        tester,
        store,
        'j1',
        'private words',
        at: DateTime(2026, 11, 9, 18),
      );
      await tester.runAsync(
        () => database.customStatement(
          'UPDATE journal_entries SET body = ?, body_format = ? WHERE id = ?',
          ['  private words  ', 'plain-v1', 'j1'],
        ),
      );
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      await tapVisible(tester, _row('j1'));
      expect(_typed(tester), '  private words  ');

      await openTab(tester, 'Today');
      await openJournal(tester);
      await tapVisible(tester, _row('j1'));
      await tapVisible(tester, entryDelete);
      await tapVisible(tester, entryDelete);
      await openTab(tester, 'Walk');

      expect(find.text(JournalEntryText.gone), findsOneWidget);
      expect(entryBox, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    for (final saveInFlight in [false, true]) {
      testWidgets(
        'tag edits cannot recover deleted words (pending save: $saveInFlight)',
        (tester) async {
          final app = await deletedOnTheOtherTab(
            tester,
            typed: null,
            tagOnly: true,
            saveInFlight: saveInFlight,
          );
          expect(find.text(JournalEntryText.gone), findsOneWidget);
          expect(entryBox, findsNothing);
          expect(entrySave, findsNothing);
          expect(await app.savedJournal(tester), isEmpty);
        },
      );
    }

    testWidgets('an entry deleted on the other tab while he was changing it '
        'here: his words stay in the box and the page says what happened', (
      tester,
    ) async {
      await deletedOnTheOtherTab(tester, typed: 'Typed on the Walk tab.');

      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(_typed(tester), 'Typed on the Walk tab.');
      expect(_message(tester), JournalEntryText.separate);
      // The page is no longer that entry's: there is nothing here to delete.
      expect(entryDelete, findsNothing);
      expect(find.text(JournalEntryText.gone), findsNothing);
    });

    testWidgets('a deleted entry leaves overlength edits in the editor', (
      tester,
    ) async {
      final typed = '👍' * 2001;
      final app = await deletedOnTheOtherTab(
        tester,
        typed: typed,
        setController: true,
      );
      expect(_typed(tester), typed);
      expect(_message(tester), JournalEntryText.separate);
      expect(entryDelete, findsNothing);

      await tapVisible(tester, entrySave);
      expect(_message(tester), JournalEntryText.tooLong);
      expect(_typed(tester), typed);
      expect(await app.savedJournal(tester), isEmpty);

      final shortened = '👍' * 2000;
      await typeInto(tester, entryBox, shortened);
      await tapVisible(tester, entrySave);
      expect((await app.savedJournal(tester)).single.text, shortened);
    });

    testWidgets('saving then keeps his words as a new entry', (tester) async {
      final app = await deletedOnTheOtherTab(
        tester,
        typed: 'Typed on the Walk tab.',
      );

      await tapVisible(tester, entrySave);

      expect(find.byType(JournalPage), findsOneWidget);
      final entry = (await app.savedJournal(tester)).single;
      expect(entry.text, 'Typed on the Walk tab.');
      expect(entry.id, isNot('j1'));
      expect(entry.revision, 1);
    });

    testWidgets(
      'a deleted replacement with a lost save answer can start again',
      (tester) async {
        final journal = TestJournalRepository();
        final app = await deletedOnTheOtherTab(
          tester,
          typed: 'Typed on the Walk tab.',
          repository: journal,
        );
        const originalWords = 'As both pages opened it.';
        await typeInto(tester, entryBox, originalWords);
        journal.throwAfterStoring = true;
        await tapVisible(tester, entrySave);
        expect(_message(tester), JournalEntryText.failed);
        final saved = (await app.savedJournal(tester)).single;
        final firstSave = journal.sent.last;
        expect(saved.id, isNot('j1'));

        journal.throwAfterStoring = false;
        await openTab(tester, 'Today');
        await tapVisible(tester, _row(saved.id));
        await tapVisible(tester, entryDelete);
        await tapVisible(tester, entryDelete);
        expect(await app.savedJournal(tester), isEmpty);

        await openTab(tester, 'Walk');
        await tapVisible(tester, entrySave);
        expect(journal.sent.last.id, firstSave.id);
        expect(_message(tester), JournalEntryText.separate);
        expect(_typed(tester), originalWords);
        expect(await app.savedJournal(tester), isEmpty);

        await tapVisible(tester, entrySave);
        final replacement = (await app.savedJournal(tester)).single;
        expect(replacement.text, originalWords);
        expect(replacement.id, isNot(anyOf('j1', saved.id)));
      },
    );

    testWidgets('an entry deleted on the other tab that he had not changed '
        'here is simply gone', (tester) async {
      await deletedOnTheOtherTab(tester, typed: null);

      expect(find.text(JournalEntryText.gone), findsOneWidget);
      expect(entryBox, findsNothing);
    });

    testWidgets('an entry deleted on the other tab after he had emptied the '
        'box here is gone too: there is nothing of his to keep', (
      tester,
    ) async {
      await deletedOnTheOtherTab(tester, typed: '   ');

      expect(find.text(JournalEntryText.gone), findsOneWidget);
      expect(entryBox, findsNothing);
    });
  });

  for (final recovery in ['same revision', 'deleted', 'changed revision']) {
    testWidgets('journal read retry keeps the draft private ($recovery)', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final journal = TestJournalRepository();
      final store = testStore(journal: journal);
      await _seed(tester, store, 'j1', 'The original text.', at: referenceTime);
      await pumpApp(
        tester,
        store: store,
        size: const Size(320, 568),
        textScale: 2,
      );
      await openTab(tester, 'Walk');
      await tapVisible(tester, _row('j1'));
      final deleted = recovery == 'deleted';
      final changed = recovery == 'changed revision';
      if (!deleted) {
        await typeInto(tester, entryBox, 'A private edit.');
      }
      final family = find.widgetWithText(FilterChip, 'Family');
      await tapVisible(tester, family);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(JournalEntryPage)),
      );
      journal.failReads = true;
      container.invalidate(journalEntriesProvider);
      await tester.pumpAndSettle();
      expect(find.text('Your journal could not be read.'), findsOneWidget);
      expect(find.bySemanticsLabel('Try again'), findsOneWidget);
      semantics.dispose();
      expect(entryBox, findsNothing);

      if (deleted) {
        await journal.apply(
          JournalChange.delete(
            id: 'gone',
            ownerId: store.ownerId,
            entryId: 'j1',
            at: referenceTime,
          ),
        );
      }
      if (changed) {
        await journal.apply(
          JournalChange.save(
            id: 'new-version',
            ownerId: store.ownerId,
            entryId: 'j1',
            source: JournalSource.pen,
            text: 'Newer stored text.',
            at: referenceTime,
          ),
        );
      }
      journal.failReads = false;
      final gate = journal.readGate = Completer<void>();
      final attempts = journal.attempts;
      await tapVisible(tester, find.text('TRY AGAIN'));
      expect(entryBox, findsNothing);
      expect(find.text(JournalEntryText.loading), findsOneWidget);
      expect(find.text('TRY AGAIN'), findsNothing);
      journal.readGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(journal.attempts, attempts);
      if (deleted) {
        expect(find.text(JournalEntryText.gone), findsOneWidget);
        expect(entryBox, findsNothing);
      } else {
        expect(_typed(tester), 'A private edit.');
        expect(tester.widget<FilterChip>(family).selected, isTrue);
        if (changed) {
          await tapVisible(tester, entrySave);
          expect(_message(tester), JournalEntryText.separate);
          expect(_typed(tester), 'A private edit.');
          expect(
            (await journal.entry(store.ownerId, 'j1'))?.text,
            'Newer stored text.',
          );
        }
      }
    });
  }

  testWidgets('an editor retry from the prior owner cannot restore its draft', (
    tester,
  ) async {
    final journal = TestJournalRepository();
    final original = testStore(journal: journal);
    final replacement = LocalStore.inMemory(ownerId: 'replacement');
    await _seed(
      tester,
      original,
      'j1',
      'First owner entry.',
      at: referenceTime,
    );
    await _seed(
      tester,
      replacement,
      'j1',
      'Second owner entry.',
      at: referenceTime,
    );
    final clock = TestClock();
    Widget page(LocalStore store) => ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(clock),
      ],
      child: MaterialApp(
        theme: FsTheme.dark,
        home: Scaffold(
          body: JournalEntryPage(entryId: 'j1', onDone: () {}),
        ),
      ),
    );
    await tester.pumpWidget(page(original));
    await tester.pumpAndSettle();
    await typeInto(tester, entryBox, 'Unsaved private edit.');
    journal.failReads = true;
    ProviderScope.containerOf(
      tester.element(find.byType(JournalEntryPage)),
    ).invalidate(journalEntriesProvider);
    await tester.pumpAndSettle();
    final retry = tester
        .widget<FsButton>(find.widgetWithText(FsButton, 'TRY AGAIN'))
        .onPressed!;
    await tester.pumpWidget(page(replacement));
    await tester.pumpAndSettle();
    journal.failReads = false;
    retry();
    await tester.pumpAndSettle();
    expect(
      find.text('Your journal changed. Go back to open it again.'),
      findsOneWidget,
    );
    expect(entryBox, findsNothing);
    expect(find.text('TRY AGAIN'), findsNothing);

    await tester.pumpWidget(page(original));
    await tester.pumpAndSettle();
    expect(entryBox, findsNothing);
    expect(journal.attempts, 1);
    expect(
      (await replacement.journal.entry(replacement.ownerId, 'j1'))?.text,
      'Second owner entry.',
    );
  });

  group('Read it confirms the entry before opening it', () {
    testWidgets('an unverified row can recover after midnight', (tester) async {
      final journal = _LaggingRead()..failEntryRead = true;
      final store = testStore(journal: journal);
      final clock = TestClock();
      await _seedAnniversary(store);
      await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Walk');
      await tapVisible(tester, _readIt);
      expect(_row('old'), findsNothing);

      journal.failEntryRead = false;
      clock.time = DateTime(2026, 11, 11, 8);
      ProviderScope.containerOf(
        tester.element(find.byType(JournalPage)),
      ).read(todayDateProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(_readIt, findsNothing);
      expect(_row('old'), findsOneWidget);
      expect(find.byType(JournalEntryPage), findsNothing);
    });

    for (final filter in ['Family', 'Praying for']) {
      testWidgets('an unverified row has a retry in the $filter view', (
        tester,
      ) async {
        final journal = _LaggingRead()..failEntryRead = true;
        final store = testStore(journal: journal);
        await store.journal.apply(
          JournalChange.save(
            id: 'seed-old',
            ownerId: store.ownerId,
            entryId: 'old',
            text: 'Private old words.',
            source: JournalSource.pen,
            at: DateTime(2026, 10, 10, 9),
            tags: const {JournalTag.family, JournalTag.prayer},
          ),
        );
        await _seed(tester, store, 'plain', 'Plain entry.', at: referenceTime);
        await pumpApp(tester, store: store);
        await openTab(tester, 'Walk');
        await tapVisible(tester, _readIt);
        await tapVisible(tester, find.widgetWithText(ChoiceChip, filter));
        expect(_readIt, findsNothing);
        expect(_row('old'), findsNothing);
        final retry = find.widgetWithText(FsButton, 'RETRY ENTRIES');
        expect(retry, findsOneWidget);

        journal.failEntryRead = false;
        await tapVisible(tester, retry);
        expect(_row('old'), findsOneWidget);
        expect(retry, findsNothing);
        expect(find.byType(JournalEntryPage), findsNothing);
      });
    }

    testWidgets('a second anniversary cannot expose the first deleted row', (
      tester,
    ) async {
      final journal = _LaggingRead();
      final store = testStore(journal: journal);
      final clock = TestClock();
      await _seedAnniversary(store);
      await _seed(
        tester,
        store,
        'next',
        'A different private entry.',
        at: DateTime(2026, 10, 11, 9),
      );
      await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Walk');
      final watch = Completer<void>();
      addTearDown(watch.complete);
      journal.watchGate = watch.future;
      await journal.apply(_changeAnniversary(store, delete: true));
      await tapVisible(tester, _readIt);
      expect(_row('old'), findsNothing);

      clock.time = DateTime(2026, 11, 11, 8);
      ProviderScope.containerOf(
        tester.element(find.byType(JournalPage)),
      ).read(todayDateProvider.notifier).refresh();
      await tester.pumpAndSettle();
      journal.failEntryRead = true;
      await tapVisible(tester, _readIt);
      expect(_row('old'), findsNothing);
      expect(_row('next'), findsNothing);

      journal.failEntryRead = false;
      await tapVisible(tester, _readIt);
      expect(_typed(tester), 'A different private entry.');
      await openTab(tester, 'Today');
      await openTab(tester, 'Walk');
      expect(find.text('Private old words.'), findsNothing);
    });

    testWidgets('failed read hides a deletion already committed before tap', (
      tester,
    ) async {
      final journal = _LaggingRead();
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      final gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      journal.watchGate = gate.future;
      await journal.apply(_changeAnniversary(store, delete: true));
      journal.failEntryRead = true;
      await tapVisible(tester, _readIt);
      expect(find.text('Private old words.'), findsNothing);
      expect(find.byType(JournalEntryPage), findsNothing);
    });

    for (final recovery in ['retry', 'generation', 'return', 'delivery']) {
      testWidgets(
        'unrelated write and failed verification recover on $recovery',
        (tester) async {
          final journal = _LaggingRead();
          final store = testStore(journal: journal);
          await _seedAnniversary(store);
          await pumpApp(tester, store: store);
          await openTab(tester, 'Walk');
          final watch = Completer<void>();
          final entry = Completer<void>();
          addTearDown(() {
            if (!watch.isCompleted) watch.complete();
            if (!entry.isCompleted) entry.complete();
          });
          journal.watchGate = watch.future;
          journal.entryGate = entry.future;
          await tapVisible(tester, _readIt);
          await _seed(
            tester,
            store,
            'other',
            'Another entry.',
            at: referenceTime,
          );
          journal.failEntryRead = true;
          entry.complete();
          await tester.pumpAndSettle();
          expect(find.text('Private old words.'), findsNothing);
          journal.failEntryRead = false;
          journal.entryGate = null;
          if (recovery == 'retry') {
            await tapVisible(tester, _readIt);
            expect(find.byType(JournalEntryPage), findsOneWidget);
            await openTab(tester, 'Today');
            await openTab(tester, 'Walk');
          } else if (recovery == 'generation') {
            await _seed(
              tester,
              store,
              'another',
              'Another unrelated entry.',
              at: referenceTime,
            );
          } else if (recovery == 'delivery') {
            journal.watchGate = null;
            watch.complete();
          } else {
            await openTab(tester, 'Today');
            await openTab(tester, 'Walk');
          }
          await tester.pumpAndSettle();
          expect(find.text('Private old words.'), findsOneWidget);
        },
      );
    }

    testWidgets('verification interrupted by a tab switch retries on return', (
      tester,
    ) async {
      final journal = _LaggingRead();
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      final watch = Completer<void>();
      final entry = Completer<void>();
      addTearDown(() {
        if (!watch.isCompleted) watch.complete();
        if (!entry.isCompleted) entry.complete();
      });
      journal.watchGate = watch.future;
      journal.failEntryRead = true;
      await tapVisible(tester, _readIt);
      expect(find.text('Private old words.'), findsNothing);
      journal.failEntryRead = false;
      journal.entryGate = entry.future;
      await _seed(
        tester,
        store,
        'other-return',
        'Another entry.',
        at: referenceTime,
      );
      await tester.pump();
      expect(journal.entryReads, 2);
      await openTab(tester, 'Today');
      entry.complete();
      await tester.pumpAndSettle();
      journal.entryGate = null;
      await openTab(tester, 'Walk');
      await tester.pumpAndSettle();
      expect(find.text('Private old words.'), findsOneWidget);
      expect(find.byType(JournalEntryPage), findsNothing);
    });

    testWidgets(
      'a held direct snapshot cannot expose an entry deleted while the watch is held',
      (tester) async {
        final journal = _LaggingRead();
        final store = testStore(journal: journal);
        await _seedAnniversary(store);
        await pumpApp(tester, store: store);
        await openTab(tester, 'Walk');
        final watch = Completer<void>();
        final entry = Completer<void>();
        final retry = Completer<void>();
        addTearDown(() {
          if (!retry.isCompleted) retry.complete();
          if (!watch.isCompleted) watch.complete();
          if (!entry.isCompleted) entry.complete();
        });
        journal.watchGate = watch.future;
        journal.entryGate = entry.future;
        await tapVisible(tester, _readIt);
        await journal.apply(_changeAnniversary(store, delete: true));
        journal.entryGate = retry.future;
        entry.complete();
        await tester.pumpAndSettle();
        expect(journal.entryReads, 2);
        expect(find.text('Private old words.'), findsNothing);
        expect(entryBox, findsNothing);
        expect(find.byType(JournalEntryPage), findsNothing);
        retry.complete();
        await tester.pumpAndSettle();
        expect(find.text('Private old words.'), findsNothing);
        expect(entryBox, findsNothing);
        expect(find.byType(JournalEntryPage), findsNothing);
      },
    );

    testWidgets('a failed held read hides a deleted stale entry', (
      tester,
    ) async {
      final journal = _HeldFailingRead();
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      final watch = Completer<void>();
      addTearDown(() {
        if (!watch.isCompleted) watch.complete();
        if (!journal.failureGate.isCompleted) journal.failureGate.complete();
      });
      journal.watchGate = watch.future;
      await tapVisible(tester, _readIt);
      await journal.apply(_changeAnniversary(store, delete: true));
      journal.failureGate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
      expect(find.text('Private old words.'), findsNothing);
      // No read answered, so the page cannot say what happened to it.
      expect(find.text(_changedText), findsNothing);
      expect(
        find.text('Could not open this entry. Try again.'),
        findsOneWidget,
      );
    });

    for (final second in ['succeeds', 'fails', 'is outrun', 'is left behind']) {
      testWidgets('an unrelated commit during Read it: the second read '
          '$second', (tester) async {
        const retryText = 'Could not open this entry. Try again.';
        final journal = _LaggingRead();
        final store = testStore(journal: journal);
        await _seedAnniversary(store);
        final opened = <String>[];
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(store),
              clockProvider.overrideWithValue(TestClock()),
            ],
            child: MaterialApp(
              theme: FsTheme.dark,
              home: Scaffold(
                body: JournalPage(
                  onBack: null,
                  onNewEntry: () {},
                  onOpenEntry: opened.add,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> commitUnrelated(String id) async {
          await journal.apply(
            JournalChange.save(
              id: 'save-$id',
              ownerId: store.ownerId,
              entryId: id,
              text: 'Another entry.',
              source: JournalSource.pen,
              at: referenceTime,
            ),
          );
          await tester.pumpAndSettle();
        }

        final firstGate = Completer<void>();
        final secondGate = Completer<void>();
        journal.entryGate = firstGate.future;
        tester.widget<FsButton>(_readIt).onPressed!();
        await tester.pumpAndSettle();
        await commitUnrelated('first');
        journal.entryGate = secondGate.future;
        journal.failEntryRead = second == 'fails';
        firstGate.complete();
        await tester.pumpAndSettle();
        expect(journal.entryReads, 2);
        if (second != 'fails') {
          expect(opened, isEmpty);
          expect(tester.widget<FsButton>(_readIt).onPressed, isNull);
        }
        if (second == 'is outrun') {
          await commitUnrelated('second');
        } else if (second == 'is left behind') {
          await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Answered'));
          await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Entries'));
        }
        secondGate.complete();
        await tester.pumpAndSettle();

        expect(find.text(_changedText), findsNothing);
        expect(opened, second == 'succeeds' ? <String>['old'] : isEmpty);
        expect(tester.widget<FsButton>(_readIt).onPressed, isNotNull);
        expect(
          find.text(retryText),
          second == 'fails' || second == 'is outrun'
              ? findsOneWidget
              : findsNothing,
        );
        expect(_row('old'), second == 'fails' ? findsNothing : findsOneWidget);
        // Two reads for the tap, and one to verify the row if outrun.
        expect(journal.entryReads, second == 'is outrun' ? 3 : 2);

        if (second == 'fails') {
          journal.failEntryRead = false;
          tester.widget<FsButton>(_readIt).onPressed!();
          await tester.pumpAndSettle();
          expect(opened, <String>['old']);
          expect(_row('old'), findsOneWidget);
          expect(find.text(retryText), findsNothing);
        }
      });
    }

    testWidgets('a delete during editor read cannot seed stale words', (
      tester,
    ) async {
      final journal = _HeldEditorRead();
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      final watch = Completer<void>();
      addTearDown(() {
        if (!watch.isCompleted) watch.complete();
        if (!journal.editorGate.isCompleted) journal.editorGate.complete();
      });
      journal.watchGate = watch.future;
      await tapVisible(tester, _readIt);
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(entryBox, findsNothing);
      await journal.apply(_changeAnniversary(store, delete: true));
      journal.editorGate.complete();
      await tester.pumpAndSettle();
      expect(entryBox, findsNothing);
      expect(find.text('Private old words.'), findsNothing);
    });

    for (final delete in [false, true]) {
      testWidgets('a committed write the list has not heard of does not open '
          'the editor (delete: $delete)', (tester) async {
        final journal = _LaggingRead();
        final store = testStore(journal: journal);
        await _seedAnniversary(store);
        await pumpApp(tester, store: store);
        await openTab(tester, 'Walk');
        final gate = Completer<void>();
        addTearDown(gate.complete);
        journal.watchGate = gate.future;
        await journal.apply(_changeAnniversary(store, delete: delete));

        await tapVisible(tester, _readIt);

        expect(journal.entryReads, 1);
        expect(find.byType(JournalEntryPage), findsNothing);
        expect(find.text(_changedText), findsOneWidget);
      });
    }

    testWidgets('a refused read says so and can be tried again', (
      tester,
    ) async {
      final journal = _LaggingRead()..failEntryRead = true;
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');

      await tapVisible(tester, _readIt);
      expect(find.byType(JournalEntryPage), findsNothing);
      expect(
        find.text('Could not open this entry. Try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('refused'), findsNothing);

      journal.failEntryRead = false;
      await tapVisible(tester, _readIt);
      expect(_typed(tester), 'Private old words.');
    });

    testWidgets('an earlier read cannot take over after a round trip', (
      tester,
    ) async {
      final journal = _LaggingRead();
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      final gate = Completer<void>();
      journal.entryGate = gate.future;
      await tapVisible(tester, _readIt);
      await openTab(tester, 'Today');
      await openTab(tester, 'Walk');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
      expect(tester.widget<FsButton>(_readIt).onPressed, isNotNull);
    });

    testWidgets('a retry notice retires when the anniversary changes', (
      tester,
    ) async {
      final journal = _LaggingRead()..failEntryRead = true;
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      await tapVisible(tester, _readIt);
      const message = 'Could not open this entry. Try again.';
      expect(find.text(message), findsOneWidget);
      await journal.apply(_changeAnniversary(store, delete: false));
      await tester.pumpAndSettle();
      expect(_readIt, findsOneWidget);
      expect(find.text(message), findsNothing);
    });

    testWidgets('a held read cannot open after he goes to another tab', (
      tester,
    ) async {
      final journal = _LaggingRead();
      final store = testStore(journal: journal);
      await _seedAnniversary(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      final gate = Completer<void>();
      journal.entryGate = gate.future;
      await tapVisible(tester, _readIt);
      await openTab(tester, 'Today');
      gate.complete();
      await tester.pumpAndSettle();
      await openTab(tester, 'Walk');
      expect(find.byType(JournalEntryPage), findsNothing);
    });

    for (final change in [
      'nothing',
      'day',
      'filter',
      'view',
      'store',
      'edit',
      'delete',
    ]) {
      testWidgets('one held read, then $change', (tester) async {
        final journal = _LaggingRead();
        final store = testStore(journal: journal);
        final replacement = testStore();
        await _seedAnniversary(store);
        await _seedAnniversary(replacement);
        await store.journal.apply(
          JournalChange.save(
            id: 'plain',
            ownerId: store.ownerId,
            entryId: 'plain',
            text: 'Untagged.',
            source: JournalSource.pen,
            at: referenceTime,
          ),
        );
        final clock = TestClock();
        final opened = <String>[];
        Widget page(LocalStore source) => ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(source),
            clockProvider.overrideWithValue(clock),
          ],
          child: MaterialApp(
            theme: FsTheme.dark,
            home: Scaffold(
              body: JournalPage(
                onBack: null,
                onNewEntry: () {},
                onOpenEntry: opened.add,
              ),
            ),
          ),
        );
        await tester.pumpWidget(page(store));
        await tester.pumpAndSettle();
        final gate = Completer<void>();
        journal.entryGate = gate.future;
        final read = tester.widget<FsButton>(_readIt).onPressed!;
        read();
        read();
        expect(journal.entryReads, 1);
        await tester.pump();
        expect(tester.widget<FsButton>(_readIt).onPressed, isNull);

        switch (change) {
          case 'day':
            clock.time = DateTime(2026, 11, 11, 8);
          case 'filter':
            await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Family'));
          case 'view':
            await tapVisible(
              tester,
              find.widgetWithText(ChoiceChip, 'Answered'),
            );
          case 'store':
            await tester.pumpWidget(page(replacement));
          case 'edit':
            await journal.apply(_changeAnniversary(store, delete: false));
          case 'delete':
            await journal.apply(_changeAnniversary(store, delete: true));
        }
        await tester.pumpAndSettle();
        gate.complete();
        await tester.pumpAndSettle();
        expect(opened, change == 'nothing' ? <String>['old'] : isEmpty);

        if (change != 'nothing') {
          read();
          await tester.pumpAndSettle();
          // A callback from the earlier display does not even read again,
          // except where the same display is on screen once more.
          if (change != 'filter' && change != 'view') {
            expect(journal.entryReads, 1);
            expect(opened, isEmpty);
          }
        }
      });
    }
  });

  for (final scale in <double>[1.3, 2.0]) {
    testWidgets(
      'nothing overflows at $scale times the text size on a small phone',
      (tester) async {
        final store = testStore();
        await _seed(
          tester,
          store,
          'j1',
          'A long enough entry to wrap over several lines on a small phone.',
          at: DateTime(2026, 11, 9, 21),
          source: JournalSource.devotional,
          prompt: 'What possession has too much of your heart?',
        );
        await pumpApp(
          tester,
          store: store,
          textScale: scale,
          size: const Size(320, 568),
        );
        await openJournal(tester);
        expect(tester.takeException(), isNull);
        await tapVisible(tester, _row('j1'));
        await tapVisible(tester, entryDelete);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
