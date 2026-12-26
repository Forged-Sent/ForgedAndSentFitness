import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart' show amenButton, readToTheEnd;
import 'workout_restart_support.dart' show scrollableOf;

/// "First orders" on Today (choice A of the decision
/// `2026-12-06-today-first-orders`).
final Finder firstOrdersCard = find.byKey(
  const ValueKey<String>('fs-first-orders'),
);
final Finder devotionalStep = find.byKey(
  const ValueKey<String>('fs-first-order-devotional'),
);
final Finder workoutStep = find.byKey(
  const ValueKey<String>('fs-first-order-workout'),
);
final Finder firstOrdersClose = find.byKey(
  const ValueKey<String>('fs-first-orders-close'),
);

/// Brings [finder], on Today's list, onto the screen.
Future<void> reachOnToday(WidgetTester tester, Finder finder) async {
  await topOfToday(tester);
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: scrollableOf(TodayPage).first,
  );
  await tester.pumpAndSettle();
}

/// First half of its device test. Run both on the same real day, starting
/// with the app not installed:
///
///     flutter test integration_test/first_orders_restart_1_first_day_test.dart -d <device> --no-uninstall
///     flutter test integration_test/first_orders_restart_2_closed_test.dart -d <device>
///
/// A new man on a lifting day sees two steps. The first opens the reading;
/// after Amen it is checked. The test runner then stops the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new man sees two first steps, and the first checks itself', (
    tester,
  ) async {
    await startAppOn(tester, LaterDayClock(daysLater: 0));
    await reachOnToday(tester, workoutStep);
    expect(tester.widget<FsBoxRow>(workoutStep).checked, isFalse);
    // ignore: avoid_print
    print('DEVICE SHOT: first-orders');
    await tester.pump(const Duration(seconds: 2));

    await reachOnToday(tester, devotionalStep);
    expect(tester.widget<FsBoxRow>(devotionalStep).checked, isFalse);
    await showAndTap(tester, devotionalStep);
    await readToTheEnd(tester);
    await tester.tap(amenButton);
    await waitFor(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after Amen was saved',
    );
    await closeFullDayDialog(tester);
    await reachOnToday(tester, devotionalStep);
    await waitFor(
      tester,
      () => tester.widget<FsBoxRow>(devotionalStep).checked,
      what: 'the first step to be checked',
    );
  });
}
