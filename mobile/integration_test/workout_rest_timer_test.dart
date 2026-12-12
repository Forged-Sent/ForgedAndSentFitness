import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_restart_support.dart';

/// The rest timer on a device, against the phone's own clock, in one
/// process:
///
///     flutter test integration_test/workout_rest_timer_test.dart -d <device>
///
/// Start with the app not installed; it ends by uninstalling the app. The
/// app starts on the next lifting day, like the workout restart test. See
/// `device_walk_support.dart`.
///
/// The first lift's timer starts at the two minutes its prescription
/// writes. 15 seconds more and less; Start counts down in real seconds;
/// Pause holds it; Resume goes on; Reset puts it back. At the lower limit
/// of 15 seconds "−15" does nothing, and a rest left to run reads "GO" at
/// zero.
///
/// **The phone's prompt.** At the first rest ever started on an install
/// the phone asks whether the app may send notifications. This test needs
/// no answer and gives none: the timer on the page works the same while
/// the prompt is open. Whether the alert itself comes, on time and on a
/// locked phone, is `rest_alert_test.dart`'s to prove, with a hand on the
/// phone; this test proves nothing about it.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the rest timer: 15 seconds more and less, Start, Pause, '
      'Resume and Reset in real seconds, and "GO" at zero', (tester) async {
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

    final time = find.byKey(const ValueKey<String>('fs-rest-time-0'));
    final less = find.byKey(const ValueKey<String>('fs-rest-less-0'));
    final more = find.byKey(const ValueKey<String>('fs-rest-more-0'));
    final go = find.byKey(const ValueKey<String>('fs-rest-go-0'));
    final reset = find.byKey(const ValueKey<String>('fs-rest-reset-0'));

    String shown() => tester.widget<Text>(time).data!;
    int left() => clockSeconds(shown());
    String goLabel() => tester.widget<FsButton>(go).label;
    Future<void> press(Finder button) async {
      await showOnWorkoutPage(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> realSeconds(int seconds) =>
        tester.pump(Duration(seconds: seconds));

    // The first lift's prescription writes "rest 2 min".
    await showOnWorkoutPage(tester, time);
    expect(shown(), '2:00');
    expect(goLabel(), 'Start');

    // 15 seconds more, and less, before it runs.
    await press(more);
    await waitFor(tester, () => shown() == '2:15', what: 'the timer at 2:15');
    await press(less);
    await waitFor(tester, () => shown() == '2:00', what: 'the timer at 2:00');

    // Start. It counts down with the phone's clock.
    // ignore: avoid_print
    print(
      'DEVICE TEST: the first rest is about to start. The phone may ask '
      'to allow notifications; this test needs no answer.',
    );
    await press(go);
    await waitFor(tester, () => goLabel() == 'Pause', what: 'a running rest');
    final started = left();
    expect(started, inInclusiveRange(115, 120));
    await realSeconds(4);
    await tester.pump();
    final afterFour = left();
    expect(started - afterFour, inInclusiveRange(3, 7));
    // The store holds the instant it counts down to.
    final running = (await sessionOn(tester, day))!.exercises.first;
    expect(running.restEndsAtUtc, isNotNull);
    final stored = running.restEndsAtUtc!
        .difference(clock.now().toUtc())
        .inSeconds;
    expect((stored - left()).abs(), lessThanOrEqualTo(3));

    // Pause holds it where it is.
    await press(go);
    await waitFor(tester, () => goLabel() == 'Resume', what: 'a paused rest');
    final paused = left();
    await realSeconds(3);
    await tester.pump();
    expect(left(), paused);
    expect(
      (await sessionOn(tester, day))!.exercises.first.restEndsAtUtc,
      isNull,
    );

    // Resume goes on from there.
    await press(go);
    await waitFor(tester, () => goLabel() == 'Pause', what: 'a resumed rest');
    await realSeconds(3);
    await tester.pump();
    final resumed = left();
    expect(paused - resumed, inInclusiveRange(2, 6));

    // 15 seconds more while it runs.
    await press(more);
    await waitFor(
      tester,
      () => left() > resumed + 8,
      what: 'the running rest to gain 15 seconds',
    );
    expect(left() - resumed, inInclusiveRange(9, 15));

    // Reset: stopped, and back at its full length.
    await press(reset);
    await waitFor(tester, () => goLabel() == 'Start', what: 'a reset rest');
    expect(left(), inInclusiveRange(120, 135));
    expect(
      (await sessionOn(tester, day))!.exercises.first.restEndsAtUtc,
      isNull,
    );

    // Down to the lower limit, 15 seconds, where "−15" does nothing.
    for (var i = 0; i < 12 && left() > 15; i++) {
      final before = left();
      await press(less);
      await waitFor(
        tester,
        () => left() < before,
        what: 'the timer to lose 15 seconds from $before',
      );
    }
    expect(shown(), '0:15');
    await press(less);
    await realSeconds(1);
    await tester.pump();
    expect(shown(), '0:15');

    // A rest left to run reads "GO" at zero.
    await press(go);
    await waitFor(tester, () => goLabel() == 'Pause', what: 'a running rest');
    await waitFor(
      tester,
      () => shown() == 'GO',
      what: 'the rest to reach zero and read "GO"',
      seconds: 25,
    );
    expect(tester.widget<Text>(time).semanticsLabel, 'Rest is over');
    await deviceShot(tester, 'rest-timer-go');

    // Reset clears it.
    await press(reset);
    await waitFor(tester, () => shown() != 'GO', what: 'a reset rest');
    expect(goLabel(), 'Start');
  });
}
