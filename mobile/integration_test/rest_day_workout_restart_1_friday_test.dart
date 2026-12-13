import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'rest_day_workout_support.dart';
import 'workout_restart_support.dart';

/// First part of the rest-day workout test. See
/// `rest_day_workout_support.dart` for the three parts and how they are
/// run; this one is run with `--no-uninstall`.
///
/// The app starts on the coming Friday, a lifting day, and Train stores
/// his plan, with the fourth day, the next day, off. Saturday's row in
/// "Your week" says so and opens nothing, as any rest day's row.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('on Friday Train stores his plan, and Saturday, the optional '
      'fourth day, is a rest day whose row opens nothing', (tester) async {
    final clock = fridayClock();
    await startAppOn(tester, clock);
    final friday = LocalDate.of(clock.now());
    expect(friday.weekday, DateTime.friday);

    final store = storeOf(tester);
    expect(
      await store.workouts.watchPlan(store.ownerId).first,
      isNull,
      reason:
          'A plan is already stored. Start the set with the app not '
          'installed.',
    );

    // Train makes and stores the default plan the first time it opens.
    await openTrain(tester);
    final plan = await store.workouts.watchPlan(store.ownerId).first;
    expect(plan, isNotNull);
    expect(plan!.fourthDay, isFalse);

    // Saturday is in his plan's week, and it is off.
    final saturday = friday.addDays(1);
    final row = find.byKey(ValueKey<String>('fs-week-${saturday.iso}'));
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: scrollableOf(TrainPage).first,
    );
    await tester.pumpAndSettle();
    final week = tester.widget<FsChevronRow>(row);
    expect(week.title, 'Rest day');
    expect(week.subtitle, 'Optional day is off');
    expect(week.onTap, isNull);
    expect(week.mark, FsRowMark.none);
  });
}
