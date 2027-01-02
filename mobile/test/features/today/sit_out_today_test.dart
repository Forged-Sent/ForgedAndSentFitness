import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/features/today/data/personal_habits_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/personal_habit.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/sit_out.dart';
import 'package:forged_and_sent/src/features/today/presentation/sit_out_control.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_view_model.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

const _date = LocalDate(2026, 12, 28);

Finder _key(String value) => find.byKey(ValueKey<String>(value));
final _start = _key('fs-sit-out-start');
final _startConfirm = _key('fs-sit-out-confirm');
final _return = _key('fs-sit-out-back');
final _returnConfirm = _key('fs-sit-out-back-confirm');
final _retry = _key('fs-sit-out-retry');

DateTime _morning(LocalDate day) => DateTime(day.year, day.month, day.day, 8);

Future<void> _showControl(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 150, scrollable: todayScrollable);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> _tapControl(WidgetTester tester, Finder target) async {
  await _showControl(tester, target);
  await tapVisible(tester, target);
}

Future<void> _advance(
  WidgetTester tester,
  TestClock clock,
  LocalDate day,
) async {
  clock.time = _morning(day);
  ProviderScope.containerOf(
    tester.element(find.byType(TodayPage)),
  ).read(todayDateProvider.notifier).refresh();
  await tester.pumpAndSettle();
}

Future<void> _startSitOut(WidgetTester tester) async {
  await _tapControl(tester, _start);
  await tapVisible(tester, _startConfirm);
}

Future<void> _returnEarly(WidgetTester tester) async {
  await _tapControl(tester, _return);
  await tapVisible(tester, _returnConfirm);
}

Future<SitOutHistory> _history(WidgetTester tester, LocalStore store) async =>
    (await tester.runAsync(
      () => store.settings.watchSitOutHistory(store.ownerId).first,
    ))!;

LocalStore _anotherOwner(LocalStore first) => LocalStore(
  ownerId: 'another-local-owner',
  days: first.days,
  journal: first.journal,
  settings: first.settings,
  workouts: first.workouts,
  close: first.close,
);

class _SitOutSettings extends MemorySettingsRepository {
  _SitOutSettings() : super(firstOrdersGone: true);

  bool failRead = false;
  bool failSave = false;
  Completer<void>? saveGate;
  String? waitingOwner;
  Completer<void>? readGate;

  @override
  Stream<SitOutHistory> watchSitOutHistory(String ownerId) => failRead
      ? Stream.error(StateError('Test read failure.'))
      : super.watchSitOutHistory(ownerId).asyncMap((history) async {
          if (ownerId == waitingOwner) await readGate?.future;
          return history;
        });

  @override
  Future<bool> changeSitOutHistory(
    String ownerId,
    SitOutHistory? Function(SitOutHistory current) change,
  ) async {
    await saveGate?.future;
    if (failSave) throw StateError('Test save failure.');
    return super.changeSitOutHistory(ownerId, change);
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets(
    'sit-out and early return preserve private habit checks and ring',
    (tester) async {
      final habits = MemoryPersonalHabitsRepository();
      await habits.saveName(
        HabitSlot.first,
        expectedId: null,
        newId: 'habit',
        name: 'Read',
      );
      await habits.setChecked(HabitSlot.first, 'habit', _date, checked: true);
      final base = testStore(settings: _SitOutSettings());
      final store = LocalStore(
        ownerId: base.ownerId,
        days: base.days,
        journal: base.journal,
        settings: base.settings,
        workouts: base.workouts,
        personalHabits: habits,
        close: base.close,
      );
      await pumpApp(tester, store: store, clock: TestClock(_morning(_date)));
      final before = tester.widget<FsProgressRing>(find.byType(FsProgressRing));
      expect(before.done, 1);
      final total = before.total;
      await _startSitOut(tester);
      await scrollTodayToTop(tester);
      final during = tester.widget<FsProgressRing>(find.byType(FsProgressRing));
      expect((during.done, during.total), (1, total));
      await _returnEarly(tester);
      await scrollTodayToTop(tester);
      final after = tester.widget<FsProgressRing>(find.byType(FsProgressRing));
      expect((after.done, after.total), (1, total));
      expect(
        (await tester.runAsync(
          () => habits.watch().first,
        ))![HabitSlot.first]!.checkedOn(_date),
        isTrue,
      );
    },
  );

  testWidgets('old Start cannot open over the replacement before repaint', (
    tester,
  ) async {
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, clock: clock);
    await _showControl(tester, _start);
    final callback = tester.widget<FsButton>(_start).onPressed!;
    final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TodayPage)),
    );
    container.updateOverrides([
      localStoreProvider.overrideWithValue(testStore()),
      ...scope.overrides.skip(1),
    ]);
    callback();
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
    await _tapControl(tester, _start);
    expect(_startConfirm, findsOneWidget);
  });

  testWidgets('captured Retry cannot restart a recovered read', (tester) async {
    final settings = _SitOutSettings()..failRead = true;
    final clock = TestClock(_morning(_date));
    await pumpApp(
      tester,
      store: testStore(settings: settings),
      clock: clock,
    );
    await _showControl(tester, _retry);
    final callback = tester.widget<FsButton>(_retry).onPressed!;
    settings.failRead = false;
    await tapVisible(tester, _retry);
    await _showControl(tester, _start);
    settings.failRead = true;
    callback();
    await tester.pumpAndSettle();
    expect(_retry, findsNothing);
    expect(_start, findsOneWidget);
  });

  testWidgets('old confirmation cannot dismiss a dialog above its route', (
    tester,
  ) async {
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, clock: clock);
    await _tapControl(tester, _start);
    final confirm = tester.widget<FsButton>(_startConfirm).onPressed!;
    final context = tester.element(find.byType(TodayPage));
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(title: Text('Other dialog')),
      ),
    );
    await tester.pumpAndSettle();
    await pumpApp(tester, store: testStore(), clock: clock);
    confirm();
    await tester.pumpAndSettle();
    expect(find.text('Other dialog').hitTestable(), findsOneWidget);
  });

  for (final action in ['start', 'return', 'retry']) {
    testWidgets('captured $action is inert after same-owner replacement', (
      tester,
    ) async {
      final settings = _SitOutSettings()..failRead = action == 'retry';
      final clock = TestClock(_morning(_date));
      await pumpApp(
        tester,
        store: testStore(settings: settings),
        clock: clock,
      );
      if (action == 'return') await _startSitOut(tester);
      final button = switch (action) {
        'retry' => _retry,
        'return' => _return,
        _ => _start,
      };
      await _showControl(tester, button);
      final callback = tester.widget<FsButton>(button).onPressed!;
      await pumpApp(tester, store: testStore(), clock: clock);
      callback();
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsNothing);
    });
  }

  testWidgets(
    'confirm seven dates, miss two readings, reopen Today and keep checking boxes',
    (tester) async {
      final store = testStore();
      final clock = TestClock(_morning(_date));
      await tester.runAsync(() async {
        for (final i in [2, 1]) {
          await store.days.record(
            CompletionEvent.complete(
              id: eid('sit-reading-$i'),
              ownerId: store.ownerId,
              item: DayItems.devotional,
              tappedAt: _morning(_date.addDays(-i)),
            ),
          );
        }
        await store.workouts.savePlan(
          store.ownerId,
          WorkoutPlan.startingFor(_date),
        );
      });
      final first = await pumpApp(tester, clock: clock, store: store);
      final original = await first.savedDoneDays(tester);
      await _tapControl(tester, _start);
      expect(
        find.textContaining('From Monday, December 28, 2026'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Through Sunday, January 3, 2027'),
        findsOneWidget,
      );
      expect(
        find.text('Your dates stay on this device. You can come back early.'),
        findsOneWidget,
      );
      expect((await _history(tester, store)).spans, isEmpty);
      await tapVisible(tester, _startConfirm);
      expect(await first.savedDoneDays(tester), original);
      expect(find.text('Sitting out through January 3'), findsOneWidget);

      // Recreate the app and providers while keeping the owner's store.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      clock.time = _morning(_date.addDays(2));
      final reopened = await pumpApp(tester, clock: clock, store: store);
      expect(find.text('STREAK: 2 DAYS'), findsOneWidget);
      expect(find.text(graceLine), findsNothing);
      expect(await reopened.savedDoneDays(tester), original);
      for (final day in [_date, _date.addDays(1)]) {
        for (final item in [DayItems.devotional, DayItems.workout]) {
          expect(await reopened.savedEvents(tester, day, item), isEmpty);
        }
      }
      await completeDevotional(tester);
      await scrollTodayToTop(tester);
      expect(find.text('STREAK: 3 DAYS'), findsOneWidget);
      expect((await reopened.savedDoneDays(tester))[_date.addDays(2)], {
        DayItems.devotional,
      });
      await _returnEarly(tester);
      final afterReturn = await _history(tester, store);
      expect(afterReturn.spans.single.returnedOn, _date.addDays(2));
      expect(afterReturn.covers(_date.addDays(1)), isTrue);
      expect(afterReturn.covers(_date.addDays(2)), isFalse);
      await scrollTodayToTop(tester);
      expect(find.text('STREAK: 3 DAYS'), findsOneWidget);

      await _advance(tester, clock, _date.addDays(1));
      await _showControl(tester, _start);
      expect(_return, findsNothing);
      expect(tester.widget<FsButton>(_start).onPressed, isNull);
      expect(
        (await _history(tester, store)).spans.single.returnedOn,
        _date.addDays(2),
      );
    },
  );

  testWidgets(
    'a same-day return uses one start and a third start is disabled',
    (tester) async {
      final clock = TestClock(_morning(_date));
      final app = await pumpApp(tester, clock: clock);
      await _startSitOut(tester);
      await _tapControl(tester, _return);
      expect(find.textContaining('protects no days'), findsOneWidget);
      await tapVisible(tester, _returnConfirm);
      await _showControl(tester, _start);
      expect(tester.widget<FsButton>(_start).onPressed, isNull);
      expect(
        find.text('Take at least one ordinary day between sit-outs.'),
        findsOneWidget,
      );

      await _advance(tester, clock, _date.addDays(1));
      await _startSitOut(tester);
      await _returnEarly(tester);
      await _advance(tester, clock, _date.addDays(2));
      await _showControl(tester, _start);
      expect(tester.widget<FsButton>(_start).onPressed, isNull);
      expect(
        find.text('You have already started two sit-outs in the last 90 days.'),
        findsOneWidget,
      );
      expect((await _history(tester, app.store)).spans, hasLength(2));
      expect(await app.savedDoneDays(tester), isEmpty);
    },
  );

  testWidgets('a confirmation open at midnight cannot start the wrong week', (
    tester,
  ) async {
    final clock = TestClock(DateTime(2026, 12, 28, 23, 59, 59));
    final app = await pumpApp(tester, clock: clock);
    await _tapControl(tester, _start);
    expect(find.textContaining('From Monday, December 28'), findsOneWidget);
    await _advance(tester, clock, _date.addDays(1));
    expect(_startConfirm, findsNothing);
    expect(find.text('PAGE CHANGED'), findsOneWidget);
    await _advance(tester, clock, _date);
    expect(_startConfirm, findsNothing);
    await tapVisible(tester, find.text('CLOSE'));
    expect((await _history(tester, app.store)).spans, isEmpty);
    await _advance(tester, clock, _date.addDays(1));
    await _tapControl(tester, _start);
    expect(find.textContaining('From Tuesday, December 29'), findsOneWidget);
    await tapVisible(tester, _startConfirm);
    expect(
      (await _history(tester, app.store)).spans.single.start,
      _date.addDays(1),
    );
  });

  for (final alreadyOpen in [false, true]) {
    testWidgets(
      'a clock jump refreshes Today with confirmation open: $alreadyOpen',
      (tester) async {
        final clock = TestClock(_morning(_date));
        final app = await pumpApp(tester, clock: clock);
        if (alreadyOpen) {
          await _tapControl(tester, _start);
        } else {
          await _showControl(tester, _start);
        }
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TodayPage)),
        );
        clock.time = _morning(_date.addDays(1));
        expect(container.read(todayDateProvider), _date);
        await tapVisible(tester, alreadyOpen ? _startConfirm : _start);
        expect(container.read(todayDateProvider), _date.addDays(1));
        expect(find.byType(FsDialog), findsNothing);
        expect((await _history(tester, app.store)).spans, isEmpty);
        if (alreadyOpen) {
          expect(
            find.text(
              'The day or sit-out changed. Check the dates and try again.',
            ),
            findsOneWidget,
          );
        }
      },
    );
  }

  testWidgets('resizing Today while confirmation is open keeps the start', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(_morning(_date)));
    await _tapControl(tester, _start);
    final opener = tester.state(find.byType(SitOutControl));
    tester.view.physicalSize = const Size(375, 667);
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    await tester.pumpAndSettle();
    expect(opener.mounted, isTrue);

    await tapVisible(tester, _startConfirm);
    expect(
      (await _history(tester, app.store)).spans.map((span) => span.start),
      [_date],
    );
    expect(find.byType(FsDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an offscreen save failure survives until the day changes', (
    tester,
  ) async {
    final settings = _SitOutSettings()..saveGate = Completer<void>();
    final store = testStore(settings: settings);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: store, clock: clock);
    await _startSitOut(tester);
    final opener = tester.state(find.byType(SitOutControl));
    final scroll = tester.state<ScrollableState>(todayScrollable).position;
    final originalOffset = scroll.pixels;
    final originalSize = tester.view.physicalSize;

    tester.view.physicalSize = const Size(375, 667);
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    await scrollTodayToTop(tester);
    expect(opener.mounted, isTrue);
    settings.failSave = true;
    settings.saveGate!.complete();
    await tester.pumpAndSettle();

    tester.view.physicalSize = originalSize;
    tester.platformDispatcher.textScaleFactorTestValue = 1;
    await tester.pumpAndSettle();
    scroll.jumpTo(originalOffset);
    await tester.pumpAndSettle();
    await _showControl(tester, _start);
    final failure = find.text(
      'The sit-out change could not be saved. Try again.',
    );
    expect(failure, findsOneWidget);
    expect((await _history(tester, store)).spans, isEmpty);

    await scrollTodayToTop(tester);
    expect(opener.mounted, isTrue);
    await _advance(tester, clock, _date.addDays(1));
    expect(opener.mounted, isFalse);
    await _showControl(tester, _start);
    expect(failure, findsNothing);
    expect(tester.widget<FsButton>(_start).onPressed, isNotNull);
  });

  testWidgets(
    'a queued write checks the day again before applying the change',
    (tester) async {
      final settings = _SitOutSettings()..saveGate = Completer<void>();
      final store = testStore(settings: settings);
      final clock = TestClock(_morning(_date));
      await pumpApp(tester, store: store, clock: clock);
      await _startSitOut(tester);
      await _advance(tester, clock, _date.addDays(1));
      settings.saveGate!.complete();
      await tester.pumpAndSettle();
      expect((await _history(tester, store)).spans, isEmpty);
      expect(
        find.text('The day or sit-out changed. Check the dates and try again.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('queued confirmation cannot survive A to B to A', (tester) async {
    final settings = _SitOutSettings()..saveGate = Completer<void>();
    final first = testStore(settings: settings);
    final second = _anotherOwner(first);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: first, clock: clock);
    await _startSitOut(tester);
    await pumpApp(tester, store: second, clock: clock);
    await pumpApp(tester, store: first, clock: clock);
    settings.saveGate!.complete();
    await tester.pumpAndSettle();
    expect((await _history(tester, first)).spans, isEmpty);
    expect((await _history(tester, second)).spans, isEmpty);
  });

  testWidgets('unrelated same-store refresh keeps a queued confirmation', (
    tester,
  ) async {
    final settings = _SitOutSettings()..saveGate = Completer<void>();
    final store = testStore(settings: settings);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: store, clock: clock);
    await _startSitOut(tester);
    await settings.setShowPreviewPoints(true);
    ProviderScope.containerOf(
      tester.element(find.byType(TodayPage)),
    ).invalidate(todayViewModelProvider);
    await tester.pumpAndSettle();
    settings.saveGate!.complete();
    await tester.pumpAndSettle();
    expect((await _history(tester, store)).spans.single.start, _date);
  });

  testWidgets('queued confirmation cannot survive day A to B to A', (
    tester,
  ) async {
    final settings = _SitOutSettings()..saveGate = Completer<void>();
    final store = testStore(settings: settings);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: store, clock: clock);
    await _startSitOut(tester);
    await _advance(tester, clock, _date.addDays(1));
    await _advance(tester, clock, _date);
    settings.saveGate!.complete();
    await tester.pumpAndSettle();
    expect((await _history(tester, store)).spans, isEmpty);
  });

  testWidgets('an owner switch permanently retires an open confirmation', (
    tester,
  ) async {
    final first = testStore(settings: _SitOutSettings());
    final second = _anotherOwner(first);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: first, clock: clock);
    await _startSitOut(tester);
    await _tapControl(tester, _return);
    expect(_returnConfirm, findsOneWidget);
    expect(find.textContaining('two starts in 90 days'), findsOneWidget);
    await pumpApp(tester, store: second, clock: clock);
    expect(_returnConfirm, findsNothing);
    expect(find.textContaining('two starts in 90 days'), findsNothing);
    await pumpApp(tester, store: first, clock: clock);
    expect(_returnConfirm, findsNothing);
    expect(find.textContaining('two starts in 90 days'), findsNothing);
    await tapVisible(tester, find.text('CLOSE'));
    expect(find.byType(FsDialog), findsNothing);
    expect((await _history(tester, first)).spans.single.returnedOn, isNull);
    expect((await _history(tester, second)).spans, isEmpty);
  });

  testWidgets('an owner switch discards a queued confirmation', (tester) async {
    final settings = _SitOutSettings()..saveGate = Completer<void>();
    final first = testStore(settings: settings);
    final second = _anotherOwner(first);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: first, clock: clock);
    await _startSitOut(tester);
    await pumpApp(tester, store: second, clock: clock);
    settings.saveGate!.complete();
    await tester.pumpAndSettle();
    expect((await _history(tester, first)).spans, isEmpty);
    expect((await _history(tester, second)).spans, isEmpty);
  });

  testWidgets('a new owner never sees the previous owner’s protected dates', (
    tester,
  ) async {
    final settings = _SitOutSettings();
    final first = testStore(settings: settings);
    final second = _anotherOwner(first);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: first, clock: clock);
    await _startSitOut(tester);
    expect(find.text('Sitting out through January 3'), findsOneWidget);

    settings.waitingOwner = second.ownerId;
    settings.readGate = Completer<void>();
    await pumpApp(tester, store: second, clock: clock);
    await showBox(tester, 't_devo');
    await scrollTodayToTop(tester);
    expect(_return, findsNothing);
    expect(_start, findsNothing);
    expect(find.text('Sitting out through January 3'), findsNothing);
    expect(find.text('UNAVAILABLE'), findsOneWidget);

    settings.readGate!.complete();
    settings.readGate = null;
    settings.waitingOwner = null;
    await tester.pumpAndSettle();
    await _showControl(tester, _start);
    expect(tester.widget<FsButton>(_start).onPressed, isNotNull);
    expect((await _history(tester, first)).spans.single.start, _date);
    expect((await _history(tester, second)).spans, isEmpty);
  });

  testWidgets('grace is shown for an ordinary miss after his return', (
    tester,
  ) async {
    final store = testStore();
    await tester.runAsync(() async {
      await store.days.record(
        CompletionEvent.complete(
          id: eid('past-reading'),
          ownerId: store.ownerId,
          item: DayItems.devotional,
          tappedAt: _morning(_date.previous),
        ),
      );
      await store.settings.changeSitOutHistory(
        store.ownerId,
        (history) => history.startOn(_date),
      );
    });
    final clock = TestClock(_morning(_date.addDays(2)));
    await pumpApp(tester, store: store, clock: clock);
    expect(find.text(graceLine), findsNothing);
    await _returnEarly(tester);
    await scrollTodayToTop(tester);
    expect(find.text(graceLine), findsNothing);
    expect(find.text('STREAK: 1 DAY'), findsOneWidget);

    await _advance(tester, clock, _date.addDays(3));
    expect(find.text(graceLine), findsOneWidget);
    expect(find.text('STREAK: 1 DAY'), findsNothing);
  });

  testWidgets('read and save failures leave Today usable and allow retry', (
    tester,
  ) async {
    final settings = _SitOutSettings()..failRead = true;
    final store = testStore(settings: settings);
    final app = await pumpApp(
      tester,
      store: store,
      clock: TestClock(_morning(_date)),
    );
    expect(find.text('UNAVAILABLE'), findsOneWidget);
    await completeDevotional(tester);
    expect((await app.savedDoneDays(tester))[_date], {DayItems.devotional});
    await _showControl(tester, _retry);
    expect(
      find.text('Your sit-out dates could not be loaded.'),
      findsOneWidget,
    );
    expect(_start, findsNothing);
    settings.failRead = false;
    await tapVisible(tester, _retry);
    settings.failSave = true;
    await _startSitOut(tester);
    expect(
      find.text('The sit-out change could not be saved. Try again.'),
      findsOneWidget,
    );
    expect((await _history(tester, store)).spans, isEmpty);
    settings.failSave = false;
    await _startSitOut(tester);
    expect((await _history(tester, store)).spans.single.start, _date);
  });

  testWidgets('a failed return no longer hides the next day’s start block', (
    tester,
  ) async {
    final settings = _SitOutSettings();
    final store = testStore(settings: settings);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: store, clock: clock);
    await _startSitOut(tester);
    await _advance(tester, clock, _date.addDays(6));
    settings.failSave = true;
    await _returnEarly(tester);
    final failure = find.text(
      'The sit-out change could not be saved. Try again.',
    );
    expect(failure, findsOneWidget);

    await _advance(tester, clock, _date.addDays(7));
    await _showControl(tester, _start);
    expect(tester.widget<FsButton>(_start).onPressed, isNull);
    expect(
      find.text('Take at least one ordinary day between sit-outs.'),
      findsOneWidget,
    );
    expect(failure, findsNothing);
    expect((await _history(tester, store)).spans.single.returnedOn, isNull);
  });

  testWidgets('a queued return does not hide the next day’s start block', (
    tester,
  ) async {
    final settings = _SitOutSettings();
    final store = testStore(settings: settings);
    final clock = TestClock(_morning(_date));
    await pumpApp(tester, store: store, clock: clock);
    await _startSitOut(tester);
    await _advance(tester, clock, _date.addDays(6));
    settings.saveGate = Completer<void>();
    await _returnEarly(tester);
    await _advance(tester, clock, _date.addDays(7));
    settings.saveGate!.complete();
    await tester.pumpAndSettle();

    await _showControl(tester, _start);
    expect(tester.widget<FsButton>(_start).onPressed, isNull);
    expect(
      find.text('Take at least one ordinary day between sit-outs.'),
      findsOneWidget,
    );
    expect(
      find.text('The day or sit-out changed. Check the dates and try again.'),
      findsNothing,
    );
    expect((await _history(tester, store)).spans.single.returnedOn, isNull);
  });

  testWidgets(
    'a history change clears an obsolete save error on the same day',
    (tester) async {
      final settings = _SitOutSettings()..failSave = true;
      final store = testStore(settings: settings);
      await pumpApp(tester, store: store, clock: TestClock(_morning(_date)));
      await _startSitOut(tester);
      final failure = find.text(
        'The sit-out change could not be saved. Try again.',
      );
      expect(failure, findsOneWidget);

      settings.failSave = false;
      await settings.changeSitOutHistory(
        store.ownerId,
        (history) => history.startOn(_date),
      );
      await tester.pumpAndSettle();
      expect(_return, findsOneWidget);
      expect(failure, findsNothing);
    },
  );

  testWidgets(
    'the confirmation fits at large text and Android back cancels it',
    (tester) async {
      final app = await pumpApp(
        tester,
        clock: TestClock(_morning(_date)),
        size: const Size(375, 667),
        textScale: 3.12,
      );
      await _tapControl(tester, _start);
      expect(find.byType(FsDialog), findsOneWidget);
      await tester.ensureVisible(_startConfirm);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await systemBack(tester);
      expect(find.byType(FsDialog), findsNothing);
      expect((await _history(tester, app.store)).spans, isEmpty);
    },
  );
}
