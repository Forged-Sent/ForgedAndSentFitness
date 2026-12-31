import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/core/local_date.dart';

import '../../support/fs_test_support.dart';

class _ControlledJournal extends TestJournalRepository {
  final events = StreamController<List<JournalEntry>>.broadcast();

  @override
  Stream<List<JournalEntry>> watchEntries(String ownerId) => events.stream;
}

class _VolatileJournal extends TestJournalRepository {
  @override
  bool get durable => false;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('web review retains the warning about unsaved entries', (
    tester,
  ) async {
    await pumpApp(tester, store: testStore(journal: _VolatileJournal()));
    await openJournal(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-journal-review-text')),
    );
    expect(find.text('Nothing you write here is saved.'), findsOneWidget);
  });

  testWidgets(
    'system back closes review and preserves the selected tab on both routes',
    (tester) async {
      await pumpApp(tester);
      await openJournal(tester);
      await tapVisible(tester, find.text('Answered'));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('fs-journal-review-text')),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Private journal review'), findsNothing);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Answered'))
            .selected,
        isTrue,
      );
      await openTab(tester, 'Walk');
      await tapVisible(
        tester,
        find.byKey(const ValueKey('fs-journal-review-text')),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Private journal review'), findsNothing);
      expect(
        find.byKey(const ValueKey('fs-journal-review-text')),
        findsOneWidget,
      );
    },
  );

  testWidgets('long text is visible at large text size', (tester) async {
    final store = testStore();
    final words = 'A long synthetic entry. ' * 100;
    await store.journal.apply(
      JournalChange.save(
        id: 'large-change',
        ownerId: store.ownerId,
        entryId: 'large-entry',
        text: words,
        source: JournalSource.pen,
        at: DateTime.utc(2026),
      ),
    );
    await pumpApp(tester, store: store, textScale: 2.0);
    await openJournal(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-journal-review-text')),
    );
    expect(find.text(words.trim()), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large history builds visible rows lazily', (tester) async {
    final journal = _ControlledJournal();
    final store = testStore(journal: journal);
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(store)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: JournalPage(
              onBack: null,
              onNewEntry: () {},
              onOpenEntry: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-journal-review-text')),
    );
    journal.events.add([
      for (var i = 0; i < 500; i++)
        JournalEntry(
          id: '$i',
          ownerId: store.ownerId,
          day: const LocalDate(2026, 1, 1),
          createdAtUtc: DateTime.utc(2026).add(Duration(seconds: i)),
          utcOffset: Duration.zero,
          text: 'Synthetic entry $i',
          source: JournalSource.pen,
          prompt: '',
          revision: 1,
        ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Synthetic entry 0'), findsOneWidget);
    expect(find.text('Synthetic entry 499'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await journal.events.close();
  });

  testWidgets(
    'review filters foreign records and hides old values on failure and retry',
    (tester) async {
      final journal = _ControlledJournal();
      final store = testStore(journal: journal);
      final container = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: JournalPage(
                onBack: null,
                onNewEntry: () {},
                onOpenEntry: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tapVisible(
        tester,
        find.byKey(const ValueKey('fs-journal-review-text')),
      );
      JournalEntry entry(String owner, String text) => JournalEntry(
        id: owner,
        ownerId: owner,
        day: const LocalDate(2026, 1, 1),
        createdAtUtc: DateTime.utc(2026),
        utcOffset: Duration.zero,
        text: text,
        source: JournalSource.pen,
        prompt: '',
        revision: 1,
      );
      journal.events.add([
        entry(store.ownerId, 'Owned text'),
        entry('other', 'Foreign text'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Owned text'), findsOneWidget);
      expect(find.text('Foreign text'), findsNothing);
      journal.events.add([
        JournalEntry(
          id: 'offset',
          ownerId: store.ownerId,
          day: const LocalDate(2025, 12, 31),
          createdAtUtc: DateTime.utc(2026, 1, 1, 2, 30),
          utcOffset: const Duration(hours: -7),
          text: 'Offset text',
          source: JournalSource.pen,
          prompt: '',
          revision: 1,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Wed, Dec 31, 2025 · 7:30 PM'), findsOneWidget);
      journal.events.addError(StateError('synthetic'));
      await tester.pumpAndSettle();
      expect(find.text('Offset text'), findsNothing);
      expect(find.text('Could not load journal text.'), findsOneWidget);
      await tapVisible(tester, find.text('TRY AGAIN'));
      expect(find.text('Owned text'), findsNothing);
      expect(find.text('Loading journal text…'), findsOneWidget);
      journal.events.add([entry(store.ownerId, 'New text')]);
      await tester.pumpAndSettle();
      expect(find.text('New text'), findsOneWidget);
      expect(find.text('Owned text'), findsNothing);
      final closing = journal.events.close();
      await tester.pumpAndSettle();
      expect(find.text('New text'), findsNothing);
      expect(find.text('Could not load journal text.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await tester.pump();
      await closing;
    },
  );

  testWidgets('switching stores with the same owner closes and clears review', (
    tester,
  ) async {
    final first = testStore();
    final second = testStore();
    await first.journal.apply(
      JournalChange.save(
        id: 'change',
        ownerId: first.ownerId,
        entryId: 'entry',
        text: 'Private first store',
        source: JournalSource.pen,
        at: DateTime.utc(2026),
      ),
    );
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(first)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: JournalPage(
              onBack: null,
              onNewEntry: () {},
              onOpenEntry: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final open = find.byKey(const ValueKey('fs-journal-review-text'));
    final oldOpen = tester.widget<FsButton>(open).onPressed!;
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-journal-review-text')),
    );
    expect(find.text('Private first store'), findsOneWidget);
    final close = find.widgetWithText(FsButton, 'CLOSE');
    final oldClose = tester.widget<FsButton>(close).onPressed!;
    container.updateOverrides([localStoreProvider.overrideWithValue(second)]);
    await tester.pumpAndSettle();
    expect(find.text('Private first store'), findsNothing);
    final heading = find.text('Private journal review');
    expect(heading, findsNothing);
    oldOpen();
    await tester.pumpAndSettle();
    final openedByOldControl = heading.evaluate().isNotEmpty;
    if (openedByOldControl) await tapVisible(tester, close);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-journal-review-text')),
    );
    expect(find.text('Private first store'), findsNothing);
    expect(find.text('No saved entries yet.'), findsOneWidget);
    oldClose();
    await tester.pumpAndSettle();
    expect(
      (openedByOldControl, closedByOldControl: heading.evaluate().isEmpty),
      (false, closedByOldControl: false),
    );
    await tapVisible(tester, close);
    expect(heading, findsNothing);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  testWidgets('reviews all saved entries in order and follows deletes', (
    tester,
  ) async {
    final store = testStore();
    Future<void> save(
      String id,
      DateTime at,
      String words, {
      String prompt = '',
      Set<JournalTag> tags = const {},
    }) async {
      await store.journal.apply(
        JournalChange.save(
          id: 'save-$id',
          ownerId: store.ownerId,
          entryId: id,
          text: words,
          source: JournalSource.pen,
          at: at,
          prompt: prompt,
          tags: tags,
        ),
      );
    }

    await save(
      'one',
      DateTime.utc(2026, 1, 2, 7, 30),
      'First\r\nSecond\u2028Third',
      prompt: 'A question',
      tags: {JournalTag.prayer},
    );
    await save('two', DateTime.utc(2026, 1, 3, 9), 'Later entry');
    await pumpApp(tester, store: store);
    await openJournal(tester);
    await tapVisible(tester, find.text('Answered'));
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-journal-review-text')),
    );
    expect(find.text('Private journal review'), findsOneWidget);
    expect(
      find.text(
        'This is a private on-device review. A text file would be unprotected.',
      ),
      findsOneWidget,
    );
    expect(find.text('First\r\nSecond\u2028Third'), findsOneWidget);
    expect(find.text('A question'), findsOneWidget);
    expect(find.text('Tags: Prayer'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('First\r\nSecond\u2028Third')).dy,
      lessThan(tester.getTopLeft(find.text('Later entry')).dy),
    );
    await tester.runAsync(
      () => store.journal.apply(
        JournalChange.delete(
          id: 'delete-one',
          ownerId: store.ownerId,
          entryId: 'one',
          at: DateTime.utc(2026, 1, 4),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('First\r\nSecond\u2028Third'), findsNothing);
    expect(find.text('Later entry'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('CLOSE'),
      200,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('fs-journal-text-review')),
        matching: find.byType(Scrollable),
      ),
    );
    await tapVisible(tester, find.text('CLOSE'));
    expect(
      find.byKey(const ValueKey('fs-journal-review-text')),
      findsOneWidget,
    );
  });
}
