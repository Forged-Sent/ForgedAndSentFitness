import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_page_bar.dart';
import 'package:forged_and_sent/src/features/journal/data/journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/domain/self_check.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart'
    show
        journalActionsProvider,
        journalEntriesProvider,
        sabbathOnProvider,
        SelfCheckSave;
import 'package:forged_and_sent/src/features/journal/presentation/self_check_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';

final Finder _card = find.byKey(
  const ValueKey<String>('fs-self-check-card'),
  skipOffstage: false,
);
final Finder _state = find.byKey(const ValueKey<String>('fs-self-check-state'));
final Finder _start = find.byKey(const ValueKey<String>('fs-self-check-start'));
final Finder _save = find.byKey(const ValueKey<String>('fs-self-check-save'));
final Finder _message = find.byKey(
  const ValueKey<String>('fs-self-check-message'),
);

Finder _box(int i) => find.descendant(
  of: find.byKey(ValueKey<String>('fs-self-check-box-$i')),
  matching: find.byType(TextField),
);

/// Sunday, November 15, 2026: the rest day of a plan that began on Monday,
/// November 9.
final DateTime _sunday = DateTime(2026, 11, 15, 20);

class _HeldEntryJournal extends TestJournalRepository {
  final entryGate = Completer<void>();
  int reads = 0;
  bool failRead = false;
  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    reads++;
    await entryGate.future;
    if (failRead) throw StateError('private database detail');
    return super.entry(ownerId, entryId);
  }
}

class _QueuedEntryJournal extends TestJournalRepository {
  final gates = <Completer<void>>[];
  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    final gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    return super.entry(ownerId, entryId);
  }
}

class _DuplicateReads extends TestJournalRepository {
  Completer<void>? verificationGate;
  final verificationStarted = Completer<void>();
  bool failVerification = false;

  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) async {
    final gate = verificationGate;
    if (gate != null) {
      if (!verificationStarted.isCompleted) verificationStarted.complete();
      await gate.future;
    }
    if (failVerification) throw StateError('Unreadable entry');
    return super.entry(ownerId, entryId);
  }
}

class _LostAnswerRepository implements JournalRepository {
  _LostAnswerRepository(this.delegate);
  final JournalRepository delegate;
  bool loseNextAnswer = true;
  @override
  bool get durable => delegate.durable;
  @override
  int generation(String ownerId) => delegate.generation(ownerId);
  @override
  Stream<int> watchGeneration(String ownerId) =>
      delegate.watchGeneration(ownerId);
  @override
  Stream<List<JournalEntry>> watchEntries(String ownerId) =>
      delegate.watchEntries(ownerId);
  @override
  Future<JournalEntry?> entry(String ownerId, String entryId) =>
      delegate.entry(ownerId, entryId);
  @override
  Future<List<StoredJournalChange>> changesFor(
    String ownerId,
    String entryId,
  ) => delegate.changesFor(ownerId, entryId);
  @override
  Future<JournalOutcome> apply(JournalChange change) async {
    final result = await delegate.apply(change);
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw StateError('Lost answer');
    }
    return result;
  }
}

/// A local view of one instant whose civil fields follow a changing zone.
class _MovingLocalTime implements DateTime {
  _MovingLocalTime(this.instant, this.offset);
  final DateTime instant;
  Duration offset;

  DateTime get _civil => instant.add(offset);

  @override
  int get year => _civil.year;
  @override
  int get month => _civil.month;
  @override
  int get day => _civil.day;
  @override
  Duration get timeZoneOffset => offset;
  @override
  DateTime toUtc() => instant;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(loadAppFonts);

  group('the entry made of his answers', () {
    test('holds each question above its answer, in order', () {
      expect(
        SelfCheck.entryText(<String>['My temper. ', 'My phone.', 'My son.']),
        'Where was I weak this week?\nMy temper.\n\n'
        'What is pulling at me?\nMy phone.\n\n'
        'Where did I see God?\nMy son.',
      );
    });

    test('leaves out a question he did not answer, and is nothing at all '
        'when he answered none', () {
      expect(
        SelfCheck.entryText(<String>['', 'My phone.', '  \n ']),
        'What is pulling at me?\nMy phone.',
      );
      expect(SelfCheck.entryText(<String>['', ' ', '\n']), isNull);
    });

    test('three full boxes always fit in one entry', () {
      final full = 'a' * SelfCheck.answerLength;
      final text = SelfCheck.entryText(<String>[full, full, full]);
      expect(
        text,
        <String>[for (final q in SelfCheck.questions) '$q\n$full'].join('\n\n'),
      );
      expect(text!.length, lessThanOrEqualTo(JournalText.maxLength));
    });
  });

  group('on his Sabbath (built on private save under choice B of the record '
      '2026-12-06-journal-sabbath-self-check)', () {
    Future<AppHarness> open(
      WidgetTester tester,
      DateTime time, {
      bool withPlan = true,
      int restWeekday = DateTime.sunday,
      TestJournalRepository? journal,
      Size size = phone,
      double textScale = 1,
    }) async {
      final store = testStore(journal: journal);
      if (withPlan) {
        await tester.runAsync(
          () => store.workouts.ensurePlan(
            store.ownerId,
            () => WorkoutPlan.startingFor(
              const LocalDate(2026, 11, 9),
              restWeekday: restWeekday,
            ),
          ),
        );
      }
      final app = await pumpApp(
        tester,
        store: store,
        clock: TestClock(time),
        size: size,
        textScale: textScale,
      );
      await openTab(tester, 'Walk');
      return app;
    }

    testWidgets('a retained Start cannot navigate after its card is inactive', (
      tester,
    ) async {
      final app = await open(tester, _sunday);
      final start = tester.widget<FsButton>(_start).onPressed!;

      await openTab(tester, 'Train');
      start();
      await tester.pumpAndSettle();
      expect(find.byType(SelfCheckPage), findsNothing);

      await openTab(tester, 'Walk');
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Praying for'));
      start();
      await tester.pumpAndSettle();
      expect(find.byType(SelfCheckPage), findsNothing);

      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Entries'));
      app.clock.time = DateTime(2026, 11, 16, 0, 1);
      start();
      await tester.pumpAndSettle();
      expect(find.byType(SelfCheckPage), findsNothing);
    });

    for (final action in ['Close', 'Back']) {
      for (final cover in ['tab', 'nested', 'root', 'disposed']) {
        testWidgets('retained $action is inert when self-check is $cover', (
          tester,
        ) async {
          final app = await open(tester, _sunday);
          await tapVisible(tester, _start);
          await typeInto(tester, _box(0), 'Keep this unsaved answer.');
          final leave = action == 'Close'
              ? tester
                    .widget<FsButton>(
                      find.byKey(const ValueKey<String>('fs-self-check-close')),
                    )
                    .onPressed!
              : tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack;
          if (cover == 'tab') {
            await openTab(tester, 'Train');
          } else if (cover == 'disposed') {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          } else {
            unawaited(
              showDialog<void>(
                context: tester.element(_box(0)),
                useRootNavigator: cover == 'root',
                builder: (_) =>
                    const AlertDialog(content: Text('Keep covering route')),
              ),
            );
            await tester.pumpAndSettle();
          }
          leave();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(await app.savedJournal(tester), isEmpty);
          if (cover == 'disposed') return;
          if (cover == 'tab') {
            await openTab(tester, 'Walk');
          } else {
            expect(find.text('Keep covering route'), findsOneWidget);
            Navigator.of(
              tester.element(find.text('Keep covering route')),
            ).pop();
            await tester.pumpAndSettle();
          }
          expect(
            tester.widget<TextField>(_box(0)).controller!.text,
            'Keep this unsaved answer.',
          );
          await tapVisible(tester, _save);
          expect(
            (await app.savedJournal(tester)).single.text,
            contains('Keep this unsaved answer.'),
          );
        });
      }
    }

    for (final action in ['Close', 'Back']) {
      testWidgets('retained $action is inert before the tab switch frame', (
        tester,
      ) async {
        final app = await open(tester, _sunday);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Keep this draft through navigation.');
        final leave = action == 'Close'
            ? tester
                  .widget<FsButton>(
                    find.byKey(const ValueKey<String>('fs-self-check-close')),
                  )
                  .onPressed!
            : tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack;
        tester
            .widget<StatefulNavigationShell>(
              find.byType(StatefulNavigationShell),
            )
            .goBranch(ShellDestinations.all.indexOf(ShellDestinations.train));
        leave();
        await tester.pumpAndSettle();
        await openTab(tester, 'Walk');
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'Keep this draft through navigation.',
        );
        expect(await app.savedJournal(tester), isEmpty);
      });
    }

    for (final action in ['Close', 'Back']) {
      for (final root in [false, true]) {
        testWidgets(
          'retained $action is inert before ${root ? 'root' : 'nested'} cover layout',
          (tester) async {
            final app = await open(tester, _sunday);
            await tapVisible(tester, _start);
            await typeInto(
              tester,
              _box(0),
              'Keep the answer during the cover.',
            );
            final leave = action == 'Close'
                ? tester
                      .widget<FsButton>(
                        find.byKey(
                          const ValueKey<String>('fs-self-check-close'),
                        ),
                      )
                      .onPressed!
                : tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack;
            unawaited(
              showDialog<void>(
                context: tester.element(_box(0)),
                useRootNavigator: root,
                builder: (_) =>
                    const AlertDialog(content: Text('Immediate cover stays')),
              ),
            );
            leave();
            await tester.pumpAndSettle();
            expect(find.text('Immediate cover stays'), findsOneWidget);
            Navigator.of(
              tester.element(find.text('Immediate cover stays')),
            ).pop();
            await tester.pumpAndSettle();
            expect(
              tester.widget<TextField>(_box(0)).controller!.text,
              'Keep the answer during the cover.',
            );
            expect(await app.savedJournal(tester), isEmpty);
          },
        );
      }
    }

    testWidgets('only the current expired page Back can leave', (tester) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Private old store.');
      final oldBack = tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack;
      final oldClose = tester
          .widget<FsButton>(
            find.byKey(const ValueKey<String>('fs-self-check-close')),
          )
          .onPressed!;
      final replacement = testStore();
      expect(replacement.ownerId, app.ownerId);
      final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
      final container = ProviderScope.containerOf(tester.element(_box(0)));
      container.updateOverrides([
        localStoreProvider.overrideWithValue(replacement),
        ...scope.overrides.skip(1),
      ]);
      oldBack();
      oldClose();
      await tester.pumpAndSettle();
      expect(find.text('This self-check is no longer open.'), findsOneWidget);
      oldBack();
      oldClose();
      await tester.pumpAndSettle();
      expect(find.text('This self-check is no longer open.'), findsOneWidget);
      tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack();
      await tester.pumpAndSettle();
      expect(find.byType(SelfCheckPage), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final action in ['Close', 'Back']) {
      testWidgets('a double $action leaves the self-check once', (
        tester,
      ) async {
        await open(tester, _sunday);
        await tapVisible(tester, _start);
        final leave = action == 'Close'
            ? tester
                  .widget<FsButton>(
                    find.byKey(const ValueKey<String>('fs-self-check-close')),
                  )
                  .onPressed!
            : tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack;
        leave();
        leave();
        await tester.pumpAndSettle();
        expect(find.byType(SelfCheckPage), findsNothing);
        expect(find.byType(JournalPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('only the current status page Back can leave', (tester) async {
      final app = await open(tester, DateTime(2026, 11, 15, 23, 58));
      await tapVisible(tester, _start);
      final oldBack = tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack;
      final oldClose = tester
          .widget<FsButton>(
            find.byKey(const ValueKey<String>('fs-self-check-close')),
          )
          .onPressed!;
      app.clock.time = DateTime(2026, 11, 16, 0, 4);
      await backgroundAndResume(tester);
      expect(find.text(SelfCheckText.notToday), findsOneWidget);
      oldBack();
      oldClose();
      await tester.pumpAndSettle();
      expect(find.text(SelfCheckText.notToday), findsOneWidget);
      tester.widget<FsPageBar>(find.byType(FsPageBar)).onBack();
      await tester.pumpAndSettle();
      expect(find.byType(SelfCheckPage), findsNothing);
    });

    testWidgets('a retained Save is inert immediately after switching tabs', (
      tester,
    ) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Not submitted on another tab.');
      final save = tester.widget<FsButton>(_save).onPressed!;
      tester
          .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
          .goBranch(ShellDestinations.all.indexOf(ShellDestinations.train));
      save();
      await tester.pumpAndSettle();
      expect(await app.savedJournal(tester), isEmpty);
      await openTab(tester, 'Walk');
      expect(
        tester.widget<TextField>(_box(0)).controller!.text,
        'Not submitted on another tab.',
      );
      await tapVisible(tester, _save);
      expect(await app.savedJournal(tester), hasLength(1));
    });

    for (final root in [false, true]) {
      testWidgets(
        'a retained Save is inert immediately after ${root ? 'root' : 'nested'} cover opens',
        (tester) async {
          final app = await open(tester, _sunday);
          await tapVisible(tester, _start);
          await typeInto(tester, _box(0), 'Wait until the cover closes.');
          final save = tester.widget<FsButton>(_save).onPressed!;
          unawaited(
            showDialog<void>(
              context: tester.element(_box(0)),
              useRootNavigator: root,
              builder: (_) =>
                  const AlertDialog(content: Text('Immediate cover')),
            ),
          );
          save();
          await tester.pumpAndSettle();
          expect(await app.savedJournal(tester), isEmpty);
          expect(find.text('Immediate cover'), findsOneWidget);
          Navigator.of(tester.element(find.text('Immediate cover'))).pop();
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(_box(0)).controller!.text,
            'Wait until the cover closes.',
          );
          await tapVisible(tester, _save);
          expect(await app.savedJournal(tester), hasLength(1));
        },
      );
    }

    for (final cover in ['tab', 'nested', 'root']) {
      testWidgets('retained Save cannot submit while covered by $cover', (
        tester,
      ) async {
        final app = await open(tester, _sunday);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Private pending answer.');
        final save = tester.widget<FsButton>(_save).onPressed!;
        if (cover == 'tab') {
          await openTab(tester, 'Train');
        } else {
          unawaited(
            showDialog<void>(
              context: tester.element(_box(0)),
              useRootNavigator: cover == 'root',
              builder: (_) => const AlertDialog(content: Text('Cover remains')),
            ),
          );
          await tester.pumpAndSettle();
        }
        save();
        await tester.pumpAndSettle();
        expect(await app.savedJournal(tester), isEmpty);
        if (cover == 'tab') {
          await openTab(tester, 'Walk');
        } else {
          expect(find.text('Cover remains'), findsOneWidget);
          Navigator.of(tester.element(find.text('Cover remains'))).pop();
          await tester.pumpAndSettle();
        }
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'Private pending answer.',
        );
        await tapVisible(tester, _save);
        expect(
          (await app.savedJournal(tester)).single.text,
          contains('Private pending answer.'),
        );
      });
    }

    for (final deleted in [false, true]) {
      testWidgets(
        'a save already in flight keeps its covering root dialog (deleted: $deleted)',
        (tester) async {
          final journal = TestJournalRepository();
          final app = await open(tester, _sunday, journal: journal);
          await tapVisible(tester, _start);
          await typeInto(tester, _box(0), 'A legitimate save.');
          final gate = journal.gate = Completer<void>();
          await tapVisible(tester, _save);
          unawaited(
            showDialog<void>(
              context: tester.element(_box(0)),
              useRootNavigator: true,
              builder: (_) =>
                  const AlertDialog(content: Text('Keep this cover')),
            ),
          );
          await tester.pumpAndSettle();
          journal.gate = null;
          gate.complete();
          await tester.pumpAndSettle();
          expect(find.text('Keep this cover'), findsOneWidget);
          expect(
            (await app.savedJournal(tester)).single.text,
            contains('A legitimate save.'),
          );
          if (deleted) {
            final saved = (await app.savedJournal(tester)).single;
            await journal.apply(
              JournalChange.delete(
                id: 'deleted-under-cover',
                ownerId: app.ownerId,
                entryId: saved.id,
                at: _sunday,
              ),
            );
            await tester.pumpAndSettle();
          }
          Navigator.of(tester.element(find.text('Keep this cover'))).pop();
          await tester.pumpAndSettle();
          expect(
            find.text(
              deleted
                  ? 'This entry is no longer in your journal.'
                  : SelfCheckText.saved,
            ),
            findsOneWidget,
          );
          expect(find.byType(SelfCheckPage), findsOneWidget);
        },
      );
    }

    testWidgets('a tag filter leaves the saved Sabbath check accessible', (
      tester,
    ) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      const answer = 'A private reflection.';
      await typeInto(tester, _box(0), answer);
      await tapVisible(tester, _save);
      final saved = (await app.savedJournal(tester)).single;
      expect(saved.tags, isEmpty);

      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-journal-new')),
      );
      await typeInto(tester, entryBox, 'Tagged family entry.');
      await tapVisible(tester, find.widgetWithText(FilterChip, 'Family'));
      await saveNewEntry(tester);
      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Family'));
      expect(find.text(saved.text), findsNothing);
      expect(find.text('Tagged family entry.'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-read')),
      );
      expect(tester.widget<TextField>(entryBox).controller!.text, saved.text);
    });

    testWidgets('a retained Cancel after closing the journal is harmless', (
      tester,
    ) async {
      final journal = _QueuedEntryJournal();
      await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Synthetic test');
      await tapVisible(tester, _save);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-read')),
      );
      final cancel = tester
          .widget<FsButton>(
            find.byKey(const ValueKey<String>('fs-self-check-cancel-read')),
          )
          .onPressed!;
      await tester.pumpWidget(const SizedBox.shrink());
      expect(cancel, returnsNormally);
      journal.gates.single.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'cancel a held read and retry without accepting the old result',
      (tester) async {
        final journal = _QueuedEntryJournal();
        await open(tester, _sunday, journal: journal);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Private synthetic answer');
        await tapVisible(tester, _save);
        final read = find.byKey(const ValueKey<String>('fs-self-check-read'));
        final cancel = find.byKey(
          const ValueKey<String>('fs-self-check-cancel-read'),
        );
        await tapVisible(tester, read);
        expect(find.text('Opening your saved answers…'), findsOneWidget);
        final staleCancel = tester.widget<FsButton>(cancel).onPressed!;
        await tapVisible(tester, cancel);
        await tapVisible(tester, read);
        expect(journal.gates, hasLength(2));
        staleCancel();
        await tester.pump();
        expect(cancel, findsOneWidget);
        journal.gates.first.complete();
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsNothing);
        expect(cancel, findsOneWidget);
        journal.gates.last.complete();
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsOneWidget);
      },
    );

    testWidgets('leaving and returning while a read is pending retires it', (
      tester,
    ) async {
      final journal = _HeldEntryJournal();
      await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Private synthetic answer');
      await tapVisible(tester, _save);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-read')),
      );
      await openTab(tester, 'Train');
      await openTab(tester, 'Walk');
      journal.entryGate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
    });

    testWidgets('leaving Entries while a read is pending retires it', (
      tester,
    ) async {
      final journal = _HeldEntryJournal();
      await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Private synthetic answer');
      await tapVisible(tester, _save);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-read')),
      );
      await tapVisible(tester, find.text('Answered'));
      await tapVisible(tester, find.text('Entries'));
      journal.entryGate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
    });

    testWidgets('failed read says to retry without exposing the error', (
      tester,
    ) async {
      final journal = _HeldEntryJournal()..failRead = true;
      await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Private synthetic answer');
      await tapVisible(tester, _save);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-read')),
      );
      journal.entryGate.complete();
      await tester.pumpAndSettle();
      expect(
        find.text('Could not open your saved answers. Try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('private database detail'), findsNothing);
      journal.failRead = false;
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-read')),
      );
      expect(find.byType(JournalEntryPage), findsOneWidget);
    });

    testWidgets(
      'a newer check arriving during a read does not open the older one',
      (tester) async {
        final journal = _HeldEntryJournal();
        final app = await open(tester, _sunday, journal: journal);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'First synthetic answer');
        await tapVisible(tester, _save);
        await tapVisible(
          tester,
          find.byKey(const ValueKey<String>('fs-self-check-read')),
        );
        await tester.runAsync(
          () => app.store.journal.apply(
            JournalChange.save(
              id: 'new-check-change',
              ownerId: app.store.ownerId,
              entryId: 'new-check-entry',
              text: 'New synthetic answer',
              source: JournalSource.watch,
              prompt: SelfCheck.prompt,
              at: _sunday.add(const Duration(minutes: 1)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        journal.entryGate.complete();
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsNothing);
      },
    );

    testWidgets(
      'when two checks exist, Read answers opens the newest and leaves both intact',
      (tester) async {
        final app = await open(tester, _sunday);
        for (var i = 0; i < 2; i++) {
          await tester.runAsync(
            () => app.store.journal.apply(
              JournalChange.save(
                id: 'duplicate-change-$i',
                ownerId: app.store.ownerId,
                entryId: 'duplicate-entry-$i',
                text: 'Synthetic answer $i',
                source: JournalSource.watch,
                prompt: SelfCheck.prompt,
                at: _sunday.add(Duration(minutes: i)),
              ),
            ),
          );
        }
        await tester.pumpAndSettle();
        await tapVisible(
          tester,
          find.byKey(const ValueKey<String>('fs-self-check-read')),
        );
        expect(find.byType(JournalEntryPage), findsOneWidget);
        expect(
          tester.widget<TextField>(entryBox).controller!.text,
          'Synthetic answer 1',
        );
        expect(await app.savedJournal(tester), hasLength(2));
      },
    );

    testWidgets(
      'stale Read answers callbacks do not open a deleted entry or another day',
      (tester) async {
        final app = await open(tester, _sunday);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'A private synthetic answer');
        await tapVisible(tester, _save);
        final key = find.byKey(const ValueKey<String>('fs-self-check-read'));
        final captured = tester.widget<FsButton>(key).onPressed!;
        final entry = (await app.savedJournal(tester)).single;
        await tester.runAsync(
          () => app.store.journal.apply(
            JournalChange.delete(
              id: 'deleted-check',
              ownerId: app.store.ownerId,
              entryId: entry.id,
              at: _sunday,
            ),
          ),
        );
        await tester.pumpAndSettle();
        captured();
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsNothing);
        expect(_start, findsOneWidget);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Another synthetic answer');
        await tapVisible(tester, _save);
        final oldDay = tester.widget<FsButton>(key).onPressed!;
        app.clock.time = _sunday.add(const Duration(days: 1));
        oldDay();
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsNothing);
      },
    );

    testWidgets(
      'read answers opens safely at large text and Back returns to the card',
      (tester) async {
        await open(
          tester,
          _sunday,
          size: const Size(320, 568),
          textScale: 3.12,
        );
        await tapVisible(tester, _start);
        await typeInto(tester, _box(1), 'Private synthetic text');
        await tapVisible(tester, _save);
        final card = find.byKey(const ValueKey<String>('fs-self-check-card'));
        expect(
          find.descendant(
            of: card,
            matching: find.textContaining('Private synthetic text'),
          ),
          findsNothing,
        );
        await tapVisible(
          tester,
          find.byKey(const ValueKey<String>('fs-self-check-read')),
        );
        expect(find.byType(JournalEntryPage), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('fs-self-check-read')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'duplicate taps and a day change during the entry read open nothing',
      (tester) async {
        final journal = _HeldEntryJournal();
        final app = await open(tester, _sunday, journal: journal);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Private synthetic answer');
        await tapVisible(tester, _save);
        final key = find.byKey(const ValueKey<String>('fs-self-check-read'));
        final captured = tester.widget<FsButton>(key).onPressed!;
        captured();
        captured();
        expect(journal.reads, 1);
        app.clock.time = _sunday.add(const Duration(days: 1));
        journal.entryGate.complete();
        await tester.pumpAndSettle();
        expect(find.byType(JournalEntryPage), findsNothing);
      },
    );

    testWidgets('a late read from a replaced store cannot open an entry', (
      tester,
    ) async {
      final journal = _HeldEntryJournal();
      await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Private old store answer');
      await tapVisible(tester, _save);
      final oldTap = tester
          .widget<FsButton>(
            find.byKey(const ValueKey<String>('fs-self-check-read')),
          )
          .onPressed!;
      oldTap();
      expect(journal.reads, 1);
      await pumpApp(tester, store: testStore(), clock: TestClock(_sunday));
      journal.entryGate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntryPage), findsNothing);
      expect(find.textContaining('Private old store answer'), findsNothing);
    });

    testWidgets('the card opens three questions; his answers are one private '
        'entry, and the card then says it is done', (tester) async {
      final app = await open(tester, _sunday);
      expect(
        tester.getBottomLeft(_card).dy,
        lessThanOrEqualTo(
          tester
              .getTopLeft(find.byKey(const ValueKey<String>('fs-journal-new')))
              .dy,
        ),
      );
      await tapVisible(tester, _start);
      expect(find.byType(SelfCheckPage), findsOneWidget);
      for (final question in SelfCheck.questions) {
        expect(find.text(question), findsOneWidget);
      }
      expect(find.text(SelfCheckText.guard), findsOneWidget);
      expect(find.text('SHARE'), findsNothing);
      expect(find.text(SelfCheckText.private), findsOneWidget);

      await typeInto(tester, _box(0), 'My temper.');
      await typeInto(tester, _box(2), 'In my son.');
      await tapVisible(tester, _save);

      expect(find.byType(JournalPage), findsOneWidget);
      expect(
        tester.widget<Text>(_state).data,
        'Done today. Saved to your journal.',
      );
      expect(_start, findsNothing);
      final entry = (await app.savedJournal(tester)).single;
      expect(
        entry.text,
        'Where was I weak this week?\nMy temper.\n\n'
        'Where did I see God?\nIn my son.',
      );
      expect(entry.day, const LocalDate(2026, 11, 15));
      expect(entry.prompt, SelfCheck.prompt);
      expect(entry.source, JournalSource.watch);
      expect(entry.tags, isEmpty);

      // After a restart it is still done; he can open the entry.
      await relaunchApp(tester, app);
      await openTab(tester, 'Walk');
      expect(_card, findsOneWidget);
      expect(_start, findsNothing);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-read')),
      );
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(find.text(SelfCheck.prompt), findsOneWidget);
    });

    testWidgets(
      'a private Sabbath answer opens from the same SQLite file after relaunch',
      (tester) async {
        final folder = Directory.systemTemp.createTempSync('fs-watchful-');
        addTearDown(() => folder.deleteSync(recursive: true));
        LocalStore? active;
        addTearDown(() async => active?.close());
        Future<LocalStore> reopen() async {
          final store = (await tester.runAsync(
            () => openLocalStoreIn(folder, background: false),
          ))!;
          active = store;
          return store;
        }

        final first = await reopen();
        await tester.runAsync(
          () => first.workouts.ensurePlan(
            first.ownerId,
            () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
          ),
        );
        final clock = TestClock(_sunday);
        await pumpApp(tester, store: first, clock: clock);
        await openTab(tester, 'Walk');
        await tapVisible(tester, _start);
        await typeInto(tester, _box(1), 'Private test answer.');
        final savedAt = clock.time = _sunday.add(const Duration(minutes: 23));
        await tapVisible(tester, _save);
        expect(find.byType(JournalPage), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.runAsync(first.close);
        active = null;

        final restored = await reopen();
        final app = await pumpApp(
          tester,
          store: restored,
          clock: TestClock(_sunday),
        );
        await openTab(tester, 'Walk');
        final entry = (await app.savedJournal(tester)).single;
        expect(entry.source, JournalSource.watch);
        expect(entry.tags, isEmpty);
        expect(entry.ownerId, restored.ownerId);
        expect(entry.day, LocalDate.of(savedAt));
        expect(entry.createdAtUtc, savedAt.toUtc());
        expect(entry.utcOffset, savedAt.timeZoneOffset);
        expect(_start, findsNothing);
        await tapVisible(
          tester,
          find.byKey(ValueKey<String>('fs-journal-entry-${entry.id}')),
        );
        expect(
          tester.widget<TextField>(entryBox).controller!.text,
          'What is pulling at me?\nPrivate test answer.',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets('on no other day, also not on the optional fourth day that is '
        'off', (tester) async {
      // Saturday, then Monday.
      final app = await open(tester, DateTime(2026, 11, 14, 9));
      expect(_card, findsNothing);
      app.clock.time = DateTime(2026, 11, 16, 9);
      await backgroundAndResume(tester);
      expect(_card, findsNothing);
      app.clock.time = DateTime(2026, 11, 22, 9);
      await backgroundAndResume(tester);
      expect(_card, findsOneWidget);
    });

    testWidgets('nor on the Sunday before his plan starts, or after it has '
        'ended', (tester) async {
      final app = await open(tester, DateTime(2026, 11, 8, 9));
      expect(_card, findsNothing);
      // The program is 365 days long.
      app.clock.time = DateTime(2027, 11, 14, 9);
      await backgroundAndResume(tester);
      expect(_card, findsNothing);
    });

    testWidgets('opened by its address on another day, or once it is done, the '
        'page offers no boxes', (tester) async {
      final app = await open(tester, DateTime(2026, 11, 16, 9));
      final router = GoRouter.of(tester.element(find.byType(JournalPage)));
      router.go('/walk/be-watchful');
      await tester.pumpAndSettle();
      expect(find.text(SelfCheckText.notToday), findsOneWidget);
      expect(_save, findsNothing);

      app.clock.time = _sunday.add(const Duration(days: 7));
      await backgroundAndResume(tester);
      expect(_save, findsOneWidget);
      await typeInto(tester, _box(0), 'My temper.');
      await tapVisible(tester, _save);
      router.go('/walk/be-watchful');
      await tester.pumpAndSettle();
      expect(find.text(SelfCheckText.doneToday), findsOneWidget);
      expect(_save, findsNothing);
    });

    testWidgets('open on both tabs: the second to save is told, keeps his '
        'answers, and can keep them both', (tester) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'On Walk.');
      await openTab(tester, 'Today');
      await openJournal(tester);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Under Today.');
      await tapVisible(tester, _save);
      expect(await app.savedJournal(tester), hasLength(1));

      await openTab(tester, 'Walk');
      expect(tester.widget<TextField>(_box(0)).controller!.text, 'On Walk.');
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.another);
      expect(await app.savedJournal(tester), hasLength(1));
      await tapVisible(tester, _save);
      expect(await app.savedJournal(tester), hasLength(2));
    });

    testWidgets('overlapping saves on both tabs still require confirmation', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'First draft.');
      final gate = journal.gate = Completer<void>();
      await tapVisible(tester, _save);
      expect(journal.attempts, 1);

      await openTab(tester, 'Today');
      await openJournal(tester);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Second draft.');
      await tapVisible(tester, _save);
      expect(journal.attempts, 1);
      journal.gate = null;
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.widget<Text>(_message).data, SelfCheckText.another);
      expect(
        tester.widget<TextField>(_box(0)).controller!.text,
        'Second draft.',
      );
      expect(await app.savedJournal(tester), hasLength(1));
      await tapVisible(tester, _save);
      expect(await app.savedJournal(tester), hasLength(2));
    });

    testWidgets(
      'a Sabbath draft first saved after midnight uses the actual Save time',
      (tester) async {
        final app = await open(tester, DateTime(2026, 11, 15, 23, 58));
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'My temper.');
        final tappedAt = app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'My temper.',
        );
        await tapVisible(tester, _save);
        final entry = (await app.savedJournal(tester)).single;
        expect(entry.day, const LocalDate(2026, 11, 16));
        expect(entry.createdAtUtc, tappedAt.toUtc());
        expect(entry.utcOffset, tappedAt.timeZoneOffset);
        // No card on a Monday to say so: the page says it.
        expect(find.text(SelfCheckText.saved), findsOneWidget);
        expect(_save, findsNothing);
      },
    );

    testWidgets(
      'a failed first Monday save keeps its actual time through retry',
      (tester) async {
        final journal = TestJournalRepository()..failWrites = true;
        final app = await open(
          tester,
          DateTime(2026, 11, 15, 23, 58),
          journal: journal,
        );
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'My answer from the Sabbath.');
        final tappedAt = app.clock.time = DateTime(2026, 11, 16, 0, 4, 20);
        await backgroundAndResume(tester);
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
        expect(await app.savedJournal(tester), isEmpty);

        app.clock.time = DateTime(2026, 11, 17, 7);
        await backgroundAndResume(tester);
        journal.failWrites = false;
        await tapVisible(tester, _save);
        final entry = (await app.savedJournal(tester)).single;
        expect(entry.day, const LocalDate(2026, 11, 16));
        expect(entry.createdAtUtc, tappedAt.toUtc());
        expect(entry.utcOffset, tappedAt.timeZoneOffset);
        expect(journal.sent.map((change) => change.id).toSet(), hasLength(1));
      },
    );

    testWidgets(
      'crossing midnight still warns about another draft from that Sabbath',
      (tester) async {
        final journal = TestJournalRepository();
        final app = await open(
          tester,
          DateTime(2026, 11, 15, 23, 58),
          journal: journal,
        );
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'A distinct draft.');

        await journal.apply(
          JournalChange.save(
            id: 'other-check',
            ownerId: app.ownerId,
            entryId: 'other-entry',
            source: JournalSource.watch,
            text: 'Already saved on Sunday.',
            at: DateTime(2026, 11, 15, 22),
          ),
        );
        final tappedAt = app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.another);
        expect(journal.attempts, 1);

        app.clock.time = DateTime(2026, 11, 16, 0, 10);
        await tapVisible(tester, _save);
        final entries = await app.savedJournal(tester);
        expect(entries, hasLength(2));
        final newer = entries.firstWhere((entry) => entry.id != 'other-entry');
        expect(newer.day, const LocalDate(2026, 11, 16));
        expect(newer.createdAtUtc, tappedAt.toUtc());
      },
    );

    for (final deleted in [false, true]) {
      testWidgets(
        'Sunday drafts saved Monday and Tuesday share a warning unless first is deleted ($deleted)',
        (tester) async {
          final journal = TestJournalRepository();
          final app = await open(tester, _sunday, journal: journal);
          await tapVisible(tester, _start);
          await typeInto(tester, _box(0), 'Draft from Walk.');
          await openTab(tester, 'Today');
          await openJournal(tester);
          await tapVisible(tester, _start);
          await typeInto(tester, _box(0), 'Draft from Today.');

          final monday = app.clock.time = DateTime(2026, 11, 16, 7, 11);
          await backgroundAndResume(tester);
          await tapVisible(tester, _save);
          final first = (await app.savedJournal(tester)).single;
          expect(first.day, const LocalDate(2026, 11, 16));
          expect(first.createdAtUtc, monday.toUtc());

          final tuesday = app.clock.time = DateTime(2026, 11, 17, 7, 12);
          await backgroundAndResume(tester);
          if (deleted) {
            await journal.apply(
              JournalChange.delete(
                id: 'remove-first',
                ownerId: app.ownerId,
                entryId: first.id,
                at: tuesday,
              ),
            );
          }
          await openTab(tester, 'Walk');
          await tapVisible(tester, _save);
          if (!deleted) {
            expect(find.text(SelfCheckText.another), findsOneWidget);
            expect(await app.savedJournal(tester), hasLength(1));
            expect(
              tester.widget<TextField>(_box(0)).controller!.text,
              'Draft from Walk.',
            );
            await tapVisible(tester, _save);
          }
          final entries = await app.savedJournal(tester);
          expect(entries, hasLength(deleted ? 1 : 2));
          final second = entries.firstWhere((entry) => entry.id != first.id);
          expect(second.day, const LocalDate(2026, 11, 17));
          expect(second.createdAtUtc, tuesday.toUtc());
          expect(second.utcOffset, tuesday.timeZoneOffset);
        },
      );
    }

    testWidgets('a late save association does not carry into a new Sabbath', (
      tester,
    ) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Last week.');
      app.clock.time = DateTime(2026, 11, 16, 7);
      await backgroundAndResume(tester);
      await tapVisible(tester, _save);
      expect(find.text(SelfCheckText.saved), findsOneWidget);
      await systemBack(tester);
      app.clock.time = DateTime(2026, 11, 22, 7);
      await backgroundAndResume(tester);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'This week.');
      await tapVisible(tester, _save);
      expect(find.text(SelfCheckText.another), findsNothing);
      expect(await app.savedJournal(tester), hasLength(2));
    });

    for (final refreshed in [false, true]) {
      testWidgets(
        'a Sabbath draft cleared after midnight can be rewritten and saved (refreshed: $refreshed)',
        (tester) async {
          final app = await open(tester, DateTime(2026, 11, 15, 23, 58));
          await tapVisible(tester, _start);
          await typeInto(tester, _box(0), 'An earlier answer.');
          app.clock.time = DateTime(2026, 11, 16, 0, 4);
          if (refreshed) await backgroundAndResume(tester);
          await typeInto(tester, _box(0), '');
          await backgroundAndResume(tester);
          expect(_save, findsOneWidget);
          await tapVisible(tester, _save);
          expect(tester.widget<Text>(_message).data, SelfCheckText.empty);
          await typeInto(tester, _box(1), 'A rewritten answer.');
          final savedAt = app.clock.time = DateTime(2026, 11, 16, 0, 8);
          await tapVisible(tester, _save);
          final entry = (await app.savedJournal(tester)).single;
          expect(entry.text, contains('A rewritten answer.'));
          expect(entry.text, isNot(contains('An earlier answer.')));
          expect(entry.day, const LocalDate(2026, 11, 16));
          expect(entry.createdAtUtc, savedAt.toUtc());
          expect(entry.utcOffset, savedAt.timeZoneOffset);
        },
      );
    }

    testWidgets(
      'first input after midnight on the still-rendered Sabbath form is not stranded',
      (tester) async {
        final app = await open(tester, DateTime(2026, 11, 15, 23, 58));
        await tapVisible(tester, _start);
        // Midnight passes before the date provider or form has refreshed.
        app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await typeInto(tester, _box(0), 'Written on the visible form.');
        await backgroundAndResume(tester);
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'Written on the visible form.',
        );
        final savedAt = app.clock.time = DateTime(2026, 11, 16, 0, 6);
        await tapVisible(tester, _save);
        final entry = (await app.savedJournal(tester)).single;
        expect(entry.text, contains('Written on the visible form.'));
        expect(entry.day, const LocalDate(2026, 11, 16));
        expect(entry.createdAtUtc, savedAt.toUtc());
      },
    );

    testWidgets(
      'a draft cleared on Sabbath does not keep an unstarted form open',
      (tester) async {
        final app = await open(tester, DateTime(2026, 11, 15, 23, 58));
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Removed before midnight.');
        await typeInto(tester, _box(0), '');
        app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        expect(_save, findsNothing);
        expect(find.text(SelfCheckText.notToday), findsOneWidget);
        expect(await app.savedJournal(tester), isEmpty);
      },
    );

    testWidgets(
      'rewriting after a failed save keeps its first valid tap time',
      (tester) async {
        final journal = TestJournalRepository()..failWrites = true;
        final app = await open(
          tester,
          DateTime(2026, 11, 15, 23, 58),
          journal: journal,
        );
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'First answer.');
        final tappedAt = app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
        await typeInto(tester, _box(0), '');
        await typeInto(tester, _box(0), 'Changed after failure.');
        app.clock.time = DateTime(2026, 11, 16, 0, 9);
        journal.failWrites = false;
        await tapVisible(tester, _save);
        final entry = (await app.savedJournal(tester)).single;
        expect(entry.text, contains('Changed after failure.'));
        expect(entry.createdAtUtc, tappedAt.toUtc());
        expect(entry.day, const LocalDate(2026, 11, 16));
      },
    );

    testWidgets('boxes he never touched are gone once his Sabbath is over', (
      tester,
    ) async {
      final app = await open(tester, DateTime(2026, 11, 15, 23, 58));
      await tapVisible(tester, _start);
      expect(_save, findsOneWidget);
      app.clock.time = DateTime(2026, 11, 16, 0, 4);
      await backgroundAndResume(tester);
      expect(_save, findsNothing);
      expect(find.text(SelfCheckText.notToday), findsOneWidget);
    });

    testWidgets('a first save that failed does not hide that he has saved one '
        'on the other tab since', (tester) async {
      final journal = TestJournalRepository()..failWrites = true;
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'On Walk.');
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.failed);

      journal.failWrites = false;
      await openTab(tester, 'Today');
      await openJournal(tester);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Under Today.');
      await tapVisible(tester, _save);

      await openTab(tester, 'Walk');
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.another);
      expect(await app.savedJournal(tester), hasLength(1));
    });

    testWidgets('where the journal cannot be read again before the save, '
        'nothing is saved unseen: his answers stay, and the next try says '
        'that today\'s is saved already', (tester) async {
      final journal = TestJournalRepository();
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'On Walk.');
      await openTab(tester, 'Today');
      await openJournal(tester);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Under Today.');
      await tapVisible(tester, _save);
      expect(await app.savedJournal(tester), hasLength(1));

      await openTab(tester, 'Walk');
      journal.failReads = true;
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
      expect(tester.widget<TextField>(_box(0)).controller!.text, 'On Walk.');
      expect(journal.sent, hasLength(1));

      journal.failReads = false;
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.another);
      expect(journal.sent, hasLength(1));
    });

    testWidgets('a tap on Save just before midnight is Sunday\'s, also when '
        'the journal answers after it', (tester) async {
      final journal = TestJournalRepository();
      final app = await open(
        tester,
        DateTime(2026, 11, 15, 23, 59),
        journal: journal,
      );
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'My temper.');
      await tester.ensureVisible(_save);
      await tester.pumpAndSettle();
      final gate = journal.readGate = Completer<void>();
      await tester.tap(_save);
      await tester.pump();
      app.clock.time = DateTime(2026, 11, 16, 0, 1);
      journal.readGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(
        (await app.savedJournal(tester)).single.day,
        const LocalDate(2026, 11, 15),
      );
    });

    testWidgets('a held save keeps the civil Sabbath and offset at the tap', (
      tester,
    ) async {
      final journal = TestJournalRepository();
      final instant = DateTime.utc(2026, 11, 15, 23, 30);
      final local = _MovingLocalTime(instant, Duration.zero);
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'My private answer.');
      app.clock.time = local;
      journal.readGate = Completer<void>();
      final gate = journal.readGate!;
      await tapVisible(tester, _save);
      local.offset = const Duration(hours: 1);
      journal.readGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      final entry = (await app.savedJournal(tester)).single;
      expect(entry.day, const LocalDate(2026, 11, 15));
      expect(entry.utcOffset, Duration.zero);
      expect(entry.createdAtUtc, instant);
    });

    testWidgets(
      'a timezone change before retry still checks the original Sabbath',
      (tester) async {
        final journal = TestJournalRepository()..failWrites = true;
        final app = await open(tester, _sunday, journal: journal);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'My private draft.');
        final instant = DateTime.utc(2026, 11, 15, 23, 30);
        final local = _MovingLocalTime(instant, Duration.zero);
        app.clock.time = local;
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.failed);

        journal.failWrites = false;
        await journal.apply(
          JournalChange.save(
            id: 'another-change',
            ownerId: app.ownerId,
            entryId: 'another-entry',
            text: 'Another private draft.',
            at: DateTime(2026, 11, 15, 20),
            source: JournalSource.watch,
          ),
        );
        local.offset = const Duration(hours: 1);
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.another);
        expect(await app.savedJournal(tester), hasLength(1));
        await tapVisible(tester, _save);
        final entry = (await app.savedJournal(
          tester,
        )).firstWhere((entry) => entry.text.contains('My private draft.'));
        expect(entry.day, const LocalDate(2026, 11, 15));
        expect(entry.utcOffset, Duration.zero);
        expect(entry.createdAtUtc, instant);
        expect(journal.sent.first.id, journal.sent.last.id);
      },
    );

    testWidgets('a try that failed on his Sabbath and is made again after '
        'midnight, with one saved on the other tab that day, is not told of '
        '"today"', (tester) async {
      final journal = TestJournalRepository()..failWrites = true;
      final app = await open(
        tester,
        DateTime(2026, 11, 15, 23, 50),
        journal: journal,
      );
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'On Walk.');
      await tapVisible(tester, _save);
      journal.failWrites = false;
      await openTab(tester, 'Today');
      await openJournal(tester);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Under Today.');
      await tapVisible(tester, _save);

      app.clock.time = DateTime(2026, 11, 16, 0, 10);
      await backgroundAndResume(tester);
      await openTab(tester, 'Walk');
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.another);
      expect(find.textContaining('today already'), findsNothing);
    });

    testWidgets('opened by its address before the journal is read, it waits '
        'and then says today\'s is done', (tester) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'My temper.');
      await tapVisible(tester, _save);
      final page = tester.element(find.byType(JournalPage));
      ProviderScope.containerOf(page).invalidate(journalEntriesProvider);
      GoRouter.of(page).go('/walk/be-watchful');
      await tester.pump();
      expect(_save, findsNothing);
      await tester.pumpAndSettle();
      expect(_save, findsNothing);
      expect(find.text(SelfCheckText.doneToday), findsOneWidget);
      expect(await app.savedJournal(tester), hasLength(1));
    });

    testWidgets('a lost save answer retried on Monday keeps the Sunday entry', (
      tester,
    ) async {
      final journal = TestJournalRepository()..throwAfterStoring = true;
      final firstTap = DateTime(2026, 11, 15, 23, 58);
      final app = await open(tester, firstTap, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'My temper.');
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
      final original = (await app.savedJournal(tester)).single;

      app.clock.time = DateTime(2026, 11, 16, 0, 4);
      await backgroundAndResume(tester);
      journal.throwAfterStoring = false;
      await tapVisible(tester, _save);

      expect(find.text(SelfCheckText.saved), findsOneWidget);
      final entry = (await app.savedJournal(tester)).single;
      expect(entry.id, original.id);
      expect(entry.day, const LocalDate(2026, 11, 15));
      expect(entry.createdAtUtc, firstTap.toUtc());
      expect(entry.utcOffset, firstTap.timeZoneOffset);
      expect(journal.sent.last.id, journal.sent.first.id);
    });

    testWidgets(
      'duplicate retry preserves an entry edited after its lost answer',
      (tester) async {
        final journal = TestJournalRepository()..throwAfterStoring = true;
        final app = await open(
          tester,
          DateTime(2026, 11, 15, 23, 58),
          journal: journal,
        );
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'My original answer.');
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
        final original = (await app.savedJournal(tester)).single;
        journal.throwAfterStoring = false;
        await journal.apply(
          JournalChange.save(
            id: 'edit-other-tab',
            ownerId: app.ownerId,
            entryId: original.id,
            text: 'Edited on another tab.',
            source: JournalSource.watch,
            at: DateTime(2026, 11, 16, 0, 1),
            baseRevision: original.revision,
            knownChanges: const {},
          ),
        );
        app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, contains('Save again'));
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'My original answer.',
        );
        expect(
          (await app.savedJournal(tester)).single.text,
          'Edited on another tab.',
        );
        final separateAt = app.clock.time = DateTime(2026, 11, 16, 0, 7);
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.another);
        expect(await app.savedJournal(tester), hasLength(1));
        app.clock.time = DateTime(2026, 11, 16, 0, 8);
        await tapVisible(tester, _save);
        final entries = await app.savedJournal(tester);
        expect(entries, hasLength(2));
        final separate = entries.singleWhere(
          (entry) => entry.id != original.id,
        );
        expect(separate.text, contains('My original answer.'));
        expect(separate.createdAtUtc, separateAt.toUtc());
        expect(
          entries.singleWhere((entry) => entry.id == original.id).text,
          'Edited on another tab.',
        );
      },
    );

    testWidgets(
      'an unreadable duplicate preserves the draft and can be retried',
      (tester) async {
        final journal = _DuplicateReads()..throwAfterStoring = true;
        final app = await open(tester, _sunday, journal: journal);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Keep this answer.');
        await tapVisible(tester, _save);
        final original = (await app.savedJournal(tester)).single;
        journal.throwAfterStoring = false;
        journal.failVerification = true;
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'Keep this answer.',
        );
        expect((await app.savedJournal(tester)).single.id, original.id);
        journal.failVerification = false;
        await tapVisible(tester, _save);
        final saved = (await app.savedJournal(tester)).single;
        expect(saved.id, original.id);
        expect(saved.revision, original.revision);
        expect(saved.createdAtUtc, original.createdAtUtc);
      },
    );

    testWidgets('an edit during duplicate verification is not accepted', (
      tester,
    ) async {
      final journal = _DuplicateReads()..throwAfterStoring = true;
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Draft to preserve.');
      await tapVisible(tester, _save);
      final original = (await app.savedJournal(tester)).single;
      journal.throwAfterStoring = false;
      final gate = journal.verificationGate = Completer<void>();
      await tapVisible(tester, _save);
      expect(journal.verificationStarted.isCompleted, isTrue);
      await journal.apply(
        JournalChange.save(
          id: 'edit-during-verification',
          ownerId: app.ownerId,
          entryId: original.id,
          text: 'Changed while reading.',
          source: JournalSource.watch,
          at: _sunday.add(const Duration(minutes: 1)),
          baseRevision: original.revision,
        ),
      );
      journal.verificationGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
      expect(
        tester.widget<TextField>(_box(0)).controller!.text,
        'Draft to preserve.',
      );
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, contains('Save again'));
      expect(
        (await app.savedJournal(tester)).single.text,
        'Changed while reading.',
      );
    });

    testWidgets('store replacement retires a held duplicate verification', (
      tester,
    ) async {
      final journal = _DuplicateReads()..throwAfterStoring = true;
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Only the first store.');
      await tapVisible(tester, _save);
      final original = (await app.savedJournal(tester)).single;
      journal.throwAfterStoring = false;
      final gate = journal.verificationGate = Completer<void>();
      await tapVisible(tester, _save);
      expect(journal.verificationStarted.isCompleted, isTrue);
      final replacement = testStore();
      expect(replacement.ownerId, app.ownerId);
      final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
      final container = ProviderScope.containerOf(tester.element(_save));
      container.updateOverrides([
        localStoreProvider.overrideWithValue(replacement),
        ...scope.overrides.skip(1),
      ]);
      await tester.pumpAndSettle();
      journal.verificationGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Only the first store.', skipOffstage: false),
        findsNothing,
      );
      expect(find.text('This self-check is no longer open.'), findsOneWidget);
      expect(
        await tester.runAsync(
          () => replacement.journal.watchEntries(replacement.ownerId).first,
        ),
        isEmpty,
      );
      expect(
        (await tester.runAsync(
          () => journal.entry(app.ownerId, original.id),
        ))?.text,
        original.text,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a restored text with a later revision is not the original duplicate',
      (tester) async {
        final journal = TestJournalRepository()..throwAfterStoring = true;
        final app = await open(tester, _sunday, journal: journal);
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Original draft.');
        await tapVisible(tester, _save);
        final original = (await app.savedJournal(tester)).single;
        journal.throwAfterStoring = false;
        for (final (id, text, revision) in [
          ('outside-one', 'Other words.', original.revision),
          ('outside-two', original.text, original.revision + 1),
        ]) {
          await journal.apply(
            JournalChange.save(
              id: id,
              ownerId: app.ownerId,
              entryId: original.id,
              text: text,
              source: JournalSource.watch,
              at: _sunday.add(const Duration(minutes: 1)),
              baseRevision: revision,
            ),
          );
        }
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, contains('Save again'));
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'Original draft.',
        );
        expect(
          (await app.savedJournal(tester)).single.revision,
          original.revision + 2,
        );
      },
    );

    test(
      'a committed duplicate verifies against SQLite millisecond precision',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'fs-self-check-duplicate-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final base = await openLocalStoreIn(directory, background: false);
        final store = LocalStore(
          ownerId: base.ownerId,
          days: base.days,
          journal: _LostAnswerRepository(base.journal),
          settings: base.settings,
          workouts: base.workouts,
          close: base.close,
        );
        final providers = ProviderContainer(
          overrides: [localStoreProvider.overrideWithValue(store)],
        );
        try {
          final subscription = providers.listen(
            journalEntriesProvider,
            (_, _) {},
          );
          final actions = providers.read(journalActionsProvider);
          final at = JournalMoment.capture(
            DateTime(2026, 11, 15, 23, 58, 2, 123, 456),
          );
          Future<SelfCheckSave> save(Set<String> known) =>
              actions.saveSelfCheck(
                store: store,
                isCurrent: () => true,
                changeId: 'retry-change',
                entryId: 'retry-entry',
                text: SelfCheck.entryText(['A precise answer.', '', ''])!,
                at: at,
                sabbath: const LocalDate(2026, 11, 15),
                knownChanges: known,
                confirmedAnother: false,
              );
          expect(await save({}), SelfCheckSave.failed);
          expect(await save({'retry-change'}), SelfCheckSave.saved);
          final entry = (await store.journal.entry(
            store.ownerId,
            'retry-entry',
          ))!;
          expect(
            entry.createdAtUtc.millisecondsSinceEpoch,
            at.utc.millisecondsSinceEpoch,
          );
          expect(entry.revision, 1);
          subscription.close();
        } finally {
          providers.dispose();
          await store.close();
        }
      },
    );

    testWidgets(
      'Save again after deleting a Sunday entry uses the Monday tap',
      (tester) async {
        final journal = TestJournalRepository()..throwAfterStoring = true;
        final app = await open(
          tester,
          DateTime(2026, 11, 15, 23, 58),
          journal: journal,
        );
        await tapVisible(tester, _start);
        const answer = 'My temper.';
        await typeInto(tester, _box(0), answer);
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
        final original = (await app.savedJournal(tester)).single;
        expect(original.day, const LocalDate(2026, 11, 15));
        journal.throwAfterStoring = false;

        app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        await openTab(tester, 'Today');
        await openJournal(tester);
        await tapVisible(
          tester,
          find.byKey(ValueKey<String>('fs-journal-entry-${original.id}')),
        );
        await tapVisible(tester, entryDelete);
        await tapVisible(tester, entryDelete);
        expect(await app.savedJournal(tester), isEmpty);

        await openTab(tester, 'Walk');
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, contains('Save again'));
        expect(tester.widget<TextField>(_box(0)).controller!.text, answer);
        expect(journal.sent.last.id, journal.sent.first.id);
        expect(await app.savedJournal(tester), isEmpty);

        final separateTap = app.clock.time = DateTime(2026, 11, 16, 0, 11, 20);
        await tapVisible(tester, _save);
        final separate = (await app.savedJournal(tester)).single;
        expect(separate.id, isNot(original.id));
        expect(separate.text, original.text);
        expect(separate.day, const LocalDate(2026, 11, 16));
        expect(separate.createdAtUtc, separateTap.toUtc());
        expect(separate.utcOffset, separateTap.timeZoneOffset);
      },
    );

    testWidgets(
      'rewriting an obsolete failed save creates a new entry at its new tap',
      (tester) async {
        final journal = TestJournalRepository()..throwAfterStoring = true;
        final app = await open(
          tester,
          DateTime(2026, 11, 15, 23, 58),
          journal: journal,
        );
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'Original answer.');
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
        final original = (await app.savedJournal(tester)).single;
        journal.throwAfterStoring = false;
        app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        await journal.apply(
          JournalChange.delete(
            id: 'remove-obsolete',
            ownerId: app.ownerId,
            entryId: original.id,
            at: app.clock.time,
          ),
        );
        await tapVisible(tester, _save);
        expect(tester.widget<Text>(_message).data, contains('Save again'));
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'Original answer.',
        );
        await typeInto(tester, _box(0), '');
        await typeInto(tester, _box(0), 'A separate answer.');
        final tappedAt = app.clock.time = DateTime(2026, 11, 16, 0, 11, 20);
        await tapVisible(tester, _save);
        final separate = (await app.savedJournal(tester)).single;
        expect(separate.id, isNot(original.id));
        expect(separate.text, contains('A separate answer.'));
        expect(separate.text, isNot(contains('Original answer.')));
        expect(separate.day, const LocalDate(2026, 11, 16));
        expect(separate.createdAtUtc, tappedAt.toUtc());
        expect(separate.utcOffset, tappedAt.timeZoneOffset);
      },
    );

    testWidgets('it follows the rest day of his plan, not Sunday', (
      tester,
    ) async {
      final app = await open(
        tester,
        DateTime(2026, 11, 21, 9),
        restWeekday: DateTime.saturday,
      );
      expect(_card, findsOneWidget);
      app.clock.time = DateTime(2026, 11, 22, 9);
      await backgroundAndResume(tester);
      expect(_card, findsNothing);
    });

    testWidgets('a workout day trade does not move the weekly Sabbath', (
      tester,
    ) async {
      final app = await open(tester, _sunday);
      const monday = LocalDate(2026, 11, 9);
      final workouts = app.store.workouts;
      final plan = (await tester.runAsync(
        () => workouts.watchPlan(app.ownerId).first,
      ))!;
      final trade = WeekOrder.planned(
        monday,
        plan,
      ).trade(monday, monday.addDays(1));
      expect(
        await workouts.changeWeekOrder(
          app.ownerId,
          monday,
          (_, _) => trade,
          seen: WeekSeen(plan, null),
        ),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(_start, findsOneWidget);
    });

    testWidgets('closing an unsaved form discards its answers', (tester) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'Unsaved private draft.');
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-self-check-close')),
      );
      await tapVisible(tester, _start);
      expect(tester.widget<TextField>(_box(0)).controller!.text, isEmpty);
      expect(await app.savedJournal(tester), isEmpty);
    });

    for (final writing in [false, true]) {
      testWidgets(
        'owner change hides the draft and ignores its pending result (writing: $writing)',
        (tester) async {
          final journal = TestJournalRepository();
          final original = testStore(journal: journal);
          final replacement = LocalStore.inMemory(ownerId: 'replacement');
          final clock = TestClock(_sunday);
          var id = 0;
          String nextId() => 'self-check-${++id}';
          var returned = 0;
          Widget screen(LocalStore store) => ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(store),
              clockProvider.overrideWithValue(clock),
              eventIdProvider.overrideWithValue(nextId),
              sabbathOnProvider(LocalDate.of(_sunday)).overrideWithValue(true),
            ],
            child: MaterialApp(
              theme: FsTheme.dark,
              home: Scaffold(body: SelfCheckPage(onDone: () => returned++)),
            ),
          );
          await tester.pumpWidget(screen(original));
          await tester.pumpAndSettle();
          await typeInto(tester, _box(0), 'Private owner draft.');
          final gate = Completer<void>();
          if (writing) {
            journal.gate = gate;
          } else {
            journal.readGate = gate;
          }
          await tapVisible(tester, _save);
          expect(journal.attempts, writing ? 1 : 0);
          await tester.pumpWidget(screen(replacement));
          await tester.pumpAndSettle();
          expect(_box(0), findsNothing);
          expect(_save, findsNothing);
          journal.gate = null;
          journal.readGate = null;
          gate.complete();
          await tester.pumpAndSettle();
          expect(returned, 0);
          expect(
            await tester.runAsync(
              () => replacement.journal.watchEntries(replacement.ownerId).first,
            ),
            isEmpty,
          );
          expect(journal.attempts, writing ? 1 : 0);
        },
      );
    }

    testWidgets('a man with no plan yet sees no card, and none is made', (
      tester,
    ) async {
      final app = await open(tester, _sunday, withPlan: false);
      expect(_card, findsNothing);
      final plan = await tester.runAsync(
        () => app.store.workouts.watchPlan(app.ownerId).first,
      );
      expect(plan, isNull);
    });

    testWidgets('last week\'s does not make this week\'s done', (tester) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(1), 'My phone.');
      await tapVisible(tester, _save);
      expect(_start, findsNothing);
      app.clock.time = DateTime(2026, 11, 22, 9);
      await backgroundAndResume(tester);
      expect(_start, findsOneWidget);
    });

    testWidgets('if he deletes the entry the card is there to start again', (
      tester,
    ) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(1), 'My phone.');
      await tapVisible(tester, _save);
      final id = (await app.savedJournal(tester)).single.id;
      await tapVisible(
        tester,
        find.byKey(ValueKey<String>('fs-journal-entry-$id')),
      );
      await tapVisible(tester, entryDelete);
      await tapVisible(tester, entryDelete);
      expect(_start, findsOneWidget);
    });

    testWidgets('with nothing answered it saves nothing and says so', (
      tester,
    ) async {
      final app = await open(tester, _sunday);
      await tapVisible(tester, _start);
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.empty);
      expect(await app.savedJournal(tester), isEmpty);
    });

    testWidgets('a save that fails keeps his answers, and retries make one '
        'entry', (tester) async {
      final journal = TestJournalRepository()..failWrites = true;
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'My temper.');
      await tapVisible(tester, _save);
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
      expect(tester.widget<TextField>(_box(0)).controller!.text, 'My temper.');
      expect(journal.sent.map((c) => c.id).toSet(), hasLength(1));

      journal.failWrites = false;
      await tapVisible(tester, _save);
      expect(find.byType(JournalPage), findsOneWidget);
      expect(await app.savedJournal(tester), hasLength(1));
    });

    testWidgets('he cannot leave while the save is on its way', (tester) async {
      final journal = TestJournalRepository()..gate = Completer<void>();
      await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'My temper.');
      await tester.ensureVisible(_save);
      await tester.pumpAndSettle();
      final close = tester
          .widget<FsButton>(
            find.byKey(const ValueKey<String>('fs-self-check-close')),
          )
          .onPressed!;
      await tester.tap(_save);
      close();
      await tester.pump();
      await systemBack(tester);
      expect(find.byType(SelfCheckPage), findsOneWidget);
      journal.gate!.complete();
      journal.gate = null;
      await tester.pumpAndSettle();
      expect(find.byType(JournalPage), findsOneWidget);
    });

    testWidgets('the boxes ask the keyboard not to learn from what he types', (
      tester,
    ) async {
      await open(tester, _sunday);
      await tapVisible(tester, _start);
      for (var i = 0; i < SelfCheck.questions.length; i++) {
        expect(
          tester.widget<TextField>(_box(i)).enableIMEPersonalizedLearning,
          isFalse,
        );
      }
    });

    testWidgets('a screen reader hears each question as its box, and what '
        'Start starts', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, _sunday);
      expect(
        tester.getSemantics(_start),
        isSemantics(label: 'Start the Sabbath self-check', isButton: true),
      );
      await tapVisible(tester, _start);
      for (final question in SelfCheck.questions) {
        expect(find.bySemanticsLabel(question), findsOneWidget);
      }
      await typeInto(tester, _box(0), 'My temper.');
      await tapVisible(tester, _save);
      expect(
        tester.getSemantics(_state),
        isSemantics(
          label: 'Done today. Saved to your journal.',
          isLiveRegion: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('it fits the smallest iPhone at its largest text', (
      tester,
    ) async {
      final app = await open(
        tester,
        _sunday,
        size: const Size(375, 667),
        textScale: 3.12,
      );
      await tapVisible(tester, _start);
      await typeInto(tester, _box(2), 'In my son, who forgave me.');
      await tapVisible(tester, _save);
      expect(tester.takeException(), isNull);
      expect(await app.savedJournal(tester), hasLength(1));
    });
  });
}
