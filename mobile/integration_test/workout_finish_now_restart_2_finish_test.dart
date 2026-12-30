import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_number_field.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'finish_or_discard_support.dart';
import 'workout_restart_support.dart';

/// Second file of the "Finish now" pair. Run it after
/// `workout_finish_now_restart_1_start_test` left a workout in progress and
/// the app's process was stopped, on the same real day. It uninstalls the
/// app afterwards. See `finish_or_discard_support.dart`.
///
/// The day after, as a new process: the card is on Train. "Finish now"
/// opens yesterday's workout and does what its Finish button does: the
/// other sets are blank, so it asks first, and "Finish anyway" locks it.
/// The box of the day it was started on is checked, not today's, and the
/// card is gone from Train.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after a kill and a reopen the next day, "Finish now" on the '
      'card finishes the workout on the day he started, and the card is '
      'gone', (tester) async {
    final yesterday = await openTheCardTheDayAfter(
      tester,
      firstFile: 'workout_finish_now_restart_1_start_test',
    );
    final today = yesterday.addDays(1);
    final found = (await sessionOn(tester, yesterday))!;

    await tapOnTheCard(
      tester,
      finishNowButton,
      what: '"Finish now" on the card',
    );

    // Yesterday's page, and the question its own Finish asks.
    for (
      var i = 0;
      i < 100 && find.byType(WorkoutPage).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.widget<WorkoutPage>(find.byType(WorkoutPage)).day, yesterday);
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    await pumpUntilFound(tester, anyway);
    // At the largest text sizes it is below the foot of the dialog.
    await bringIntoView(tester, anyway);
    await tester.tap(anyway);
    await tester.pumpAndSettle();

    // Locked, with the set from the first day.
    await reachOnWorkoutPage(
      tester,
      lockedSummary,
      what: 'the locked summary',
      fromTop: true,
    );
    await pumpUntilFound(tester, lockedSummary);
    await expectNowhereOnWorkoutPage(
      tester,
      find.byType(FsNumberField),
      what: 'a number box',
    );
    expect(find.text('5 reps × 135 lb'), findsOneWidget);

    // In the file: finished, the same workout, on the day it was started,
    // and that day's box is the one checked.
    final finished = (await sessionOn(tester, yesterday))!;
    expect(finished.finished, isTrue);
    expect(finished.id, found.id);
    expect(finished.day, yesterday);
    expect(await itemStored(tester, yesterday, DayItems.workout), isTrue);
    expect(await itemStored(tester, today, DayItems.workout), isFalse);
    expect(await sessionOn(tester, today), isNull);

    // Back on Train the card is gone.
    await backFrom(tester, WorkoutPage);
    expect(find.byType(TrainPage), findsOneWidget);
    await expectNowhereOnList(
      tester,
      carriedRow,
      page: TrainPage,
      what: 'the "Workout in progress" card',
    );
    expect(find.text('WORKOUT IN PROGRESS'), findsNothing);
  });
}
