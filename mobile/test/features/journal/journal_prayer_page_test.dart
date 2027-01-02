import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';

import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';

import '../../support/fs_test_support.dart';

final _newEntry = find.byKey(const ValueKey<String>('fs-journal-new'));
final _prayingFor = _choice('Praying for');
final _answered = _choice('Answered');
final _entries = _choice('Entries');

Finder _choice(String label) => find.widgetWithText(ChoiceChip, label);

Finder _tag(JournalTag tag) => find.widgetWithText(FilterChip, tag.label);

Future<void> _writePrayer(WidgetTester tester, String text) async {
  await tapVisible(tester, _newEntry);
  await typeInto(tester, entryBox, text);
  await tapVisible(tester, _tag(JournalTag.family));
  await tapVisible(tester, _tag(JournalTag.prayer));
  await tapVisible(tester, entrySave);
}

Future<void> _seedPrayer(
  LocalStore store, {
  String text = 'For my family.',
  String entryId = 'prayer',
}) {
  return store.journal.apply(
    JournalChange.save(
      id: 'seed-$entryId',
      ownerId: store.ownerId,
      entryId: entryId,
      text: text,
      source: JournalSource.pen,
      at: referenceTime,
      tags: const {JournalTag.family, JournalTag.prayer},
    ),
  );
}

class _ReplacementRead extends TestJournalRepository {
  late final start = Completer<void>();
  int reads = 0;
  bool fail = false;

  @override
  Stream<List<JournalEntry>> watchEntries(String ownerId) async* {
    reads++;
    if (fail) throw StateError('unavailable');
    await start.future;
    yield* super.watchEntries(ownerId);
  }
}

class _LaggingPrayerRead extends TestJournalRepository {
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

void main() {
  setUpAll(loadAppFonts);

  for (final fail in [false, true]) {
    for (final reopen in [false, true]) {
      testWidgets(
        'lower prayer result is visible (fail: $fail, reopen: $reopen)',
        (tester) async {
          final journal = TestJournalRepository();
          final store = testStore(journal: journal);
          for (var i = 0; i < 12; i++) {
            await _seedPrayer(
              store,
              entryId: 'prayer-$i',
              text: 'Prayer number $i',
            );
            if (reopen) {
              final entry = (await journal.entry(store.ownerId, 'prayer-$i'))!;
              await journal.apply(
                JournalChange.markAnswered(
                  id: 'mark-$i',
                  ownerId: store.ownerId,
                  entryId: entry.id,
                  baseRevision: entry.revision,
                  at: referenceTime,
                  answeredOn: const LocalDate(2026, 11, 10),
                ),
              );
            }
          }
          await pumpApp(tester, store: store, size: const Size(320, 480));
          await openTab(tester, 'Walk');
          if (reopen) await tapVisible(tester, _answered);
          final action = find.text(reopen ? 'REOPEN' : 'MARK ANSWERED').last;
          await tester.ensureVisible(action);
          await tester.pumpAndSettle();
          journal.failWrites = fail;
          await tester.tap(action);
          await tester.pumpAndSettle();
          expect(
            find
                .text(
                  fail
                      ? 'Could not confirm the prayer update. Try again.'
                      : reopen
                      ? 'Prayer moved to Praying for.'
                      : 'Prayer moved to Answered.',
                )
                .hitTestable(),
            findsOneWidget,
          );
          expect(
            find.text(fail ? 'RETRY PRAYER UPDATE' : 'UNDO').hitTestable(),
            findsOneWidget,
          );
          if (!fail)
            expect(find.text('OPEN PRAYER').hitTestable(), findsOneWidget);
        },
      );
    }
  }

  testWidgets('a completed lower prayer update does not scroll a hidden tab', (
    tester,
  ) async {
    final journal = TestJournalRepository();
    final store = testStore(journal: journal);
    for (var i = 0; i < 12; i++) {
      await _seedPrayer(store, entryId: 'prayer-$i', text: 'Prayer number $i');
    }
    await pumpApp(tester, store: store, size: const Size(320, 480));
    await openTab(tester, 'Walk');
    final action = find.text('MARK ANSWERED').last;
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    final position = Scrollable.of(tester.element(action)).position;
    journal.gate = Completer<void>();
    await tester.tap(action);
    await tester.pump();
    await openTab(tester, 'Today');
    final hiddenOffset = position.pixels;
    journal.gate!.complete();
    await tester.pumpAndSettle();
    expect(position.pixels, hiddenOffset);
    expect(find.byType(JournalPage), findsNothing);
  });

  testWidgets('Walk filters assigned tags only and clears the filter', (
    tester,
  ) async {
    final store = testStore();
    await _seedPrayer(store, text: 'Synthetic assigned entry');
    await store.journal.apply(
      JournalChange.save(
        id: 'untagged',
        ownerId: store.ownerId,
        entryId: 'untagged',
        text: 'Synthetic Family words without a tag',
        source: JournalSource.pen,
        at: referenceTime.add(const Duration(minutes: 1)),
      ),
    );
    await pumpApp(
      tester,
      store: store,
      size: const Size(320, 568),
      textScale: 2,
    );
    await openTab(tester, 'Walk');
    final family = _choice('Family');
    final covered = tester.widget<ChoiceChip>(family).onSelected!;
    await openTab(tester, 'Train');
    covered(true);
    await openTab(tester, 'Walk');
    expect(tester.widget<ChoiceChip>(family).selected, isFalse);
    expect(_choice('Work'), findsNothing);
    await tapVisible(tester, family);
    expect(tester.widget<ChoiceChip>(family).selected, isTrue);
    expect(find.text('Synthetic Family words without a tag'), findsNothing);
    expect(find.text('Synthetic assigned entry'), findsOneWidget);
    await tapVisible(tester, _prayingFor);
    expect(family, findsNothing);
    expect(find.text('Synthetic assigned entry'), findsOneWidget);
    await tapVisible(tester, _entries);
    await tapVisible(tester, find.bySemanticsLabel('Clear tag filter'));
    expect(find.text('Synthetic Family words without a tag'), findsOneWidget);
    expect(find.text('Synthetic assigned entry'), findsOneWidget);
    await tapVisible(tester, family);
    await tapVisible(tester, find.text('Synthetic assigned entry'));
    await tapVisible(tester, _tag(JournalTag.family));
    await tapVisible(tester, entrySave);
    expect(family, findsNothing);
    expect(find.text('Synthetic Family words without a tag'), findsOneWidget);
    await tapVisible(tester, _choice('Prayer'));
    await tester.runAsync(
      () => store.journal.apply(
        JournalChange.delete(
          id: 'remove-prayer',
          ownerId: store.ownerId,
          entryId: 'prayer',
          at: referenceTime,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(family, findsNothing);
    expect(find.text('Synthetic Family words without a tag'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard focus follows the tag instead of its list position', (
    tester,
  ) async {
    final store = testStore();
    Future<void> save(String id, Set<JournalTag> tags) async {
      await tester.runAsync(
        () => store.journal.apply(
          JournalChange.save(
            id: 'save-$id',
            ownerId: store.ownerId,
            entryId: id,
            text: 'Synthetic item $id',
            source: JournalSource.pen,
            at: referenceTime,
            tags: tags,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> delete(String id) async {
      await tester.runAsync(
        () => store.journal.apply(
          JournalChange.delete(
            id: 'delete-$id',
            ownerId: store.ownerId,
            entryId: id,
            at: referenceTime,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    String? focusedTag() {
      final chip = FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<ChoiceChip>();
      return (chip?.label as Text?)?.data;
    }

    await pumpApp(tester, store: store);
    await openTab(tester, 'Walk');
    await save('one', {JournalTag.family});
    await save('two', {JournalTag.work});
    await save('plain', {});
    for (var i = 0; i < 20 && focusedTag() != 'Family'; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    expect(focusedTag(), 'Family');
    await delete('one');
    expect(focusedTag(), isNot('Work'));
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      if (_choice('Work').evaluate().isEmpty) {
        await tapVisible(tester, _entries);
      }
      expect(tester.widget<ChoiceChip>(_choice('Work')).selected, isFalse);
    }

    await save('three', {JournalTag.family});
    await tapVisible(tester, _choice('Work'));
    final previous = tester.widget<ChoiceChip>(_choice('Work')).key;
    await delete('three');
    expect(previous, isA<UniqueKey>());
    expect(tester.widget<ChoiceChip>(_choice('Work')).key, same(previous));
    expect(tester.widget<ChoiceChip>(_choice('Work')).selected, isTrue);
  });

  testWidgets(
    'an old tag chip cannot filter a replacement with the same owner',
    (tester) async {
      final first = testStore();
      await _seedPrayer(first);
      Future<void> addUntagged(LocalStore store) async {
        await store.journal.apply(
          JournalChange.save(
            id: 'plain',
            ownerId: store.ownerId,
            entryId: 'plain',
            text: 'Synthetic unfiltered entry',
            source: JournalSource.pen,
            at: referenceTime,
          ),
        );
      }

      await addUntagged(first);
      await pumpApp(tester, store: first);
      await openTab(tester, 'Walk');
      final chip = _choice('Family');
      final callback = tester.widget<ChoiceChip>(chip).onSelected!;
      await tapVisible(tester, chip);

      final replacement = testStore();
      await _seedPrayer(replacement);
      await addUntagged(replacement);
      await pumpApp(tester, store: replacement);
      callback(true);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(chip).selected, isFalse);
      expect(find.text('Synthetic unfiltered entry'), findsOneWidget);
    },
  );

  testWidgets('tags are picked explicitly and prayer updates can be undone', (
    tester,
  ) async {
    final store = testStore();
    final clock = TestClock();
    await pumpApp(tester, store: store, clock: clock);
    await openJournal(tester);
    await tapVisible(tester, _newEntry);
    await typeInto(tester, entryBox, 'Dear God, pray for my family.');
    expect(
      tester.widget<FilterChip>(_tag(JournalTag.prayer)).selected,
      isFalse,
    );
    expect(find.byType(FilterChip), findsNWidgets(8));
    await tapVisible(tester, _tag(JournalTag.family));
    await tapVisible(tester, _tag(JournalTag.prayer));
    await tapVisible(tester, _tag(JournalTag.work));
    await tapVisible(tester, _tag(JournalTag.work));
    await tapVisible(tester, entrySave);
    expect(find.text('Family · Prayer'), findsOneWidget);

    await tapVisible(tester, _prayingFor);
    await tapVisible(tester, find.text('MARK ANSWERED'));
    expect(find.text('Dear God, pray for my family.'), findsNothing);
    await tapVisible(tester, _answered);
    expect(find.text('Answered Tue, Nov 10, 2026'), findsOneWidget);
    await tapVisible(tester, find.text('Dear God, pray for my family.'));
    await typeInto(tester, entryBox, 'My family is doing well.');
    await tapVisible(tester, entrySave);
    await tapVisible(tester, _answered);
    expect(find.text('Family · Prayer'), findsOneWidget);
    expect(find.text('Answered Tue, Nov 10, 2026'), findsOneWidget);

    clock.time = DateTime(2026, 11, 11, 11);
    await tapVisible(tester, find.text('REOPEN'));
    expect(find.text('My family is doing well.'), findsNothing);
    await tapVisible(tester, _prayingFor);
    expect(find.text('My family is doing well.'), findsOneWidget);
    await tapVisible(tester, find.text('UNDO'));
    await tapVisible(tester, _answered);
    expect(find.text('Answered Tue, Nov 10, 2026'), findsOneWidget);

    await tapVisible(tester, find.text('My family is doing well.'));
    await tapVisible(tester, _tag(JournalTag.prayer));
    await tapVisible(tester, entrySave);
    await tapVisible(tester, _answered);
    expect(find.text('My family is doing well.'), findsNothing);
    await tapVisible(tester, _entries);
    await tapVisible(tester, find.text('My family is doing well.'));
    await tapVisible(tester, _tag(JournalTag.prayer));
    await tapVisible(tester, entrySave);
    await tapVisible(tester, _prayingFor);
    expect(find.text('Family · Prayer'), findsOneWidget);
    expect(find.text('MARK ANSWERED'), findsOneWidget);
    expect(find.text('Answered Tue, Nov 10, 2026'), findsNothing);
  });

  testWidgets('open the moved prayer from either confirmation and still undo', (
    tester,
  ) async {
    final store = testStore();
    await _seedPrayer(store);
    await _seedPrayer(store, text: 'For a friend.', entryId: 'another-prayer');
    await pumpApp(tester, store: store);
    await openTab(tester, 'Walk');
    await tapVisible(tester, _prayingFor);
    final action = find.byKey(
      const ValueKey<String>('fs-journal-prayer-prayer'),
    );
    final openPrayer = find.text('OPEN PRAYER');
    final close = find.byKey(const ValueKey<String>('fs-entry-close'));

    await tapVisible(tester, action);
    expect(find.text('Prayer moved to Answered.'), findsOneWidget);
    expect(find.text('For a friend.'), findsOneWidget);
    expect(find.text('For my family.'), findsNothing);
    await tapVisible(tester, openPrayer);
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'For my family.',
    );
    await tapVisible(tester, close);
    await tapVisible(tester, find.text('UNDO'));
    expect(
      (await store.journal.entry(store.ownerId, 'prayer'))?.answeredOn,
      isNull,
    );

    await tapVisible(tester, action);
    await tapVisible(tester, _answered);
    await tapVisible(tester, action);
    expect(find.text('Prayer moved to Praying for.'), findsOneWidget);
    await tapVisible(tester, openPrayer);
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'For my family.',
    );
    await tapVisible(tester, close);
    await tapVisible(tester, find.text('UNDO'));
    expect(find.text('Answered Tue, Nov 10, 2026'), findsOneWidget);
  });

  for (final deleted in [false, true]) {
    testWidgets(
      'a lagging watch cannot open a changed prayer (deleted: $deleted)',
      (tester) async {
        final journal = _LaggingPrayerRead();
        final store = testStore(journal: journal);
        await _seedPrayer(store);
        await pumpApp(tester, store: store);
        await openTab(tester, 'Walk');
        await tapVisible(tester, find.text('MARK ANSWERED'));
        final gate = Completer<void>();
        addTearDown(gate.complete);
        journal.watchGate = gate.future;
        await journal.apply(
          deleted
              ? JournalChange.delete(
                  id: 'delete',
                  ownerId: store.ownerId,
                  entryId: 'prayer',
                  at: referenceTime,
                )
              : JournalChange.save(
                  id: 'edit',
                  ownerId: store.ownerId,
                  entryId: 'prayer',
                  text: 'New prayer text.',
                  source: JournalSource.pen,
                  at: referenceTime,
                ),
        );

        await tapVisible(tester, find.text('OPEN PRAYER'));
        expect(find.byType(JournalEntryPage), findsNothing);
        expect(
          find.text(
            'This entry has changed or was removed. Check your journal.',
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('a held prayer read is single and cannot leave another tab', (
    tester,
  ) async {
    final journal = _LaggingPrayerRead();
    final store = testStore(journal: journal);
    await _seedPrayer(store);
    await pumpApp(tester, store: store);
    await openTab(tester, 'Walk');
    await tapVisible(tester, find.text('MARK ANSWERED'));
    final gate = Completer<void>();
    journal.entryGate = gate.future;
    final open = tester
        .widget<FsButton>(find.widgetWithText(FsButton, 'OPEN PRAYER'))
        .onPressed!;
    open();
    open();
    expect(journal.entryReads, 1);
    await openTab(tester, 'Today');
    gate.complete();
    await tester.pumpAndSettle();
    await openTab(tester, 'Walk');
    expect(find.byType(JournalEntryPage), findsNothing);
    await tapVisible(tester, find.text('OPEN PRAYER'));
    expect(find.byType(JournalEntryPage), findsOneWidget);
  });

  testWidgets(
    'a held prayer read cannot open after the watch sees a new edit',
    (tester) async {
      final journal = _LaggingPrayerRead();
      final store = testStore(journal: journal);
      await _seedPrayer(store);
      await pumpApp(tester, store: store);
      await openTab(tester, 'Walk');
      await tapVisible(tester, find.text('MARK ANSWERED'));
      final gate = Completer<void>();
      journal.entryGate = gate.future;
      await tapVisible(tester, find.text('OPEN PRAYER'));
      await journal.apply(
        JournalChange.save(
          id: 'edit',
          ownerId: store.ownerId,
          entryId: 'prayer',
          text: 'New prayer text.',
          source: JournalSource.pen,
          at: referenceTime,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('New prayer text.'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
    },
  );

  testWidgets('a failed prayer read can be retried without losing Undo', (
    tester,
  ) async {
    final journal = _LaggingPrayerRead()..failEntryRead = true;
    final store = testStore(journal: journal);
    await _seedPrayer(store);
    await pumpApp(tester, store: store);
    await openTab(tester, 'Walk');
    await tapVisible(tester, find.text('MARK ANSWERED'));
    await tapVisible(tester, find.text('OPEN PRAYER'));
    expect(find.text('Could not open this prayer. Try again.'), findsOneWidget);
    expect(find.text('UNDO'), findsOneWidget);
    expect(find.byType(JournalEntryPage), findsNothing);

    journal.failEntryRead = false;
    await tapVisible(tester, find.text('OPEN PRAYER'));
    expect(find.byType(JournalEntryPage), findsOneWidget);
  });

  testWidgets('a failed entry save retains tags and long text on retry', (
    tester,
  ) async {
    final journal = TestJournalRepository()..failWrites = true;
    await pumpApp(tester, store: testStore(journal: journal));
    await openJournal(tester);
    final text = 'For my family. ${'Words. ' * 400}';
    await _writePrayer(tester, text);
    expect(find.text(JournalEntryText.failed), findsOneWidget);
    expect(tester.widget<TextField>(entryBox).controller!.text, text);
    expect(tester.widget<FilterChip>(_tag(JournalTag.family)).selected, isTrue);
    expect(tester.widget<FilterChip>(_tag(JournalTag.prayer)).selected, isTrue);
    journal.failWrites = false;
    await tapVisible(tester, entrySave);
    expect(journal.sent.last.id, journal.sent.first.id);
    await tapVisible(tester, _prayingFor);
    expect(find.text('${text.trim().substring(0, 220)}…'), findsOneWidget);
    expect(find.text('Family · Prayer'), findsOneWidget);
  });

  testWidgets('a prayer retry is idempotent across a lost answer', (
    tester,
  ) async {
    final journal = TestJournalRepository();
    final store = testStore(journal: journal);
    await _seedPrayer(store);
    await pumpApp(tester, store: store);
    await openJournal(tester);
    await tapVisible(tester, _prayingFor);
    journal
      ..answerGate = Completer<void>()
      ..throwAfterStoring = true;
    final mark = find.text('MARK ANSWERED');
    await tester.ensureVisible(mark);
    await tester.pumpAndSettle();
    await tester.tap(mark);
    await tester.tap(mark, warnIfMissed: false);
    expect(journal.attempts, 2);
    journal.answerGate!.complete();
    await tester.pumpAndSettle();
    expect(
      find.text('Could not confirm the prayer update. Try again.'),
      findsOneWidget,
    );

    expect(find.text('OPEN PRAYER'), findsNothing);
    expect(find.text('UNDO'), findsNothing);

    journal.throwAfterStoring = false;
    await tapVisible(tester, find.text('RETRY PRAYER UPDATE'));
    expect(find.text('OPEN PRAYER'), findsOneWidget);
    expect(journal.sent.last.id, journal.sent[1].id);
    expect((await journal.entry(store.ownerId, 'prayer'))?.revision, 2);
    await tapVisible(tester, _answered);
    expect(find.text('Answered Tue, Nov 10, 2026'), findsOneWidget);
    await tapVisible(tester, find.text('UNDO'));
    expect((await journal.entry(store.ownerId, 'prayer'))?.answeredOn, isNull);
  });

  testWidgets('a stale prayer action leaves the newer text and tags in place', (
    tester,
  ) async {
    final journal = TestJournalRepository();
    final store = testStore(journal: journal);
    await _seedPrayer(store);
    await pumpApp(tester, store: store);
    await openJournal(tester);
    await tapVisible(tester, _prayingFor);
    await tester.ensureVisible(find.text('MARK ANSWERED'));
    await tester.pumpAndSettle();
    // The next frame has not delivered the update to the list yet.
    await journal.apply(
      JournalChange.save(
        id: 'other-edit',
        ownerId: store.ownerId,
        entryId: 'prayer',
        text: 'This entry changed.',
        source: JournalSource.pen,
        at: referenceTime,
        tags: const {JournalTag.family},
      ),
    );
    await tester.tap(find.text('MARK ANSWERED'));
    await tester.pumpAndSettle();
    expect(
      find.text('This entry has changed or was removed. Check your journal.'),
      findsOneWidget,
    );
    await tapVisible(tester, _entries);
    expect(find.text('This entry changed.'), findsOneWidget);
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('MARK ANSWERED'), findsNothing);
    expect(find.text('UNDO'), findsNothing);
  });

  testWidgets('undo cannot reopen a prayer after another edit', (tester) async {
    final journal = TestJournalRepository();
    final store = testStore(journal: journal);
    await _seedPrayer(store);
    await pumpApp(tester, store: store);
    await openJournal(tester);
    await tapVisible(tester, _prayingFor);
    await tapVisible(tester, find.text('MARK ANSWERED'));
    final open = tester
        .widget<FsButton>(find.widgetWithText(FsButton, 'OPEN PRAYER'))
        .onPressed!;
    await journal.apply(
      JournalChange.save(
        id: 'later-edit',
        ownerId: store.ownerId,
        entryId: 'prayer',
        text: 'My updated prayer.',
        source: JournalSource.pen,
        at: referenceTime,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('OPEN PRAYER'), findsNothing);
    open();
    await tester.pumpAndSettle();
    expect(entryBox, findsNothing);
    await tapVisible(tester, find.text('UNDO'));
    expect(
      find.text('This entry has changed or was removed. Check your journal.'),
      findsOneWidget,
    );
    await tapVisible(tester, _answered);
    expect(find.text('My updated prayer.'), findsOneWidget);
    expect(find.text('Answered Tue, Nov 10, 2026'), findsOneWidget);
  });

  group('the open journal belongs to one store', () {
    late LocalStore original, replacement;
    late _ReplacementRead slow;
    var changeId = 0;
    final clock = TestClock();
    String nextId() => 'test-${++changeId}';
    final opened = <String>[];

    Future<void> show(WidgetTester tester, LocalStore store) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            clockProvider.overrideWithValue(clock),
            eventIdProvider.overrideWithValue(nextId),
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
    }

    setUp(() async {
      opened.clear();
      slow = _ReplacementRead();
      original = testStore();
      replacement = testStore(journal: slow);
      await _seedPrayer(original, text: 'Original words.');
      await _seedPrayer(replacement, text: 'Replacement words.');
    });

    testWidgets('hide previous words while loading the same owner ID', (
      tester,
    ) async {
      await show(tester, original);
      expect(find.text('Original words.'), findsOneWidget);
      await show(tester, replacement);
      expect(find.text('Original words.'), findsNothing);
      expect(find.text('Loading your journal…'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(JournalPage)),
      );
      expect(container.read(journalHasEntryProvider('prayer')), isFalse);
      slow.start.complete();
      await tester.pumpAndSettle();
      expect(find.text('Replacement words.'), findsOneWidget);
    });

    testWidgets(
      'a captured button cannot answer a different prayer with the same ID',
      (tester) async {
        await show(tester, original);
        final key = find.byKey(
          const ValueKey<String>('fs-journal-prayer-prayer'),
        );
        final old = tester.widget<FsButton>(key).onPressed!;
        slow.start.complete();
        await show(tester, replacement);
        expect(find.text('Replacement words.'), findsOneWidget);
        old();
        await tester.pumpAndSettle();
        expect(
          (await replacement.journal.entry(
            replacement.ownerId,
            'prayer',
          ))!.answeredOn,
          isNull,
        );
        await tapVisible(tester, find.text('MARK ANSWERED'));
        expect(find.text('REOPEN'), findsOneWidget);
        await tapVisible(tester, find.text('UNDO'));
        expect(find.text('MARK ANSWERED'), findsOneWidget);
        expect(
          (await original.journal.entry(original.ownerId, 'prayer'))!.revision,
          1,
        );
      },
    );

    testWidgets('a captured Open prayer cannot open a replacement store', (
      tester,
    ) async {
      await show(tester, original);
      await tapVisible(tester, find.text('MARK ANSWERED'));
      final old = tester
          .widget<FsButton>(find.widgetWithText(FsButton, 'OPEN PRAYER'))
          .onPressed!;
      slow.start.complete();
      await show(tester, replacement);
      await tapVisible(tester, find.text('MARK ANSWERED'));
      old();
      expect(opened, isEmpty);
      await tapVisible(tester, find.text('OPEN PRAYER'));
      expect(opened, ['prayer']);
    });

    testWidgets('a previous read error and its Retry stay behind', (
      tester,
    ) async {
      final broken = _ReplacementRead()..fail = true;
      await show(tester, testStore(journal: broken));
      final retry = tester
          .widget<FsButton>(find.widgetWithText(FsButton, 'TRY AGAIN'))
          .onPressed!;
      await show(tester, replacement);
      expect(find.text('Your journal could not be read.'), findsNothing);
      expect(find.text('Loading your journal…'), findsOneWidget);
      slow.start.complete();
      await tester.pumpAndSettle();
      final reads = slow.reads;
      retry();
      await tester.pumpAndSettle();
      expect(slow.reads, reads);
      expect(find.text('Replacement words.'), findsOneWidget);
    });
  });

  testWidgets('a pending prayer response stays with its original owner', (
    tester,
  ) async {
    final journal = TestJournalRepository();
    final original = testStore(journal: journal);
    final replacement = LocalStore.inMemory(ownerId: 'replacement');
    await _seedPrayer(original, text: 'Original owner prayer.');
    await _seedPrayer(replacement, text: 'Replacement owner prayer.');

    var event = 0;
    final clock = TestClock();
    String nextId() => 'change-${++event}';
    Widget app(LocalStore store) => ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(clock),
        eventIdProvider.overrideWithValue(nextId),
      ],
      child: MaterialApp(
        theme: FsTheme.dark,
        home: Scaffold(
          body: JournalPage(
            onBack: null,
            onNewEntry: () {},
            onOpenEntry: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(original));
    await tester.pumpAndSettle();
    await tapVisible(tester, _prayingFor);

    journal.answerGate = Completer<void>();
    await tapVisible(tester, find.text('MARK ANSWERED'));
    expect(find.text('Updating prayer\u2026'), findsOneWidget);
    await tester.pumpWidget(app(replacement));
    await tester.pumpAndSettle();
    expect(find.text('Original owner prayer.'), findsNothing);
    expect(find.text('Replacement owner prayer.'), findsOneWidget);
    expect(find.text('Updating prayer\u2026'), findsNothing);

    // A delayed response must also be ignored if the original store returns.
    await tester.pumpWidget(app(original));
    await tester.pumpAndSettle();
    journal.answerGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Original owner prayer.'), findsOneWidget);
    expect(find.text('Prayer moved to Answered.'), findsNothing);
    expect(find.text('UNDO'), findsNothing);

    await tester.pumpWidget(app(replacement));
    await tester.pumpAndSettle();
    expect(find.text('Original owner prayer.'), findsNothing);
    expect(find.text('Replacement owner prayer.'), findsOneWidget);
    expect(find.text('Prayer moved to Answered.'), findsNothing);
    expect(find.text('UNDO'), findsNothing);
    expect(find.text('MARK ANSWERED'), findsOneWidget);
    expect(
      (await replacement.journal.entry(
        replacement.ownerId,
        'prayer',
      ))?.answeredOn,
      isNull,
    );
  });

  testWidgets('prayer views and all tags are usable at 2x in RTL', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = testStore();
    await _seedPrayer(store);
    var editing = false;
    final clock = TestClock();
    Widget app() => ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(clock),
      ],
      child: MaterialApp(
        theme: FsTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: editing
                  ? JournalEntryPage(entryId: 'prayer', onDone: () {})
                  : JournalPage(
                      onBack: null,
                      onNewEntry: () {},
                      onOpenEntry: (_) => editing = true,
                    ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tapVisible(tester, _answered);
    await tapVisible(tester, _prayingFor);
    await tapVisible(tester, find.text('For my family.'));
    expect(editing, isTrue);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    for (final tag in JournalTag.values) {
      await tapVisible(tester, _tag(tag));
    }
    expect(
      tester.widget<FilterChip>(_tag(JournalTag.godShowedMe)).selected,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing an editor discards unsaved tag changes', (tester) async {
    final store = testStore();
    await _seedPrayer(store);
    await pumpApp(tester, store: store);
    await openJournal(tester);
    await tapVisible(tester, find.text('For my family.'));
    await tapVisible(tester, _tag(JournalTag.prayer));
    await tapVisible(tester, find.text('CLOSE'));
    expect(find.text('Family · Prayer'), findsOneWidget);
    await tapVisible(tester, _prayingFor);
    expect(find.text('For my family.'), findsOneWidget);
  });

  testWidgets(
    'answered prayers appear after opening the same SQLite file again',
    (tester) async {
      final folder = Directory.systemTemp.createTempSync('fs-prayer-ui-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = (await tester.runAsync(
        () => openLocalStoreIn(folder, background: false),
      ))!;
      LocalStore? database = store;
      addTearDown(() async => database?.close());
      await tester.runAsync(() => _seedPrayer(store));
      await pumpApp(tester, store: store);
      await openJournal(tester);
      await tapVisible(tester, _prayingFor);
      await tapVisible(tester, find.text('MARK ANSWERED'));
      expect(
        (await store.journal.entry(store.ownerId, 'prayer'))?.answeredOn,
        LocalDate.of(referenceTime),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.runAsync(store.close);
      database = null;

      final reopened = (await tester.runAsync(
        () => openLocalStoreIn(folder, background: false),
      ))!;
      database = reopened;
      await pumpApp(tester, store: reopened);
      await openJournal(tester);
      await tapVisible(tester, _answered);
      expect(find.text('For my family.'), findsOneWidget);
      expect(find.text('Family · Prayer'), findsOneWidget);
      expect(find.text('Answered Tue, Nov 10, 2026'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
