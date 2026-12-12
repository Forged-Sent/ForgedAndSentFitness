import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'keyboard_support.dart';
import 'workout_restart_support.dart';

/// A set's box with the phone's own keyboard open. See
/// `keyboard_support.dart` for how this is run and what it needs. The app
/// starts on the next lifting day, like the workout restart test.
///
/// During a workout he taps a reps box that stands at the foot of the
/// page, where the keyboard is about to be. The page becomes shorter and
/// brings that box into view above the keyboard, and what he types goes
/// into it and is stored.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the set box he taps at the foot of the page is in view '
      'above the phone’s keyboard, and takes what he types', (tester) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());
    expect(
      await sessionOn(tester, day),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'and run the test again.',
    );

    await openTodaysWorkout(tester);
    await showAndTap(tester, startWorkoutButton);
    await showAndTap(tester, prayerAmenButton);
    await pumpUntilFound(tester, workoutClock);
    await pumpUntilFound(tester, repsField(0, 0));

    final page = scrollableOf(WorkoutPage).first;
    Rect pageRect() => tester.getRect(page);

    // The last set of the second lift, brought to the foot of the page.
    final field = repsField(1, 2);
    await showOnWorkoutPage(tester, field);
    await Scrollable.ensureVisible(tester.element(field), alignment: 1);
    await tester.pumpAndSettle();
    expect(keyboardHeight(tester), 0);
    final footBefore = pageRect().bottom;
    expect(footBefore - tester.getRect(field).bottom, lessThan(40));

    // He taps it. The keyboard opens over where the box was.
    await tester.tap(field);
    await waitForKeyboard(tester);
    final keyboard = keyboardHeight(tester);
    final screen =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    await deviceShot(tester, 'keyboard-workout');
    expect(pageRect().bottom, lessThan(footBefore - 100));
    expect(pageRect().bottom, lessThanOrEqualTo(screen - keyboard + 1));

    // The box is on the page, above the keyboard, where a tap lands.
    final box = tester.getRect(field);
    expect(box.top, greaterThanOrEqualTo(pageRect().top - 1));
    expect(box.bottom, lessThanOrEqualTo(pageRect().bottom + 1));
    expect(tapLandsOn(tester, field), isTrue);

    // What he types goes into that box, and into the database file.
    await tester.enterText(field, '7');
    await settleAroundKeyboard(tester);
    expect(shownIn(tester, field), '7');
    await waitFor(
      tester,
      () => tester.getRect(field).bottom <= pageRect().bottom + 1,
      what: 'the box to stay above the keyboard after typing',
    );
    Future<int?> storedReps() async =>
        (await sessionOn(tester, day))!.exercises[1].sets[2].reps;
    for (var i = 0; i < 50 && await storedReps() != 7; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(await storedReps(), 7);
  });
}
