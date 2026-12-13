import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import 'device_walk_support.dart';
import 'workout_restart_support.dart';

/// Shared by the three parts of the rest-day workout test: record
/// `2026-12-05-rest-day-activity`, choice A, decided by the maintainer on
/// 2026-12-12. On the optional fourth day while it is off he can still
/// start that day's workout, from a small button, and finishing it does
/// not check Today's Workout box, which stays "Rest day".
///
/// Three files, each a new process, run one after the other on the same
/// real day, starting with the app not installed:
///
///     flutter test integration_test/rest_day_workout_restart_1_friday_test.dart -d <device> --no-uninstall
///     flutter test integration_test/rest_day_workout_restart_2_saturday_test.dart -d <device> --no-uninstall
///     flutter test integration_test/rest_day_workout_restart_3_reopen_test.dart -d <device>
///
/// The first starts the app on the coming Friday (today, if it is one) and
/// opens Train, which stores his plan: the default plan, whose week runs
/// Monday to Sunday with the fourth day, Saturday, off. A plan made on a
/// Saturday would start on the Monday after it, so the first part is what
/// puts Saturday inside his plan. The second starts the app on that
/// Saturday, starts the day's workout from the small button, finishes it,
/// and checks the box. The third starts it on the same Saturday again, in
/// a new process, and checks the box and Train once more. It uninstalls
/// the app afterwards.
///
/// **The clock.** `OnWeekdayClock` moves the phone's clock forward by whole
/// days, and still runs: run the three on one real day, and not in the
/// last minutes of it.

/// The coming Friday, today if it is one: the first part's day.
OnWeekdayClock fridayClock() => OnWeekdayClock(DateTime.friday);

/// The Saturday after it: the optional fourth day of the plan the first
/// part stored, which is off.
OnWeekdayClock saturdayClock() => OnWeekdayClock(DateTime.friday, daysLater: 1);

/// "Do the optional workout", under the line on Train's first card.
final Finder optionalWorkoutButton = find.byKey(
  const ValueKey<String>('fs-train-optional-workout'),
);

/// The line above the small start button on the day's workout page.
final Finder restDayNotice = find.byKey(
  const ValueKey<String>('fs-workout-rest-day'),
);

final Finder trainStatus = find.byKey(
  const ValueKey<String>('fs-train-status'),
);

final Finder trainMessage = find.byKey(
  const ValueKey<String>('fs-train-message'),
);

/// The title of the workout the program holds for the fourth day of its
/// first weeks.
const String optionalTitle = 'Optional: Full Body Volume: Goblet Squat';

/// The line on Train's first card.
const String offDayLine = 'Rest day. The optional 4th training day is off.';

/// The one set he logs before he finishes: the first set of the first
/// lift, a goblet squat, which needs a weight in a full gym.
const (String reps, String weight) loggedSet = ('8', '35');

/// How the locked summary shows [loggedSet].
const String loggedSetLine = '8 reps × 35 lb';

/// Checks that Today's Workout box on [day] reads "Rest day", offers no
/// tap and is not checked, on the screen and in the database file, and
/// that the ring counts six boxes, none of them done.
Future<void> expectRestDayBox(WidgetTester tester, LocalDate day) async {
  await tester.tap(todayTab);
  await tester.pumpAndSettle();
  await waitForToday(tester);
  await topOfToday(tester);
  await reachAtLargerText(
    tester,
    find.byType(FsProgressRing),
    page: TodayPage,
    what: 'the ring',
  );
  final ring = tester.widget<FsProgressRing>(find.byType(FsProgressRing));
  expect(ring.total, 6);
  expect(ring.done, 0);

  await tester.scrollUntilVisible(
    workoutBox,
    120,
    scrollable: scrollableOf(TodayPage).first,
  );
  await tester.pumpAndSettle();
  final box = tester.widget<FsBoxRow>(workoutBox);
  expect(box.subtitle, 'Rest day');
  expect(box.checked, isFalse);
  expect(box.onTap, isNull);
  expect(await itemStored(tester, day, 'workout'), isFalse);
}

/// Opens Train and waits for its first card to say where the day stands.
Future<void> openTrainOnRestDay(WidgetTester tester) async {
  await tester.tap(trainTab);
  await tester.pumpAndSettle();
  await pumpUntilFound(tester, trainStatus);
  expect(tester.widget<FsLabelCaps>(trainStatus).text, 'Rest day');
}
