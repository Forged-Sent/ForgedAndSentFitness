import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/first_orders.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import '../../support/fs_test_support.dart';

// The workout step of First orders needs his finished workouts on any day.
// Today does not wait for them: while they are being read, or cannot be
// read, the step is left out and the list is never closed on that. The
// optional fourth day's workout, done while that day is off, checks no box
// (record 2026-12-05-rest-day-activity, choice A), so only the history can
// say it was done.

final Finder _card = find.byKey(
  const ValueKey<String>('fs-first-orders'),
  skipOffstage: false,
);

final Finder _optionalButton = find.byKey(
  const ValueKey<String>('fs-train-optional-workout'),
);

Finder _step(FirstOrder order) => find.byKey(
  ValueKey<String>('fs-first-order-${order.name}'),
  skipOffstage: false,
);

const LocalDate _saturday = LocalDate(2026, 11, 14);

/// The workout store of these tests: its lists of finished workouts can fail
/// or be held back, and reads of a whole workout by its id are counted.
class _Workouts extends TestWorkoutRepository {
  _Workouts(super.days);

  bool failSummaries = false;
  Completer<void>? summaryGate;
  int byIdReads = 0;

  Stream<List<WorkoutSummary>> _held(Stream<List<WorkoutSummary>> source) {
    if (failSummaries) {
      return Stream<List<WorkoutSummary>>.error(
        StateError('The test refused this read.'),
      );
    }
    return source.asyncMap((List<WorkoutSummary> list) async {
      await summaryGate?.future;
      return list;
    });
  }

  @override
  Stream<List<WorkoutSummary>> watchSummariesBefore(
    String ownerId,
    LocalDate day,
  ) => _held(super.watchSummariesBefore(ownerId, day));

  @override
  Stream<List<WorkoutSummary>> watchSummariesAfter(
    String ownerId,
    LocalDate day,
  ) => _held(super.watchSummariesAfter(ownerId, day));

  @override
  Future<WorkoutSession?> readSessionById(String sessionId) {
    byIdReads++;
    return super.readSessionById(sessionId);
  }
}

({LocalStore store, _Workouts workouts, MemorySettingsRepository settings})
_made() {
  final days = TestDayRepository();
  final workouts = _Workouts(days);
  final settings = MemorySettingsRepository();
  return (
    store: LocalStore(
      ownerId: 'local-test',
      days: days,
      journal: TestJournalRepository(),
      settings: settings,
      workouts: workouts,
      close: () async {},
    ),
    workouts: workouts,
    settings: settings,
  );
}

Future<bool?> _gone(WidgetTester tester, SettingsRepository settings) =>
    tester.runAsync<bool?>(() => settings.watchFirstOrdersGone().first);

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
  final before = await app.savedDoneDays(tester);
  await openTab(tester, 'Train');
  await tester.tap(_optionalButton);
  await tester.pumpAndSettle();
  await startWorkout(tester);
  await _finish(tester);
  expect(lockedSummary, findsOneWidget);
  expect(await app.savedEvents(tester, _saturday, DayItems.workout), isEmpty);
  expect(await app.savedDoneDays(tester), before);
  await tester.tap(find.text('‹ BACK'));
  await tester.pumpAndSettle();
}

/// A new man whose only workout is the optional one of his Saturday off. The
/// clock is left on the next Monday, ready for a restart.
Future<
  ({AppHarness app, _Workouts workouts, MemorySettingsRepository settings})
>
_optionalWorkoutMan(WidgetTester tester) async {
  final made = _made();
  final app = await pumpApp(
    tester,
    store: made.store,
    clock: TestClock(liftingEvening),
  );
  // Train makes him the plan from Monday, November 9.
  await openTab(tester, 'Train');
  await openTab(tester, 'Today');
  app.clock.time = DateTime(2026, 11, 14, 9);
  await backgroundAndResume(tester);
  await _optionalWorkout(tester, app);
  app.clock.time = DateTime(2026, 11, 16, 9);
  return (app: app, workouts: made.workouts, settings: made.settings);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('his workouts cannot be read: the workout step is left out, '
      'Amen does not close the list, and when they can be read again the step '
      'is back and the list ends', (tester) async {
    final man = await _optionalWorkoutMan(tester);
    man.workouts.failSummaries = true;
    await relaunchApp(tester, man.app);
    expect(_card, findsOneWidget);
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsNothing);

    await completeDevotional(tester);
    expect(_card, findsOneWidget);
    expect(_step(FirstOrder.workout), findsNothing);
    expect(await _gone(tester, man.settings), isFalse);

    man.workouts.failSummaries = false;
    await openTab(tester, 'Train');
    await openTab(tester, 'Today');
    await tester.pumpAndSettle();
    // The workout he did is found, so every step is done and the list ends.
    expect(_card, findsNothing);
    expect(await _gone(tester, man.settings), isTrue);
  });

  testWidgets('his workouts are slow to arrive: Today answers Amen without '
      'them, the list stays open, and the workout step comes when they '
      'arrive', (tester) async {
    final man = await _optionalWorkoutMan(tester);
    final gate = Completer<void>();
    man.workouts.summaryGate = gate;
    await relaunchApp(tester, man.app);
    expect(_card, findsOneWidget);
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsNothing);

    await completeDevotional(tester);
    expect(_card, findsOneWidget);
    expect(await _gone(tester, man.settings), isFalse);

    gate.complete();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(_card, findsNothing);
    expect(await _gone(tester, man.settings), isTrue);
  });

  testWidgets('a restart reads no whole workout to find the day he finished '
      'one: the day is on the summary', (tester) async {
    final made = _made();
    final app = await pumpApp(
      tester,
      store: made.store,
      clock: TestClock(liftingEvening),
    );
    await completeDevotional(tester);
    await openTab(tester, 'Train');
    await openTab(tester, 'Today');
    app.clock.time = DateTime(2026, 11, 14, 9);
    await backgroundAndResume(tester);
    await _optionalWorkout(tester, app);

    app.clock.time = DateTime(2026, 11, 16, 9);
    made.workouts.byIdReads = 0;
    await relaunchApp(tester, app);
    expect(_card, findsOneWidget);
    expect(made.workouts.byIdReads, 0);
  });

  test('a summary says the day it was finished on by the clock then', () {
    final finished = WorkoutSummary(
      id: 'a',
      ownerId: 'local-test',
      day: const LocalDate(2026, 11, 9),
      title: 'Lift',
      startedAtUtc: DateTime.utc(2026, 11, 9, 23),
      startUtcOffset: const Duration(hours: -5),
      finishedAtUtc: DateTime.utc(2026, 11, 10, 1),
      finishUtcOffset: const Duration(hours: -5),
    );
    expect(finished.finishedOn, const LocalDate(2026, 11, 9));
    final open = WorkoutSummary(
      id: 'b',
      ownerId: 'local-test',
      day: const LocalDate(2026, 11, 9),
      title: 'Lift',
      startedAtUtc: DateTime.utc(2026, 11, 9, 23),
      startUtcOffset: Duration.zero,
    );
    expect(open.finishedOn, isNull);
  });
}
