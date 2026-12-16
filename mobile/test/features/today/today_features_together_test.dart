import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/fs_test_support.dart';

// First orders, the line of grace and the full-day dialog, each built ahead
// of its own decision, on one Today.

final Finder _orders = find.byKey(
  const ValueKey<String>('fs-first-orders'),
  skipOffstage: false,
);
final Finder _grace = find.byKey(
  const ValueKey<String>('fs-grace'),
  skipOffstage: false,
);
final Finder _dialog = find.byKey(const ValueKey<String>('fs-full-day-dialog'));
final Finder _closeDialog = find.byKey(
  const ValueKey<String>('fs-full-day-close'),
);

/// Sunday, the rest day of the default plan: for a man who has it, Amen alone
/// makes a full day.
final DateTime _sunday = DateTime(2026, 11, 15, 9);

Future<void> _amen(WidgetTester tester) async {
  await openDevotional(tester);
  await scrollReaderToEnd(tester);
  await tester.tap(amenButton);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a new man on a Sunday: first orders and no line of grace; Amen '
      'ends the list, and with no plan yet the day is not a rest day, so it is '
      'not full and no dialog comes', (tester) async {
    await pumpApp(
      tester,
      store: testStore(settings: MemorySettingsRepository()),
      clock: TestClock(_sunday),
    );
    expect(_orders, findsOneWidget);
    expect(_grace, findsNothing);

    await _amen(tester);
    expect(_dialog, findsNothing);
    expect(_orders, findsNothing);
    expect(_grace, findsNothing);
  });

  testWidgets('a man back on his rest day after a missed day: the line of '
      'grace and no first orders; Amen takes the line away and brings the '
      'dialog', (tester) async {
    final store = testStore(settings: MemorySettingsRepository());
    await tester.runAsync(() async {
      await store.workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
      );
      await store.days.record(
        CompletionEvent.complete(
          id: 'friday',
          ownerId: store.ownerId,
          item: DayItems.devotional,
          tappedAt: _sunday.subtract(const Duration(days: 2)),
        ),
      );
    });
    await pumpApp(tester, store: store, clock: TestClock(_sunday));
    expect(_grace, findsOneWidget);
    expect(_orders, findsNothing);

    await _amen(tester);
    expect(_dialog, findsOneWidget);
    await tester.tap(_closeDialog);
    await tester.pumpAndSettle();
    expect(_grace, findsNothing);
    expect(_orders, findsNothing);
  });
}
