import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/first_orders.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import '../../support/fs_test_support.dart';

// After a restart the earlier days say whether a new man's list was over
// (FNS-002, First orders, Gone is for good): he had read on a day on which
// he could not have started a workout. That day is the one Today showed him,
// in the order he gave that week's days, not his plan's own order.

final Finder _card = find.byKey(
  const ValueKey<String>('fs-first-orders'),
  skipOffstage: false,
);

Finder _step(FirstOrder order) => find.byKey(
  ValueKey<String>('fs-first-order-${order.name}'),
  skipOffstage: false,
);

bool _checked(WidgetTester tester, FirstOrder order) =>
    tester.widget<FsBoxRow>(_step(order)).checked;

const LocalDate _monday = LocalDate(2026, 11, 9);

/// The optional fourth day of the plan Train makes him on Monday: off, so not
/// a day he could train on, unless a workout is traded to it.
const LocalDate _saturday = LocalDate(2026, 11, 14);

Future<bool?> _gone(WidgetTester tester, SettingsRepository settings) =>
    tester.runAsync<bool?>(() => settings.watchFirstOrdersGone().first);

/// He opens Train, which makes his plan, trades [a] and [b] of the week of
/// [_monday] as the store takes a trade, and comes back to Today.
Future<void> _tradeThenBackToToday(
  WidgetTester tester,
  AppHarness app,
  LocalDate a,
  LocalDate b,
) async {
  await openTab(tester, 'Train');
  final done = await tester.runAsync(() async {
    final owner = app.ownerId;
    final plan = await app.store.workouts.watchPlan(owner).first;
    final stored = await app.store.workouts
        .watchWeekOrder(owner, _monday)
        .first;
    return app.store.workouts.changeWeekOrder(
      owner,
      _monday,
      (order, _) => (order ?? WeekOrder.planned(_monday, plan!)).trade(a, b),
      seen: WeekSeen(plan, stored),
    );
  });
  expect(done, isTrue);
  await openTab(tester, 'Today');
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('he read on the optional Saturday, which holds his lifting '
      'session after a trade, and did not train: the list is still his when '
      'the app opens again', (tester) async {
    final settings = MemorySettingsRepository();
    final app = await pumpApp(
      tester,
      store: testStore(settings: settings),
      clock: TestClock(liftingEvening),
    );
    await _tradeThenBackToToday(tester, app, _monday, _saturday);
    expect(_step(FirstOrder.workout), findsNothing);

    app.clock.time = DateTime(2026, 11, 14, 9);
    await backgroundAndResume(tester);
    expect(_step(FirstOrder.workout), findsOneWidget);
    await completeDevotional(tester);
    await scrollTodayToTop(tester);
    expect(_checked(tester, FirstOrder.devotional), isTrue);
    expect(_checked(tester, FirstOrder.workout), isFalse);

    app.clock.time = DateTime(2026, 11, 16, 9);
    await relaunchApp(tester, app);
    expect(_card, findsOneWidget);
    expect(_checked(tester, FirstOrder.devotional), isFalse);
    expect(_checked(tester, FirstOrder.workout), isFalse);
    expect(await _gone(tester, settings), isFalse);
  });

  testWidgets('the reverse: he read on his Monday, traded to the optional '
      'Saturday and so a day he could not train; the app stopped before the '
      'end of his list was kept, and it does not come back', (tester) async {
    final settings = _FullDisk();
    final app = await pumpApp(
      tester,
      store: testStore(settings: settings),
      clock: TestClock(liftingEvening),
    );
    await _tradeThenBackToToday(tester, app, _monday, _saturday);
    await completeDevotional(tester);
    expect(_card, findsNothing);
    expect(await _gone(tester, settings), isFalse);

    app.clock.time = DateTime(2026, 11, 10, 9);
    await relaunchApp(tester, app);
    expect(_card, findsNothing);
    expect(await _gone(tester, settings), isFalse);
  });

  testWidgets('a man with no plan yet who read on a Sunday: the list stays '
      'away after a restart, and opening the app makes him no plan', (
    tester,
  ) async {
    final settings = _FullDisk();
    final app = await pumpApp(
      tester,
      store: testStore(settings: settings),
      clock: TestClock(DateTime(2026, 11, 15, 9)),
    );
    await completeDevotional(tester);
    expect(_card, findsNothing);

    app.clock.time = DateTime(2026, 11, 16, 9);
    await relaunchApp(tester, app);
    expect(_card, findsNothing);
    expect(await _gone(tester, settings), isFalse);
    expect(
      await tester.runAsync(
        () => app.store.workouts.watchPlan(app.ownerId).first,
      ),
      isNull,
    );
  });
}

/// Settings on a full disk: the end of the list cannot be kept.
class _FullDisk extends MemorySettingsRepository {
  @override
  Future<void> markFirstOrdersGone() async =>
      throw StateError('The test refused this save.');
}
