import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';

import 'workout_restart_support.dart';

/// Shared by the two halves of the device test for trading two days
/// (`train_trade_restart_1_trade_test.dart`).

/// What a new plan's week shows, Monday to Sunday.
const List<String> plannedWeek = <String>[
  'Full Body A: Back Squat',
  'Active Recovery: Zone 2 Cardio',
  'Full Body B: Deadlift',
  'Active Recovery: Zone 2 Cardio',
  'Full Body C: Bench Press',
  'Rest day',
  'Sabbath',
];

/// [plannedWeek] with [day] and the day after it changed over.
List<String> tradedWeek(LocalDate day) {
  final week = plannedWeek.toList();
  final i = day.weekday - 1;
  final moved = week.removeAt(i);
  week.insert(i + 1, moved);
  return week;
}

Finder weekRow(LocalDate day) =>
    find.byKey(ValueKey<String>('fs-week-${day.iso}'));
final Finder resetWeekButton = find.byKey(
  const ValueKey<String>('fs-reset-week'),
);

/// Opens Train and brings the last day of the week into view. Today may
/// have become a rest day, so it does not wait for today's workout.
Future<void> openWeek(WidgetTester tester, LocalDate today) async {
  await tester.tap(trainTab);
  await tester.pumpAndSettle();
  await reach(tester, weekRow(today.addDays(7 - today.weekday)));
}

/// Scrolls Train down until [target] is built, then shows it.
Future<void> reach(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 100 && target.evaluate().isEmpty; i++) {
    final list = scrollableOf(TrainPage);
    if (list.evaluate().isNotEmpty) {
      await tester.drag(list.first, const Offset(0, -150));
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

/// The titles of this week's rows as Train shows them.
List<String> shownWeek(WidgetTester tester, LocalDate today) => <String>[
  for (var i = 1; i <= 7; i++)
    tester
        .widget<FsChevronRow>(
          find.byKey(
            ValueKey<String>('fs-week-${today.addDays(i - today.weekday).iso}'),
            skipOffstage: false,
          ),
        )
        .title,
];
