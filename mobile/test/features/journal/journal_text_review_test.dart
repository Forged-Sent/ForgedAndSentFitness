import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';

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

class _HeldPrayerJournal extends TestJournalRepository {
  Completer<void>? gateEntry;
  int reads = 0;

  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    reads++;
    final gate = gateEntry;
    final snapshot = await super.entry(ownerId, entryId);
    await gate?.future;
    return snapshot;
  }
}

void main() {
  setUpAll(loadAppFonts);

  Finder editReviewEntry(String id) =>
      find.byKey(ValueKey<String>('fs-review-edit-$id'));

  final openReview = find.byKey(const ValueKey('fs-journal-review-text'));
  final chooseMonth = find.byKey(const ValueKey('fs-choose-review-month'));

  Future<void> saveFixture(
    LocalStore store,
    String id,
    DateTime at,
    String text,
    Set<JournalTag> tags,
  ) async {
    await store.journal.apply(
      JournalChange.save(
        id: 'fixture-$id',
        ownerId: store.ownerId,
        entryId: id,
        text: text,
        source: JournalSource.pen,
        at: at,
        tags: tags,
      ),
    );
  }

  group('journal review boundary', () {
    final prayer = find.widgetWithText(FsButton, 'OPEN PRAYER');
    final close = find.widgetWithText(FsButton, 'CLOSE');
    final heading = find.text('Private journal review');
    const text = 'Synthetic prayer.';

    Future<_HeldPrayerJournal> movePrayer(WidgetTester tester) async {
      final journal = _HeldPrayerJournal();
      final store = testStore(journal: journal);
      await saveFixture(store, 'prayer', DateTime(2025, 11, 10, 12), text, {
        JournalTag.prayer,
      });
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      await tapVisible(tester, find.text('MARK ANSWERED'));
      expect(prayer, findsOneWidget);
      return journal;
    }

    for (final exitFirst in [false, true]) {
      final when = exitFirst ? 'after closing review' : 'during review';
      testWidgets('a held Open prayer cannot navigate $when', (tester) async {
        final journal = await movePrayer(tester);
        final gate = journal.gateEntry = Completer<void>();
        await tapVisible(tester, prayer);
        expect(journal.reads, 1);
        await tapVisible(tester, openReview);
        if (exitFirst) await tapVisible(tester, close);
        gate.complete();
        await tester.pumpAndSettle();
        expect(entryBox, findsNothing);
        if (!exitFirst) {
          expect(heading, findsOneWidget);
          await tapVisible(tester, close);
        }
        expect(find.text('UNDO'), findsOneWidget);
        await tapVisible(tester, prayer);
        expect(tester.widget<TextField>(entryBox).controller!.text, text);
      });
    }

    testWidgets('a prayer read cannot resume when its list is revisited', (
      tester,
    ) async {
      final journal = await movePrayer(tester);
      final gate = journal.gateEntry = Completer<void>();
      await tapVisible(tester, prayer);
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Answered'));
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Entries'));
      gate.complete();
      await tester.pumpAndSettle();
      expect(entryBox, findsNothing);
      await tapVisible(tester, prayer);
      expect(tester.widget<TextField>(entryBox).controller!.text, text);
    });

    for (final change in ['review', 'a newer prayer update']) {
      testWidgets(
        'an old read cannot release a new Open prayer request after $change',
        (tester) async {
          final journal = await movePrayer(tester);
          final first = journal.gateEntry = Completer<void>();
          await tapVisible(tester, prayer);
          if (change == 'review') {
            await tapVisible(tester, openReview);
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          } else {
            await tapVisible(tester, find.text('REOPEN'));
          }
          expect(tester.widget<FsButton>(prayer).onPressed, isNotNull);
          final second = journal.gateEntry = Completer<void>();
          await tapVisible(tester, prayer);
          expect(journal.reads, 2);
          first.complete();
          await tester.pumpAndSettle();
          expect(entryBox, findsNothing);
          expect(tester.widget<FsButton>(prayer).onPressed, isNull);
          second.complete();
          await tester.pumpAndSettle();
          expect(tester.widget<TextField>(entryBox).controller!.text, text);
        },
      );
    }

    testWidgets(
      'list controls retire on review and cannot revive after Close',
      (tester) async {
        final journal = await movePrayer(tester);
        final oldPrayer = tester.widget<FsButton>(prayer).onPressed!;
        final oldReview = tester.widget<FsButton>(openReview).onPressed!;
        final oldRead = tester
            .widget<FsButton>(
              find.byKey(const ValueKey('fs-journal-on-this-day-read')),
            )
            .onPressed!;
        final oldRow = tester
            .widget<InkWell>(
              find.byKey(const ValueKey('fs-journal-entry-prayer')),
            )
            .onTap!;
        final oldNew = tester
            .widget<FsButton>(find.byKey(const ValueKey('fs-journal-new')))
            .onPressed!;
        final oldUndo = tester
            .widget<FsButton>(find.widgetWithText(FsButton, 'UNDO'))
            .onPressed!;
        final oldReopen = tester
            .widget<FsButton>(find.widgetWithText(FsButton, 'REOPEN'))
            .onPressed!;
        final writes = journal.attempts;
        Future<void> tryOldActions() async {
          oldPrayer();
          oldRead();
          oldRow();
          oldNew();
          oldUndo();
          oldReopen();
          await tester.pumpAndSettle();
          expect(journal.reads, 0);
          expect(journal.attempts, writes);
          expect(entryBox, findsNothing);
        }

        oldReview();
        await tryOldActions();
        expect(heading, findsOneWidget);
        await tryOldActions();
        final oldClose = tester.widget<FsButton>(close).onPressed!;
        await tapVisible(tester, close);
        await tryOldActions();
        oldReview();
        await tester.pumpAndSettle();
        expect(heading, findsNothing);
        await tapVisible(tester, openReview);
        oldClose();
        await tester.pumpAndSettle();
        expect(heading, findsOneWidget);
        await tapVisible(tester, close);
        await tapVisible(tester, find.text('UNDO'));
        expect(find.text('MARK ANSWERED'), findsOneWidget);
      },
    );
  });

  testWidgets('edit from a month returns to the same place on Walk', (
    tester,
  ) async {
    final store = testStore();
    for (final (id, day, words) in [
      ('january', DateTime.utc(2025, 1, 3, 12), 'An earlier entry.'),
      ('older', DateTime.utc(2025, 2, 3, 12), 'The first February entry.'),
      ('correct', DateTime.utc(2025, 2, 4, 12), 'An entry with a mistake.'),
      ('newer', DateTime.utc(2025, 3, 3, 12), 'A later entry.'),
    ]) {
      await store.journal.apply(
        JournalChange.save(
          id: 'save-$id',
          ownerId: store.ownerId,
          entryId: id,
          text: words,
          source: JournalSource.pen,
          at: day,
          tags: {JournalTag.prayer},
        ),
      );
    }
    await pumpApp(tester, store: store);
    await openTab(tester, 'Walk');
    await tapVisible(tester, find.text('Answered'));
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-journal-review-text')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('fs-choose-review-month')),
    );
    await tapVisible(tester, find.text('February 2025'));
    expect(
      find.text('The first February entry.').hitTestable(),
      findsOneWidget,
    );
    final action = editReviewEntry('correct');
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    final readingPosition = tester.getTopLeft(action).dy;
    final date = find.text('Tue, Feb 4, 2025 · 12:00 PM');
    expect(tester.getCenter(action).dy, closeTo(tester.getCenter(date).dy, 1));
    expect(
      tester.getTopLeft(action).dx,
      greaterThan(tester.getTopRight(date).dx),
    );
    expect(
      tester.getSemantics(action).label,
      'Edit entry from Tue, Feb 4, 2025 · 12:00 PM',
    );
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'An entry with a mistake.',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(action).dy, closeTo(readingPosition, 1));
    await tester.tap(action);
    await tester.pumpAndSettle();
    await typeInto(tester, entryBox, 'The corrected entry.');
    await tapVisible(tester, entrySave);
    expect(find.text('The corrected entry.').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(action).dy, closeTo(readingPosition, 1));
    final saved = await store.journal.entry(store.ownerId, 'correct');
    expect(saved!.text, 'The corrected entry.');
    expect(saved.tags, {JournalTag.prayer});
    expect(saved.day, const LocalDate(2025, 2, 4));
    final anchorAction = editReviewEntry('older');
    await tapVisible(tester, anchorAction);
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'The first February entry.',
    );
    await tapVisible(tester, entryDelete);
    await tapVisible(tester, entryDelete);
    expect(await store.journal.entry(store.ownerId, 'older'), isNull);
    expect(anchorAction, findsNothing);
    expect(find.text('The corrected entry.').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Back to start'), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Close journal review'));
    expect(find.text('Private journal review'), findsNothing);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Answered'))
          .selected,
      isTrue,
    );
  });

  testWidgets(
    'review includes all entries and returns to the Walk tag filter',
    (tester) async {
      final store = testStore();
      await saveFixture(
        store,
        'memory',
        DateTime(2025, 11, 10, 12),
        'Synthetic anniversary entry.',
        {JournalTag.work},
      );
      await saveFixture(
        store,
        'family',
        DateTime(2026, 2, 3, 12),
        'Synthetic family entry.',
        {JournalTag.family},
      );
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      final read = find.byKey(const ValueKey('fs-journal-on-this-day-read'));
      final oldRead = tester.widget<FsButton>(read).onPressed!;
      final filter = find.widgetWithText(ChoiceChip, 'Family');
      await tapVisible(tester, filter);
      expect(read, findsNothing);
      oldRead();
      await tester.pumpAndSettle();
      expect(entryBox, findsNothing);
      expect(find.text('Synthetic anniversary entry.'), findsNothing);

      await tapVisible(tester, openReview);
      await tapVisible(tester, chooseMonth);
      await tapVisible(tester, find.text('November 2025'));
      await tapVisible(tester, editReviewEntry('memory'));
      await typeInto(
        tester,
        entryBox,
        'Corrected synthetic anniversary entry.',
      );
      await tapVisible(tester, entrySave);
      expect(
        find.text('Corrected synthetic anniversary entry.').hitTestable(),
        findsOneWidget,
      );
      await tapVisible(tester, find.byTooltip('Close journal review'));
      expect(tester.widget<ChoiceChip>(filter).selected, isTrue);
      expect(read, findsNothing);
      expect(find.text('Corrected synthetic anniversary entry.'), findsNothing);
      expect(find.text('Synthetic family entry.'), findsOneWidget);

      await tapVisible(tester, find.bySemanticsLabel('Clear tag filter'));
      await tapVisible(tester, read);
      expect(
        tester.widget<TextField>(entryBox).controller!.text,
        'Corrected synthetic anniversary entry.',
      );
    },
  );

  testWidgets(
    'replacing the store while editing from review clears both views',
    (tester) async {
      final first = testStore();
      final second = LocalStore.inMemory(ownerId: 'second-owner');
      await saveFixture(
        first,
        'same-id',
        DateTime(2025, 1, 3, 12),
        'Old owner private entry.',
        {JournalTag.family},
      );
      await saveFixture(
        first,
        'later',
        DateTime(2025, 2, 3, 12),
        'Old owner later entry.',
        {},
      );
      await saveFixture(
        second,
        'same-id',
        DateTime(2025, 1, 3, 12),
        'Current owner private entry.',
        {},
      );
      await pumpApp(tester, store: first);
      await openTab(tester, 'Walk');
      final filter = find.widgetWithText(ChoiceChip, 'Family');
      await tapVisible(tester, filter);
      await tapVisible(tester, openReview);
      await tapVisible(tester, chooseMonth);
      await tapVisible(tester, find.text('January 2025'));
      await tapVisible(tester, editReviewEntry('same-id'));
      await typeInto(tester, entryBox, 'Unsaved old owner draft.');

      await pumpApp(tester, store: second);
      expect(entryBox, findsNothing);
      expect(
        find.text('Your journal changed. Go back to open it again.'),
        findsOneWidget,
      );
      expect(
        find.text('Old owner private entry.', skipOffstage: false),
        findsNothing,
      );
      expect(
        find.text('Unsaved old owner draft.', skipOffstage: false),
        findsNothing,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Private journal review'), findsNothing);
      expect(filter, findsNothing);
      expect(find.text('Current owner private entry.'), findsOneWidget);
      await tapVisible(tester, openReview);
      expect(find.text('Current owner private entry.'), findsOneWidget);
      expect(chooseMonth, findsNothing);
      expect(
        find.text('Old owner later entry.', skipOffstage: false),
        findsNothing,
      );
    },
  );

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

  group('Go to month in private text review', () {
    final choose = find.byKey(const ValueKey('fs-choose-review-month'));
    final backToStart = find.byKey(const ValueKey('fs-review-start'));
    late _ControlledJournal journal;
    late LocalStore store;
    late ProviderContainer container;
    late List<String> openedEntries;
    Future<void> startReview(WidgetTester tester) async {
      journal = _ControlledJournal();
      store = testStore(journal: journal);
      openedEntries = [];
      container = ProviderContainer(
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
                onOpenEntry: openedEntries.add,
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
    }

    Future<void> endReview(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await journal.events.close();
    }

    JournalEntry sample(int n, {String? owner, LocalDate? day}) => JournalEntry(
      id: 'row-$n',
      ownerId: owner ?? store.ownerId,
      day: day ?? LocalDate(2025, 1 + n ~/ 100, 1),
      createdAtUtc: DateTime.utc(
        2025,
        1 + n ~/ 100,
        1,
      ).add(Duration(seconds: n)),
      utcOffset: Duration.zero,
      text: 'Example number $n',
      source: JournalSource.pen,
      prompt: '',
      revision: 1,
    );

    testWidgets(
      'review actions expire on picker, deletion, read error and store change',
      (tester) async {
        await startReview(tester);
        journal.events.add([
          sample(0),
          sample(100),
          sample(200, owner: 'other'),
        ]);
        await tester.pumpAndSettle();
        expect(editReviewEntry('row-200'), findsNothing);
        final oldAction = tester
            .widget<FsButton>(editReviewEntry('row-0'))
            .onPressed!;
        await tapVisible(tester, choose);
        oldAction();
        expect(openedEntries, isEmpty);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        oldAction();
        expect(openedEntries, ['row-0']);
        openedEntries.clear();
        journal.events.add([sample(100)]);
        await tester.idle();
        oldAction();
        expect(openedEntries, isEmpty);
        await tester.pumpAndSettle();
        journal.events.add([sample(100), sample(200)]);
        await tester.pumpAndSettle();
        await tapVisible(tester, choose);
        await tapVisible(tester, find.text('February 2025'));
        final secondAction = tester
            .widget<FsButton>(editReviewEntry('row-100'))
            .onPressed!;
        secondAction();
        expect(openedEntries, ['row-100']);
        openedEntries.clear();
        journal.events.addError(StateError('Read interrupted'));
        await tester.idle();
        secondAction();
        expect(openedEntries, isEmpty);
        await tester.pumpAndSettle();
        expect(editReviewEntry('row-100'), findsNothing);
        expect(backToStart, findsNothing);
        await tapVisible(tester, find.text('TRY AGAIN'));
        journal.events.add([sample(100)]);
        await tester.pumpAndSettle();
        secondAction();
        expect(openedEntries, isEmpty);
        final currentAction = tester
            .widget<FsButton>(editReviewEntry('row-100'))
            .onPressed!;
        container.updateOverrides([
          localStoreProvider.overrideWithValue(testStore()),
        ]);
        currentAction();
        expect(openedEntries, isEmpty);
        await tester.pumpAndSettle();
        expect(editReviewEntry('row-100'), findsNothing);
        await endReview(tester);
      },
    );

    testWidgets(
      'keyboard stays in the month picker and returns to the opener',
      (tester) async {
        await startReview(tester);
        journal.events.add([sample(0), sample(100), sample(200)]);
        await tester.pumpAndSettle();
        final opener = Focus.of(
          tester.element(
            find.descendant(of: choose, matching: find.byType(Text)).first,
          ),
        );
        opener.requestFocus();
        await tester.pumpAndSettle();
        expect(opener.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        final cancel = find.byKey(const ValueKey('fs-review-month-cancel'));
        expect(cancel, findsOneWidget);
        expect(opener.canRequestFocus, isFalse);
        final cancelFocus = Focus.of(
          tester.element(
            find.descendant(of: cancel, matching: find.byType(Text)).first,
          ),
        );
        expect(cancelFocus.hasPrimaryFocus, isTrue);
        for (var i = 0; i < 5; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(opener.hasFocus, isFalse);
          expect(
            FocusManager.instance.primaryFocus?.nearestScope,
            same(cancelFocus.nearestScope),
          );
        }
        cancelFocus.requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(choose, findsOneWidget);
        expect(opener.hasPrimaryFocus, isTrue);
        await endReview(tester);
      },
    );
    testWidgets('a newer month arriving does not move keyboard focus off May', (
      tester,
    ) async {
      await startReview(tester);
      final items = [for (var i = 0; i < 500; i++) sample(i)];
      journal.events.add(items);
      await tester.pumpAndSettle();
      await tapVisible(tester, choose);
      final may = Focus.of(tester.element(find.text('May 2025')));
      may.requestFocus();
      await tester.pumpAndSettle();
      expect(may.hasPrimaryFocus, isTrue);
      journal.events.add([...items, sample(500)]);
      await tester.pumpAndSettle();
      expect(find.text('June 2025'), findsOneWidget);
      expect(
        Focus.of(tester.element(find.text('May 2025'))).hasPrimaryFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Example number 400').hitTestable(), findsOneWidget);
      expect(find.text('Example number 500'), findsNothing);
      await endReview(tester);
    });
    testWidgets('jump in a long journal retains its earlier and later rows', (
      tester,
    ) async {
      await startReview(tester);
      final items = [for (var i = 499; i >= 0; i--) sample(i)];
      journal.events.add(items);
      await tester.pumpAndSettle();
      expect(find.text('Example number 0'), findsOneWidget);
      expect(find.text('Example number 300'), findsNothing);
      expect(choose, findsOneWidget);
      await tapVisible(tester, choose);
      expect(find.text('April 2025'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('May 2025')).dy,
        lessThan(tester.getTopLeft(find.text('January 2025')).dy),
      );
      await tapVisible(tester, find.text('April 2025'));
      expect(find.text('Example number 300').hitTestable(), findsOneWidget);
      expect(find.text('Example number 301'), findsOneWidget);
      expect(find.text('Example number 0'), findsNothing);
      await tester.drag(find.text('Example number 301'), const Offset(0, 180));
      await tester.pumpAndSettle();
      expect(find.text('Example number 299'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Example number 299')).dy,
        lessThan(tester.getTopLeft(find.text('Example number 300')).dy),
      );
      await tapVisible(tester, backToStart);
      expect(find.text('Private journal review'), findsOneWidget);
      expect(find.text('Example number 0'), findsOneWidget);
      await endReview(tester);
    });

    testWidgets(
      'only current owner months appear and a lost read clears the picker',
      (tester) async {
        await startReview(tester);
        journal.events.add([
          sample(0),
          sample(100),
          sample(200, owner: 'other'),
        ]);
        await tester.pumpAndSettle();
        expect(choose, findsOneWidget);
        await tapVisible(tester, choose);
        expect(find.text('February 2025'), findsOneWidget);
        expect(find.text('March 2025'), findsNothing);
        journal.events.addError(StateError('Read interrupted'));
        await tester.pumpAndSettle();
        expect(find.text('February 2025', skipOffstage: false), findsNothing);
        expect(
          find.text('Example number 0', skipOffstage: false),
          findsNothing,
        );
        expect(find.text('Could not load journal text.'), findsOneWidget);
        await endReview(tester);
      },
    );

    testWidgets(
      'picker closes on cancel, uses recorded days, and drops a deleted anchor',
      (tester) async {
        await startReview(tester);
        final items = [
          for (var i = 0; i < 160; i++) sample(i),
          sample(160, day: const LocalDate(2025, 3, 1)),
        ];
        journal.events.add(items);
        await tester.pumpAndSettle();
        expect(choose, findsOneWidget);
        await tapVisible(tester, choose);
        await tapVisible(
          tester,
          find.byKey(const ValueKey('fs-review-month-cancel')),
        );
        expect(find.text('Example number 0'), findsOneWidget);
        await tapVisible(tester, choose);
        await tapVisible(tester, find.text('March 2025'));
        expect(find.text('Example number 160').hitTestable(), findsOneWidget);
        journal.events.add(items.take(160).toList());
        await tester.pumpAndSettle();
        expect(
          find.text('Example number 160', skipOffstage: false),
          findsNothing,
        );
        expect(find.text('Example number 0'), findsOneWidget);
        await tapVisible(tester, choose);
        container.updateOverrides([
          localStoreProvider.overrideWithValue(testStore()),
        ]);
        await tester.pumpAndSettle();
        expect(find.text('January 2025', skipOffstage: false), findsNothing);
        expect(choose, findsNothing);
        expect(
          find.byKey(const ValueKey('fs-journal-review-text')),
          findsOneWidget,
        );
        await endReview(tester);
      },
    );
    testWidgets(
      'Back leaves the month list first, and a fresh review starts at the warning',
      (tester) async {
        await startReview(tester);
        journal.events.add([for (var i = 0; i < 240; i++) sample(i)]);
        await tester.pumpAndSettle();
        await tapVisible(tester, choose);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Private journal review'), findsOneWidget);
        expect(find.text('January 2025'), findsNothing);
        await tapVisible(tester, choose);
        await tapVisible(tester, find.text('February 2025'));
        expect(find.text('Example number 100').hitTestable(), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapVisible(
          tester,
          find.byKey(const ValueKey('fs-journal-review-text')),
        );
        journal.events.add([for (var i = 0; i < 240; i++) sample(i)]);
        await tester.pumpAndSettle();
        expect(find.text('Private journal review'), findsOneWidget);
        expect(find.text('Example number 0'), findsOneWidget);
        expect(find.text('Example number 100'), findsNothing);
        await endReview(tester);
      },
    );

    testWidgets(
      'month list and return work at 3.12 times text on a narrow screen',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 568);
        tester.platformDispatcher.textScaleFactorTestValue = 3.12;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await startReview(tester);
        journal.events.add([for (var i = 0; i < 1100; i++) sample(i)]);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          choose,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tapVisible(tester, choose);
        final month = find.text('February 2025');
        await tester.scrollUntilVisible(
          month,
          180,
          scrollable: find.byType(Scrollable).last,
        );
        await tapVisible(tester, month);
        expect(find.text('Example number 100'), findsOneWidget);
        final date = find.descendant(
          of: find.byKey(const ValueKey('row-100')),
          matching: find.text('Sat, Feb 1, 2025 · 12:01 AM'),
        );
        final edit = editReviewEntry('row-100');
        expect(
          tester.getTopLeft(edit).dy,
          greaterThan(tester.getBottomLeft(date).dy),
        );
        final editLabel = find.descendant(
          of: edit,
          matching: find.text('EDIT ENTRY'),
        );
        final focus = Focus.of(tester.element(editLabel));
        focus.requestFocus();
        await tester.pumpAndSettle();
        expect(focus.hasPrimaryFocus, isTrue);
        expect(edit.hitTestable(), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(openedEntries, ['row-100']);
        expect(find.byTooltip('Back to start'), findsOneWidget);
        await tapVisible(tester, backToStart);
        expect(find.text('Private journal review'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await endReview(tester);
      },
    );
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
      void expectStatus(String message) {
        expect(
          tester.getSemantics(find.text(message)),
          isSemantics(label: message, isLiveRegion: true),
        );
      }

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
      expectStatus('Could not load journal text.');
      await tapVisible(tester, find.text('TRY AGAIN'));
      expect(find.text('Owned text'), findsNothing);
      expectStatus('Loading journal text…');
      journal.events.add([entry(store.ownerId, 'New text')]);
      await tester.pumpAndSettle();
      expect(find.text('New text'), findsOneWidget);
      expect(find.text('Owned text'), findsNothing);
      expect(
        tester.getSemantics(find.text('New text')).flagsCollection.isLiveRegion,
        isFalse,
      );
      journal.events.add([]);
      await tester.pumpAndSettle();
      expectStatus('No saved entries yet.');
      journal.events.add([entry(store.ownerId, 'New text')]);
      await tester.pumpAndSettle();
      expect(find.text('New text'), findsOneWidget);
      final closing = journal.events.close();
      await tester.pumpAndSettle();
      expect(find.text('New text'), findsNothing);
      expectStatus('Could not load journal text.');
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
