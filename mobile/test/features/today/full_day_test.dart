import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/full_day.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

final Finder _dialog = find.byKey(const ValueKey<String>('fs-full-day-dialog'));
final Finder _close = find.byKey(const ValueKey<String>('fs-full-day-close'));
final Finder _line = find.byKey(
  const ValueKey<String>('fs-full-day'),
  skipOffstage: false,
);

void main() {
  setUpAll(loadAppFonts);

  final library = loadBundledLibrary();

  /// A member whose plan starts on Monday, November 9, 2026: he lifts on
  /// Monday, Wednesday and Friday, and Sunday is his rest day.
  Future<AppHarness> pumpOn(
    WidgetTester tester,
    DateTime time, {
    Size size = phone,
    double textScale = 1,
    SettingsRepository? settings,
    TestDayRepository? days,
  }) async {
    final store = testStore(settings: settings, days: days);
    await tester.runAsync(
      () => store.workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
      ),
    );
    return pumpApp(
      tester,
      store: store,
      clock: TestClock(time),
      size: size,
      textScale: textScale,
    );
  }

  /// Finishes today's workout in the store, as Train does.
  Future<void> finishWorkout(WidgetTester tester, AppHarness app) async {
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await tester.runAsync(() async {
      final session = await app.store.workouts.readSession(
        app.ownerId,
        LocalDate.of(app.clock.time),
      );
      await app.store.workouts.finishSession(session!.id, app.clock.time);
    });
    await tester.pumpAndSettle();
  }

  group('the lines of a full day', () {
    test('each has a verse the app bundles, in the BSB and in the ESV', () {
      for (final said in fullDayLines) {
        final reading = library.withVerse(said.reference);
        expect(reading, isNotNull, reason: said.reference);
        expect(reading!.bsbText, isNotEmpty);
        expect(reading.esvText, isNotNull, reason: said.reference);
      }
    });

    test('go round, one a day, the same one all day', () {
      const first = LocalDate(2026, 11, 15);
      final five = <String>{
        for (var i = 0; i < fullDayLines.length; i++)
          fullDayLineFor(first.addDays(i)).reference,
      };
      expect(five, hasLength(fullDayLines.length));
      expect(
        fullDayLineFor(first.addDays(fullDayLines.length)),
        fullDayLineFor(first),
      );
    });
  });

  test('December 31 and January 1 never share a line', () {
    for (final year in <int>[2027, 2028, 2029]) {
      expect(
        fullDayLineFor(LocalDate(year, 12, 31)),
        isNot(fullDayLineFor(LocalDate(year + 1, 1, 1))),
        reason: '$year',
      );
    }
  });

  group('a full day (choice A of the decision '
      '2026-12-06-today-mission-complete)', () {
    final sunday = DateTime(2026, 11, 15, 9);
    final day = LocalDate.of(sunday);

    testWidgets('a full-day offer cannot cross a store replacement', (
      tester,
    ) async {
      final settings = _SlowSettings()..gate = Completer<void>();
      try {
        await pumpOn(tester, sunday, settings: settings);
        await completeDevotional(tester);
        expect(_dialog, findsNothing);

        final replacement = testStore();
        await replacement.workouts.ensurePlan(
          replacement.ownerId,
          () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
        );
        await replacement.days.record(
          CompletionEvent.complete(
            id: eid('amen-B'),
            ownerId: replacement.ownerId,
            item: DayItems.devotional,
            tappedAt: sunday,
          ),
        );
        await replacement.settings.markFullDayShown(day);
        await pumpApp(tester, store: replacement, clock: TestClock(sunday));
        expect(_line, findsOneWidget);
        expect(_dialog, findsNothing);

        settings.gate!.complete();
        await tester.pumpAndSettle();
        expect(_dialog, findsNothing);
      } finally {
        if (!settings.gate!.isCompleted) settings.gate!.complete();
      }
    });

    testWidgets('the open Full Day dialog closes on store replacement', (
      tester,
    ) async {
      final first = await pumpOn(tester, sunday);
      await completeDevotional(tester);
      expect(_dialog, findsOneWidget);
      expect(await first.store.settings.fullDayShownOn(day), isTrue);

      final replacement = testStore();
      final second = await pumpApp(
        tester,
        store: replacement,
        clock: TestClock(sunday),
      );
      expect(second.ownerId, first.ownerId);
      expect(_dialog, findsNothing);
      expect(await replacement.settings.fullDayShownOn(day), isFalse);
    });

    testWidgets(
      'a Full Day dialog retiring during its exit hides immediately',
      (tester) async {
        await pumpOn(tester, sunday);
        await completeDevotional(tester);
        expect(_dialog, findsOneWidget);
        await tester.tap(_close);
        await tester.pump();
        expect(_dialog, findsOneWidget);

        final scope = tester.widget<ProviderScope>(
          find.byType(ProviderScope).first,
        );
        final replacement = testStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(replacement),
              ...scope.overrides.skip(1),
            ],
            child: scope.child,
          ),
        );
        expect(_dialog, findsNothing);
        expect(await replacement.settings.fullDayShownOn(day), isFalse);
        await tester.pumpAndSettle();
      },
    );

    testWidgets('on a rest day Amen alone makes it: the line under the boxes, '
        'and once a dialog with a line and its verse', (tester) async {
      final app = await pumpOn(tester, sunday);
      expect(_line, findsNothing);
      expect(_dialog, findsNothing);

      await openDevotional(tester);
      await scrollReaderToEnd(tester);
      await tester.tap(amenButton);
      while (_dialog.evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      // Coming up, not yet whole: not remembered as shown.
      expect(await app.store.settings.fullDayShownOn(day), isFalse);
      await tester.pumpAndSettle();
      expect(await app.store.settings.fullDayShownOn(day), isTrue);

      expect(find.byType(TodayPage), findsOneWidget);
      expect(_dialog, findsOneWidget);
      final said = fullDayLineFor(const LocalDate(2026, 11, 15));
      final verse = library.withVerse(said.reference)!;
      expect(find.text(said.line), findsOneWidget);
      expect(find.textContaining(verse.bsbText), findsOneWidget);
      expect(find.text(ScriptureNotices.bsb), findsOneWidget);
      expect(find.text(ScriptureNotices.esv), findsNothing);

      await tapVisible(tester, _close);
      expect(_dialog, findsNothing);
      expect(_line, findsOneWidget);
      // The words of the decision record.
      expect(tester.widget<Text>(_line).data, 'Every box checked today.');
    });

    testWidgets('the ESV tab shows the ESV with Crossway\'s notice (Q7)', (
      tester,
    ) async {
      await pumpOn(tester, sunday);
      await completeDevotional(tester);
      final said = fullDayLineFor(const LocalDate(2026, 11, 15));
      final verse = library.withVerse(said.reference)!;

      await tapVisible(
        tester,
        find.descendant(of: _dialog, matching: find.text('ESV')),
      );
      expect(find.textContaining(verse.esvText!), findsOneWidget);
      expect(find.text(ScriptureNotices.esv), findsOneWidget);
      expect(find.text(ScriptureNotices.bsb), findsNothing);
    });

    testWidgets('the dialog is not shown again that day: not after an undo '
        'and Amen again, and not after closing the app', (tester) async {
      final app = await pumpOn(tester, sunday);
      await completeDevotional(tester);
      await tapVisible(tester, _close);

      await openDevotional(tester);
      await tapVisible(tester, amenButton);
      await systemBack(tester);
      expect(_line, findsNothing);
      await completeDevotional(tester);
      expect(_dialog, findsNothing);
      expect(_line, findsOneWidget);

      final again = await relaunchApp(tester, app);
      expect(_dialog, findsNothing);
      expect(_line, findsOneWidget);

      // The next full day has its own.
      again.clock.time = DateTime(2026, 11, 22, 9);
      await backgroundAndResume(tester);
      expect(_line, findsNothing);
      await tester.runAsync(
        () => again.store.days.record(
          CompletionEvent.complete(
            id: eid('next-sunday'),
            ownerId: again.ownerId,
            item: DayItems.devotional,
            tappedAt: again.clock.time,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_dialog, findsOneWidget);
    });

    testWidgets('nor when the phone\'s date goes on to another full day and '
        'back again, also after closing the app', (tester) async {
      final app = await pumpOn(tester, sunday);
      await completeDevotional(tester);
      await tapVisible(tester, _close);
      final next = DateTime(2026, 11, 22, 9);
      app.clock.time = next;
      await backgroundAndResume(tester);
      await tester.runAsync(
        () => app.store.days.record(
          CompletionEvent.complete(
            id: eid('next-sunday'),
            ownerId: app.ownerId,
            item: DayItems.devotional,
            tappedAt: next,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapVisible(tester, _close);

      app.clock.time = sunday;
      await backgroundAndResume(tester);
      expect(_line, findsOneWidget);
      expect(_dialog, findsNothing);
      await relaunchApp(tester, app);
      expect(_line, findsOneWidget);
      expect(_dialog, findsNothing);
    });

    testWidgets('closed while it is still coming up, it has had its time that '
        'day: it does not come again after the app is closed', (tester) async {
      final app = await pumpOn(tester, sunday);
      await openDevotional(tester);
      await scrollReaderToEnd(tester);
      await tester.tap(amenButton);
      while (_dialog.evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(await app.store.settings.fullDayShownOn(day), isFalse);
      await systemBack(tester);
      expect(_dialog, findsNothing);

      await relaunchApp(tester, app);
      expect(_dialog, findsNothing);
      expect(_line, findsOneWidget);
    });

    testWidgets('on a lifting day it takes the workout too, and the dialog '
        'waits until he is back on Today', (tester) async {
      final app = await pumpOn(tester, liftingEvening);
      await completeDevotional(tester);
      expect(_dialog, findsNothing);
      expect(_line, findsNothing);

      await finishWorkout(tester, app);
      expect(lockedSummary, findsOneWidget);
      expect(_dialog, findsNothing);

      await openTab(tester, 'Today');
      expect(_dialog, findsOneWidget);
      await tapVisible(tester, _close);
      expect(_line, findsOneWidget);
    });

    testWidgets('a full day changes no count: the ring still counts every '
        'box on the list', (tester) async {
      await pumpOn(tester, sunday);
      await completeDevotional(tester);
      await tapVisible(tester, _close);
      await scrollTodayToTop(tester);
      expect(find.text('1/6'), findsOneWidget);
      expect(find.text('1 DAY'), findsOneWidget);
    });

    testWidgets('if he goes to another tab before the dialog is ready, it '
        'does not open there, and comes when he is back', (tester) async {
      final settings = _SlowSettings();
      final app = await pumpOn(tester, sunday, settings: settings);
      settings.gate = Completer<void>();
      await tester.runAsync(
        () => app.store.days.record(
          CompletionEvent.complete(
            id: eid('amen'),
            ownerId: app.ownerId,
            item: DayItems.devotional,
            tappedAt: sunday,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);

      await openTab(tester, 'Train');
      settings.gate!.complete();
      settings.gate = null;
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(await settings.fullDayShownOn(day), isFalse);

      await openTab(tester, 'Today');
      expect(_dialog, findsOneWidget);
      expect(await settings.fullDayShownOn(day), isTrue);
    });

    testWidgets('nor when the answer comes in the very moment he taps '
        'another tab', (tester) async {
      final settings = _SlowSettings();
      final app = await pumpOn(tester, sunday, settings: settings);
      settings.gate = Completer<void>();
      await tester.runAsync(
        () => app.store.days.record(
          CompletionEvent.complete(
            id: eid('amen'),
            ownerId: app.ownerId,
            item: DayItems.devotional,
            tappedAt: sunday,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(tab('Train'));
      settings.gate!.complete();
      settings.gate = null;
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(await settings.fullDayShownOn(day), isFalse);
    });

    testWidgets('if a new day is full by the time the answer for the last one '
        'comes, the new day has its dialog', (tester) async {
      final settings = _SlowSettings();
      final app = await pumpOn(tester, sunday, settings: settings);
      settings.gate = Completer<void>();
      final next = DateTime(2026, 11, 22, 9);
      for (final time in <DateTime>[sunday, next]) {
        app.clock.time = time;
        await backgroundAndResume(tester);
        await tester.runAsync(
          () => app.store.days.record(
            CompletionEvent.complete(
              id: eid('amen-${time.day}'),
              ownerId: app.ownerId,
              item: DayItems.devotional,
              tappedAt: time,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }
      expect(_line, findsOneWidget);
      expect(_dialog, findsNothing);
      settings.gate!.complete();
      settings.gate = null;
      await tester.pumpAndSettle();
      expect(_dialog, findsOneWidget);
      expect(
        find.text(fullDayLineFor(LocalDate.of(next)).line),
        findsOneWidget,
      );
      expect(await settings.fullDayShownOn(LocalDate.of(next)), isTrue);
      expect(await settings.fullDayShownOn(day), isFalse);
    });

    testWidgets('while it cannot be read whether it was shown, it does not '
        'come; it is asked again when he is back on Today', (tester) async {
      final settings = _UnreadSettings();
      await settings.markFullDayShown(day);
      final app = await pumpOn(tester, sunday, settings: settings);
      await completeDevotional(tester);
      expect(_line, findsOneWidget);
      expect(_dialog, findsNothing);

      settings.unread = false;
      await openTab(tester, 'Train');
      await openTab(tester, 'Today');
      expect(_dialog, findsNothing);

      // The next full day it cannot be read, and then it can.
      settings.unread = true;
      app.clock.time = DateTime(2026, 11, 22, 9);
      await backgroundAndResume(tester);
      await completeDevotional(tester);
      expect(_dialog, findsNothing);
      settings.unread = false;
      await openTab(tester, 'Train');
      await openTab(tester, 'Today');
      expect(_dialog, findsOneWidget);
    });

    testWidgets('an undo while the answer is on its way: no dialog for a day '
        'that is no longer full, also before Today has heard of the undo', (
      tester,
    ) async {
      final settings = _SlowSettings();
      final days = _SlowDays();
      final app = await pumpOn(tester, sunday, settings: settings, days: days);
      Future<void> store(CompletionEvent event) async {
        await tester.runAsync(() => app.store.days.record(event));
        await tester.pumpAndSettle();
      }

      CompletionEvent amen(String id) => CompletionEvent.complete(
        id: eid(id),
        ownerId: app.ownerId,
        item: DayItems.devotional,
        tappedAt: sunday,
      );

      settings.gate = Completer<void>();
      await store(amen('amen'));
      expect(_line, findsOneWidget);
      expect(_dialog, findsNothing);

      final record = await app.savedDay(tester, day);
      days.gate = Completer<void>();
      await store(
        CompletionEvent.undo(
          id: eid('undo'),
          ownerId: app.ownerId,
          item: DayItems.devotional,
          day: day,
          completion: record.items[DayItems.devotional]!,
          tappedAt: sunday,
        ),
      );
      settings.gate!.complete();
      settings.gate = null;
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      days.gate!.complete();
      days.gate = null;
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(_line, findsNothing);
      expect(await settings.fullDayShownOn(day), isFalse);

      // Its dialog is still to come, when the day is full again.
      await store(amen('amen-again'));
      expect(_dialog, findsOneWidget);
    });

    testWidgets('it never opens for a day that is over', (tester) async {
      final settings = _SlowSettings();
      final app = await pumpOn(tester, sunday, settings: settings);
      settings.gate = Completer<void>();
      await tester.runAsync(
        () => app.store.days.record(
          CompletionEvent.complete(
            id: eid('amen'),
            ownerId: app.ownerId,
            item: DayItems.devotional,
            tappedAt: sunday,
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Midnight passes, and the page has not heard of it yet.
      app.clock.time = DateTime(2026, 11, 16);
      settings.gate!.complete();
      settings.gate = null;
      await tester.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(await settings.fullDayShownOn(day), isFalse);
    });

    testWidgets('the app closed between the last box and Today: the dialog '
        'comes when it is opened again', (tester) async {
      final app = await pumpOn(tester, liftingEvening);
      await completeDevotional(tester);
      await finishWorkout(tester, app);
      expect(_dialog, findsNothing);
      await relaunchApp(tester, app);
      expect(_dialog, findsOneWidget);
    });

    testWidgets('if it cannot be remembered, the dialog is shown all the same '
        'and once', (tester) async {
      final store = testStore(settings: _ForgetfulSettings());
      await tester.runAsync(
        () => store.workouts.ensurePlan(
          store.ownerId,
          () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
        ),
      );
      await pumpApp(tester, store: store, clock: TestClock(sunday));
      await completeDevotional(tester);
      expect(_dialog, findsOneWidget);
      await tapVisible(tester, _close);
      await openTab(tester, 'Train');
      await openTab(tester, 'Today');
      expect(_dialog, findsNothing);
    });

    testWidgets('on the smallest iPhone at its largest text the dialog '
        'scrolls to its button', (tester) async {
      final app = await pumpOn(
        tester,
        sunday,
        size: const Size(375, 667),
        textScale: 3.12,
      );
      // Checked in the store, as the long reading is not what is looked at.
      await tester.runAsync(
        () => app.store.days.record(
          CompletionEvent.complete(
            id: eid('amen'),
            ownerId: app.ownerId,
            item: DayItems.devotional,
            tappedAt: sunday,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_dialog, findsOneWidget);
      await tapVisible(tester, _close);
      expect(_dialog, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Settings whose day of the last dialog is read only once [gate] opens.
class _SlowSettings extends MemorySettingsRepository {
  Completer<void>? gate;

  @override
  Future<bool> fullDayShownOn(LocalDate day) async {
    await gate?.future;
    return super.fullDayShownOn(day);
  }
}

/// Days whose changes are heard of only once [gate] opens.
class _SlowDays extends TestDayRepository {
  Completer<void>? gate;

  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) =>
      super.watchDay(ownerId, day).asyncMap((DayRecord record) async {
        await gate?.future;
        return record;
      });
}

/// Settings that cannot say whether the dialog was shown, while [unread].
class _UnreadSettings extends MemorySettingsRepository {
  bool unread = true;

  @override
  Future<bool> fullDayShownOn(LocalDate day) async => unread
      ? throw StateError('The test refused this read.')
      : super.fullDayShownOn(day);
}

/// Settings that cannot keep the day the dialog was shown.
class _ForgetfulSettings extends MemorySettingsRepository {
  @override
  Future<void> markFullDayShown(LocalDate day) async =>
      throw StateError('The test refused this save.');
}
