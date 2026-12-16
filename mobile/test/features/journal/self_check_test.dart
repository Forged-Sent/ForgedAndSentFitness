import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/journal/domain/self_check.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart'
    show journalEntriesProvider;
import 'package:forged_and_sent/src/features/journal/presentation/self_check_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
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

  group('on his Sabbath (built on choice A of the open record '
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

    testWidgets('the card opens three questions; his answers are one private '
        'entry, and the card then says it is done', (tester) async {
      final app = await open(tester, _sunday);
      expect(
        tester.getBottomLeft(_card).dy,
        lessThan(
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
      // Choice A: there is no way to send it anywhere.
      expect(
        find.textContaining(RegExp('share', caseSensitive: false)),
        findsOneWidget,
      );
      expect(find.textContaining('never shared'), findsOneWidget);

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

      // After a restart it is still done; he can open the entry.
      await relaunchApp(tester, app);
      await openTab(tester, 'Walk');
      expect(_card, findsOneWidget);
      expect(_start, findsNothing);
      await tapVisible(
        tester,
        find.byKey(ValueKey<String>('fs-journal-entry-${entry.id}')),
      );
      expect(find.byType(JournalEntryPage), findsOneWidget);
      expect(find.text(SelfCheck.prompt), findsOneWidget);
    });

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

    testWidgets(
      'his answers stay past midnight, and the entry is of the day he '
      'saves it',
      (tester) async {
        final app = await open(tester, DateTime(2026, 11, 15, 23, 58));
        await tapVisible(tester, _start);
        await typeInto(tester, _box(0), 'My temper.');
        app.clock.time = DateTime(2026, 11, 16, 0, 4);
        await backgroundAndResume(tester);
        expect(
          tester.widget<TextField>(_box(0)).controller!.text,
          'My temper.',
        );
        await tapVisible(tester, _save);
        final entry = (await app.savedJournal(tester)).single;
        expect(entry.day, const LocalDate(2026, 11, 16));
        // No card on a Monday to say so: the page says it.
        expect(find.text(SelfCheckText.saved), findsOneWidget);
        expect(_save, findsNothing);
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

    testWidgets('a save stored after all, its answer lost, is one entry', (
      tester,
    ) async {
      final journal = TestJournalRepository()..throwAfterStoring = true;
      final app = await open(tester, _sunday, journal: journal);
      await tapVisible(tester, _start);
      await typeInto(tester, _box(0), 'My temper.');
      await tapVisible(tester, _save);
      expect(tester.widget<Text>(_message).data, SelfCheckText.failed);
      journal.throwAfterStoring = false;
      await tapVisible(tester, _save);
      expect(find.byType(JournalPage), findsOneWidget);
      expect(await app.savedJournal(tester), hasLength(1));
    });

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
      await tester.tap(_save);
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
