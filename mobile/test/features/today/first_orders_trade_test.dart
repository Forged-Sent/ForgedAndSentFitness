import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/first_orders.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';

import '../../support/fs_test_support.dart';

Finder _step(FirstOrder order) => find.byKey(
  ValueKey<String>('fs-first-order-${order.name}'),
  skipOffstage: false,
);

const LocalDate _monday = LocalDate(2026, 11, 9);
const LocalDate _tuesday = LocalDate(2026, 11, 10);

/// The optional fourth day of the default plan, which is off: not a day he
/// could train on, but one he may trade a workout to or from.
const LocalDate _saturday = LocalDate(2026, 11, 14);

/// He opens Train, which makes his plan, trades [a] and [b] of the week of
/// [_monday] as the store takes a trade (on top of the order it holds), and
/// comes back to Today.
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

  // All three tests start on Monday 9 November at six in the evening, a
  // lifting day of the plan Train makes him. Only today is traded with a
  // later day of the week, as Train allows; never a day already past.
  //
  // NOT reachable from the real screens: a new man on the optional Saturday
  // with a trade onto it. He gets a plan that starts the next Monday, so that
  // Saturday is before his plan and cannot be traded, and the only later day
  // of the week is his rest day. The closest real path is below: Monday goes
  // to the optional Saturday, which takes the step away, and the same trade
  // again puts Monday's own lifting session back and brings it back.
  testWidgets('a lifting day traded to the optional day leaves a new man no '
      'workout step, and no dead action', (tester) async {
    final app = await pumpApp(
      tester,
      store: testStore(settings: MemorySettingsRepository()),
      clock: TestClock(liftingEvening),
    );
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsOneWidget);

    await _tradeThenBackToToday(tester, app, _monday, _saturday);
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsNothing);
  });

  testWidgets('trading the lifting day back gives a new man the workout step '
      'again, and it opens Train', (tester) async {
    final app = await pumpApp(
      tester,
      store: testStore(settings: MemorySettingsRepository()),
      clock: TestClock(liftingEvening),
    );
    expect(_step(FirstOrder.workout), findsOneWidget);

    await _tradeThenBackToToday(tester, app, _monday, _saturday);
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsNothing);

    await _tradeThenBackToToday(tester, app, _monday, _saturday);
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsOneWidget);

    await tapVisible(tester, _step(FirstOrder.workout));
    expect(find.byType(TrainPage), findsOneWidget);
    expect(trainTodayRow, findsOneWidget);
  });

  testWidgets('a lifting day traded for another lifting day keeps the workout '
      'step, and it opens Train', (tester) async {
    final app = await pumpApp(
      tester,
      store: testStore(settings: MemorySettingsRepository()),
      clock: TestClock(liftingEvening),
    );
    expect(_step(FirstOrder.workout), findsOneWidget);

    await _tradeThenBackToToday(tester, app, _monday, _tuesday);
    expect(_step(FirstOrder.devotional), findsOneWidget);
    expect(_step(FirstOrder.workout), findsOneWidget);

    await tapVisible(tester, _step(FirstOrder.workout));
    expect(find.byType(TrainPage), findsOneWidget);
    expect(trainTodayRow, findsOneWidget);
  });
}
