import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/first_orders.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

// The optional fourth day's workout, done while that day is off, checks no
// box (record 2026-12-05-rest-day-activity, choice A). It is a finished
// workout all the same: the workout step of First orders is done once he has
// finished a workout on any day, and the line of grace needs something done
// in the app on a day before today (FNS-002).

final Finder _card = find.byKey(
  const ValueKey<String>('fs-first-orders'),
  skipOffstage: false,
);

final Finder _grace = find.byKey(
  const ValueKey<String>('fs-grace'),
  skipOffstage: false,
);

/// The small button on Train's first card on the day that is off.
final Finder _optionalButton = find.byKey(
  const ValueKey<String>('fs-train-optional-workout'),
);

Finder _step(FirstOrder order) => find.byKey(
  ValueKey<String>('fs-first-order-${order.name}'),
  skipOffstage: false,
);

bool _checked(WidgetTester tester, FirstOrder order) =>
    tester.widget<FsBoxRow>(_step(order)).checked;

/// The optional fourth day of the plan from Monday, November 9: off.
const LocalDate _saturday = LocalDate(2026, 11, 14);

/// Taps Finish workout and, if sets are blank, Finish anyway.
Future<void> _finish(WidgetTester tester) async {
  await showOnWorkoutPage(tester, finishWorkoutButton);
  await tester.tap(finishWorkoutButton);
  await tester.pumpAndSettle();
  final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
  if (anyway.evaluate().isNotEmpty) {
    await tester.tap(anyway);
    await tester.pumpAndSettle();
  }
}

/// On the optional Saturday, while it is off, he does its workout the quiet
/// way, finishes it and goes back to Train. It checks no box.
Future<void> _optionalWorkout(WidgetTester tester, AppHarness app) async {
  await openTab(tester, 'Train');
  await tester.tap(_optionalButton);
  await tester.pumpAndSettle();
  await startWorkout(tester);
  await _finish(tester);
  expect(lockedSummary, findsOneWidget);
  expect(await app.savedEvents(tester, _saturday, DayItems.workout), isEmpty);
  expect(await app.savedDoneDays(tester), isEmpty);
  await tester.tap(find.text('‹ BACK'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a new man who finished the optional workout of his Saturday '
      'off has the workout step checked on his next lifting day, and Amen '
      'there ends the list', (tester) async {
    final settings = MemorySettingsRepository();
    final app = await pumpApp(
      tester,
      store: testStore(settings: settings),
      clock: TestClock(liftingEvening),
    );
    // Train makes him the plan from Monday, November 9.
    await openTab(tester, 'Train');
    await openTab(tester, 'Today');
    expect(_checked(tester, FirstOrder.workout), isFalse);

    app.clock.time = DateTime(2026, 11, 14, 9);
    await backgroundAndResume(tester);
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsNothing);
    await _optionalWorkout(tester, app);

    app.clock.time = DateTime(2026, 11, 16, 9);
    await relaunchApp(tester, app);
    expect(_checked(tester, FirstOrder.devotional), isFalse);
    expect(_checked(tester, FirstOrder.workout), isTrue);

    await completeDevotional(tester);
    expect(_card, findsNothing);
    expect(
      await tester.runAsync(() => settings.watchFirstOrdersGone().first),
      isTrue,
    );
  });

  testWidgets('Today renders before historical workout events are read', (
    tester,
  ) async {
    final gate = Completer<void>();
    final days = _HeldWorkoutEvents(gate.future);
    final store = testStore(days: days);
    await days.record(
      CompletionEvent.complete(
        id: eid('older-lift'),
        ownerId: store.ownerId,
        item: DayItems.workout,
        tappedAt: DateTime(2026, 11, 13, 17),
      ),
    );
    try {
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 14, 9)),
      );
      expect(box('t_devo'), findsOneWidget);
      expect(_grace, findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_grace, findsOneWidget);
    } finally {
      if (!gate.isCompleted) gate.complete();
    }
  });

  testWidgets('held history leaves first orders undecided until the prior '
      'finish is confirmed', (tester) async {
    final gate = Completer<void>();
    final days = _HeldWorkoutEvents(gate.future);
    final settings = MemorySettingsRepository(firstOrdersGone: false);
    final store = testStore(days: days, settings: settings);
    for (final item in [DayItems.devotional, DayItems.workout]) {
      await days.record(
        CompletionEvent.complete(
          id: eid(item),
          ownerId: store.ownerId,
          item: item,
          tappedAt: DateTime(2026, 11, 13, 17),
        ),
      );
    }
    try {
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 14, 9)),
      );
      expect(box('t_devo'), findsOneWidget);
      expect(_card, findsNothing);
      expect(
        await tester.runAsync(() => settings.watchFirstOrdersGone().first),
        isFalse,
      );
      gate.complete();
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(
        await tester.runAsync(() => settings.watchFirstOrdersGone().first),
        isTrue,
      );
    } finally {
      if (!gate.isCompleted) gate.complete();
    }
  });

  testWidgets('an ordinary workout finished after midnight counts toward '
      'grace on its finish date', (tester) async {
    const workoutDay = LocalDate(2026, 11, 13);
    final app = await pumpApp(
      tester,
      clock: TestClock(DateTime(2026, 11, 13, 23, 55)),
    );
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    app.clock.time = DateTime(2026, 11, 14, 0, 10);
    await _finish(tester);
    expect(lockedSummary, findsOneWidget);
    expect((await app.savedDoneDays(tester))[workoutDay], {DayItems.workout});

    await relaunchApp(tester, app);
    expect(_grace, findsNothing);
    app.clock.time = DateTime(2026, 11, 15, 9);
    await relaunchApp(tester, app);
    expect(_grace, findsOneWidget);
  });

  for (final (name, eventsAvailable, throws, laterGrace) in [
    ('stored offset', true, false, true),
    ('missing event history', false, false, false),
    ('unreadable event history', false, true, false),
  ]) {
    testWidgets('grace uses workout event evidence with $name', (tester) async {
      final days = _WorkoutEventHistory(eventsAvailable, throws);
      final store = testStore(days: days);
      const filed = LocalDate(2026, 11, 13);
      final app = await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 14, 9)),
      );
      await tester.runAsync(
        () => days.record(
          CompletionEvent(
            id: eid('overnight'),
            ownerId: store.ownerId,
            day: filed,
            item: DayItems.workout,
            done: true,
            tappedAtUtc: DateTime.utc(2026, 11, 13, 22, 10),
            utcOffset: const Duration(hours: 2),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect((await app.savedDoneDays(tester))[filed], {DayItems.workout});
      expect(_grace, findsNothing);

      app.clock.time = DateTime(2026, 11, 15, 9);
      await relaunchApp(tester, app);
      expect(_grace, laterGrace ? findsOneWidget : findsNothing);
      if (throws) {
        await tester.runAsync(
          () => days.record(
            CompletionEvent.complete(
              id: eid('manual'),
              ownerId: store.ownerId,
              item: 'manual-box',
              tappedAt: DateTime(2026, 11, 13, 12),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_grace, findsOneWidget);
      }
    });
  }

  testWidgets('an optional workout finished after midnight counts toward '
      'grace only on the next day', (tester) async {
    final store = testStore();
    await tester.runAsync(
      () => store.workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
      ),
    );
    final app = await pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 14, 23, 55)),
    );
    await openTab(tester, 'Train');
    await tester.tap(_optionalButton);
    await tester.pumpAndSettle();
    await startWorkout(tester);
    app.clock.time = DateTime(2026, 11, 15, 0, 10);
    await _finish(tester);
    expect(lockedSummary, findsOneWidget);
    expect(await app.savedDoneDays(tester), isEmpty);

    // Sunday is the first day on which he finished anything.
    await relaunchApp(tester, app);
    expect(_grace, findsNothing);
    app.clock.time = DateTime(2026, 11, 16, 9);
    await relaunchApp(tester, app);
    expect(_grace, findsOneWidget);
  });

  testWidgets('a man whose one earlier deed is the optional workout of his '
      'Saturday off has the line of grace on Monday, after a Sunday he did '
      'not read', (tester) async {
    final store = testStore();
    await tester.runAsync(
      () => store.workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
      ),
    );
    final app = await pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 14, 9)),
    );
    expect(_grace, findsNothing);
    await _optionalWorkout(tester, app);

    app.clock.time = DateTime(2026, 11, 16, 9);
    await relaunchApp(tester, app);
    expect(_grace, findsOneWidget);
    await completeDevotional(tester);
    expect(_grace, findsNothing);
  });

  testWidgets('the app stopped after Amen ended his list and before that was '
      'kept: the workout of his Saturday off still says the list was over', (
    tester,
  ) async {
    final settings = _FullDisk();
    final app = await pumpApp(
      tester,
      store: testStore(settings: settings),
      clock: TestClock(liftingEvening),
    );
    await openTab(tester, 'Train');
    await openTab(tester, 'Today');
    app.clock.time = DateTime(2026, 11, 14, 9);
    await backgroundAndResume(tester);
    await _optionalWorkout(tester, app);

    app.clock.time = DateTime(2026, 11, 16, 9);
    await relaunchApp(tester, app);
    expect(_checked(tester, FirstOrder.workout), isTrue);
    await completeDevotional(tester);
    expect(_card, findsNothing);

    app.clock.time = DateTime(2026, 11, 17, 9);
    await relaunchApp(tester, app);
    expect(_card, findsNothing);
    expect(
      await tester.runAsync(() => settings.watchFirstOrdersGone().first),
      isFalse,
    );
  });
}

/// Settings on a full disk: the end of the list cannot be kept.
class _FullDisk extends MemorySettingsRepository {
  @override
  Future<void> markFirstOrdersGone() async =>
      throw StateError('The test refused this save.');
}

class _WorkoutEventHistory extends TestDayRepository {
  _WorkoutEventHistory(this.available, this.throwsOnRead);

  final bool available;
  final bool throwsOnRead;

  @override
  Future<List<CompletionEvent>> eventsFor(
    String ownerId,
    LocalDate day,
    String item,
  ) async {
    if (item != DayItems.workout || available) {
      return super.eventsFor(ownerId, day, item);
    }
    if (throwsOnRead) throw StateError('Workout events unavailable');
    return [];
  }
}

class _HeldWorkoutEvents extends TestDayRepository {
  _HeldWorkoutEvents(this.ready);

  final Future<void> ready;

  @override
  Future<List<CompletionEvent>> eventsFor(
    String ownerId,
    LocalDate day,
    String item,
  ) async {
    if (item == DayItems.workout) await ready;
    return super.eventsFor(ownerId, day, item);
  }
}
