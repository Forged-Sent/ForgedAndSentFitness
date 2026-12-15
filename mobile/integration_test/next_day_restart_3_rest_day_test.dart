import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/date_text.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart' show devotionalBox;
import 'settings_restart_support.dart';
import 'workout_restart_support.dart';

/// Third part of the next-day restart test. Run it after the first two,
/// on the same real day; with it in the set, the second part is run with
/// `--no-uninstall` and this one uninstalls the app:
///
///     flutter test integration_test/next_day_restart_1_first_day_test.dart -d <device> --no-uninstall
///     flutter test integration_test/next_day_restart_2_day_after_test.dart -d <device> --no-uninstall
///     flutter test integration_test/next_day_restart_3_rest_day_test.dart -d <device>
///
/// The app starts on the Sunday after the first part's lifting day: the
/// weekly rest day of the plan the first part's visit to Train stored. On
/// a rest day the Workout box is not a to-do (the maintainer, 2026-11-21):
/// it reads "Rest day", offers no tap and no point value, and is left out
/// of the ring, which counts six boxes; it shows no value also when the
/// preview switch is on. Train says the same and offers no session to
/// open. The streak has ended unless yesterday was read (Q6).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the rest day after: the Workout box reads "Rest day" and '
      'is not a to-do, and Train offers no session', (tester) async {
    final lifting = LocalDate.of(LaterDayClock(daysLater: 0).now());
    final clock = LaterDayClock(daysLater: DateTime.sunday - lifting.weekday);
    await startAppOn(tester, clock);
    final sunday = LocalDate.of(clock.now());
    expect(sunday.weekday, DateTime.sunday);
    expect(heroOf(tester).kicker, heroDateLine(sunday));

    // The new process opened the file of the first two parts: the workout
    // begun on the lifting day and finished the day after.
    final earlier = await sessionOn(tester, lifting);
    expect(
      earlier,
      isNotNull,
      reason:
          'No workout is stored for the lifting day. Run the first two '
          'parts first, each with --no-uninstall, on the same real day.',
    );
    expect(earlier!.finished, isTrue);

    // Decision Q6: two days read, the lifting day and the day after. The
    // streak still stands only if the second of them was yesterday.
    final readYesterday = lifting.addDays(1) == sunday.addDays(-1);
    expect(heroOf(tester).note, streakLine(readYesterday ? 2 : 0));

    // The ring leaves the Workout box out: six boxes, not seven. At larger
    // text sizes it is below Today's header, off the screen.
    await reachAtLargerText(
      tester,
      find.byType(FsProgressRing),
      page: TodayPage,
      what: 'the ring',
    );
    final ring = tester.widget<FsProgressRing>(find.byType(FsProgressRing));
    expect(ring.total, 6);
    expect(ring.done, 0);
    // And the Body line beside it counts three boxes, not four.
    expect(await panelCount(tester, 'Spirit'), '0 of 2');
    expect(await panelCount(tester, 'Body'), '0 of 3');
    expect(await panelCount(tester, 'Brotherhood'), '0 of 1');

    // The Workout box says what the day is, and is not a to-do.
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
    expect(box.points, isNull);
    await tester.tap(workoutBox, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.byType(TrainPage), findsNothing);

    // With the preview switch on, a box that is a to-do shows its value,
    // and the rest-day box still shows none.
    await topOfToday(tester);
    await tester.tap(heroButton('profile'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    await showAndTap(tester, pointsSwitch);
    await waitFor(
      tester,
      () => switchIsOn(tester),
      what: 'the preview switch to be saved as on',
    );
    await backFrom(tester, SettingsPage);
    await tester.scrollUntilVisible(
      workoutBox,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    await tester.pumpAndSettle();
    expect(pointsNotice, findsOneWidget);
    expect(pointsOf(tester, devotionalBox), matches(RegExp(r'^\+\d+ pts?$')));
    expect(pointsOf(tester, workoutBox), isNull);

    // Train says the same, and has no session to open today.
    await tester.tap(trainTab);
    await tester.pumpAndSettle();
    final status = find.byKey(const ValueKey<String>('fs-train-status'));
    await pumpUntilFound(tester, status);
    expect(tester.widget<FsLabelCaps>(status).text, 'Rest day');
    expect(trainTodayRow, findsNothing);
    final message = find.byKey(const ValueKey<String>('fs-train-message'));
    expect(tester.widget<Text>(message).data, startsWith('Sabbath.'));

    // In "Your week" the rest day is a row that opens nothing, and the
    // lifting day shows its finished workout.
    final restRow = find.byKey(ValueKey<String>('fs-week-${sunday.iso}'));
    await tester.scrollUntilVisible(
      restRow,
      200,
      scrollable: scrollableOf(TrainPage).first,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FsChevronRow>(restRow).onTap, isNull);
    final liftingRow = tester.widget<FsChevronRow>(
      find.byKey(ValueKey<String>('fs-week-${lifting.iso}')),
    );
    expect(liftingRow.mark, FsRowMark.check);
  });
}
