import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'finish_or_discard_support.dart';
import 'workout_restart_support.dart';

/// Second file of the Discard pair. Run it after
/// `workout_discard_restart_1_start_test` left a workout in progress and
/// the app's process was stopped, on the same real day. It uninstalls the
/// app afterwards. See `finish_or_discard_support.dart`.
///
/// The day after, as a new process: the card is on Train. Discard asks
/// first, and "Keep it" keeps the workout. Discard, then the question's
/// Discard, deletes it with its set: the card is gone, the file holds no
/// workout for that day, and no box is checked.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after a kill and a reopen the next day, Discard on the card '
      'deletes the workout, and the card is gone', (tester) async {
    final yesterday = await openTheCardTheDayAfter(
      tester,
      firstFile: 'workout_discard_restart_1_start_test',
    );

    // It asks first; "Keep it" keeps it.
    await tapOnTheCard(tester, discardButton, what: 'Discard on the card');
    expect(find.byType(FsDialog), findsOneWidget);
    expect(find.text('DISCARD THIS WORKOUT?'), findsOneWidget);
    // At the largest text sizes the answers are below the foot of the box.
    await bringIntoView(tester, discardKeep);
    await showAndTap(tester, discardKeep);
    expect(find.byType(FsDialog), findsNothing);
    expect(await sessionOn(tester, yesterday), isNotNull);
    await reachAtLargerText(
      tester,
      carriedRow,
      page: TrainPage,
      what: 'the card, still there',
      fromTop: true,
    );
    expect(carriedRow, findsOneWidget);

    // Discard, and yes.
    await tapOnTheCard(tester, discardButton, what: 'Discard on the card');
    await bringIntoView(tester, discardConfirm);
    await showAndTap(tester, discardConfirm);
    expect(find.byType(FsDialog), findsNothing);

    // Gone from the file, with its set, and nothing is checked.
    await waitUntilNoWorkoutOn(tester, yesterday);
    expect(await itemStored(tester, yesterday, DayItems.workout), isFalse);

    // The card is gone from Train.
    expect(find.byType(TrainPage), findsOneWidget);
    await expectNowhereOnList(
      tester,
      carriedRow,
      page: TrainPage,
      what: 'the "Workout in progress" card',
    );
    await expectNowhereOnList(
      tester,
      discardButton,
      page: TrainPage,
      what: 'Discard',
    );
    expect(find.text('WORKOUT IN PROGRESS'), findsNothing);
  });
}
