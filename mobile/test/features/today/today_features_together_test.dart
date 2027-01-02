import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

// First orders, the line of grace and the full-day dialog on one Today.

final Finder _orders = find.byKey(
  const ValueKey<String>('fs-first-orders'),
  skipOffstage: false,
);
final Finder _grace = find.byKey(
  const ValueKey<String>('fs-grace'),
  skipOffstage: false,
);
final Finder _fullDayLine = find.byKey(
  const ValueKey<String>('fs-full-day'),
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
    expect(_fullDayLine, findsNothing);
    expect(_orders, findsNothing);
    expect(_grace, findsNothing);
  });

  for (final (size, scale) in <(Size, double)>[
    (phone, 1),
    (const Size(375, 667), 3.12),
  ]) {
    testWidgets('a man who read on his first day, trained on none, and missed '
        'the next: the line of grace above what is left of his first orders; '
        'Amen takes the line away and leaves the workout step, at $scale times '
        'the text size', (tester) async {
      final wednesday = DateTime(2026, 11, 11, 9);
      final settings = MemorySettingsRepository();
      final store = testStore(settings: settings);
      await tester.runAsync(() async {
        await store.days.record(
          CompletionEvent.complete(
            id: eid('monday'),
            ownerId: store.ownerId,
            item: DayItems.devotional,
            tappedAt: wednesday.subtract(const Duration(days: 2)),
          ),
        );
        await settings.markFirstOrdersOpen();
      });
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(wednesday),
        size: size,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        _orders,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(_grace, findsOneWidget);
      expect(
        tester.getBottomLeft(_grace).dy,
        lessThan(tester.getTopLeft(_orders).dy),
      );

      await _amen(tester);
      expect(_dialog, findsNothing);
      expect(_grace, findsNothing);
      expect(_orders, findsOneWidget);
      bool checked(String step) => tester
          .widget<FsBoxRow>(
            find.byKey(
              ValueKey<String>('fs-first-order-$step'),
              skipOffstage: false,
            ),
          )
          .checked;
      expect(checked('devotional'), isTrue);
      expect(checked('workout'), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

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
          id: eid('friday'),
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
