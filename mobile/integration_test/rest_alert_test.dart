import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/rest_alerts.dart';
import 'package:forged_and_sent/src/features/workout/application/rest_alert_keeper.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:integration_test/integration_test.dart';

import 'workout_restart_support.dart';

/// Device test for the rest timer's alert: on a real device, starting a
/// rest has the phone hold one alert for the moment the rest ends, the
/// phone shows it while the app is in the background and the screen is
/// locked, and putting the timer back takes the alert away again.
///
///     flutter test integration_test/rest_alert_test.dart -d <device>
///
/// One file, one process. It runs on the next lifting day, like the
/// workout restart test, and **starts with the app not installed**: it
/// must be the first time a rest is started, because that is when the
/// phone asks him to allow notifications.
///
/// **This test needs a hand from outside the app**, twice. A test cannot
/// answer the phone's own prompt, press Home or lock the screen, and
/// while the app is in the background it does not run. `mobile/README.md`
/// ("The rest alert test") gives the `adb` commands:
///
///  1. When it prints `DEVICE TEST: answer the phone's prompt`, tap
///     **Allow** on the prompt.
///  2. When it prints `DEVICE TEST: rest alert set`, send the app to the
///     background and lock the screen. Leave it so until the moment the
///     line names has passed, and read the phone's own record of the
///     notification then: that record, not this test, is the proof that
///     the alert was shown at the end of the rest. Then unlock the phone
///     and bring the app back. The test carries on from there.
///
///  3. Only with `--dart-define=FS_REST_ON_TIME=setting`, between the two:
///     when it prints `DEVICE TEST: the phone's Alarms & reminders setting
///     is open`, switch the setting on and go back to the app.
///
/// What the test itself checks is what the phone tells the app: one alert
/// waiting after the start, for the stored end of the rest; shown, and no
/// longer waiting, after the rest; none after Reset. Then, with the app
/// left open: a second rest is alerted within a few seconds of its end.
/// Then a third start clears the shown alert and holds one waiting, and
/// Pause takes that back.
///
/// **On time or late.** On Android 14 and later a newly installed app may
/// not set exact alarms, so the page must say that alerts can come late
/// and offer the button to the phone's setting; the test checks both. It
/// presses the button only when asked to (above), and then checks that
/// the phone gives alerts on time afterwards and that the line is gone.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// How long the rest in this test is. Long enough to answer the prompt,
  /// leave the app and lock the phone; short enough to wait for. Another
  /// length, in steps of 15 seconds, to measure with:
  /// `--dart-define=FS_REST_SECONDS=180`.
  const restSeconds = int.fromEnvironment('FS_REST_SECONDS', defaultValue: 60);

  /// `setting`: press the page's button to the phone's "Alarms &
  /// reminders" setting and wait for it to be switched on from outside.
  const onTimeMode = String.fromEnvironment('FS_REST_ON_TIME');

  /// How long after the rest's end the test waits before it looks again.
  /// Without an exact-alarm permission Android may give the alert late.
  const slack = Duration(seconds: 75);

  final lateNotice = find.byKey(const ValueKey<String>('fs-rest-alerts-late'));
  final onTimeButton = find.byKey(
    const ValueKey<String>('fs-rest-alerts-on-time'),
  );

  final less = find.byKey(const ValueKey<String>('fs-rest-less-0'));
  final more = find.byKey(const ValueKey<String>('fs-rest-more-0'));
  final go = find.byKey(const ValueKey<String>('fs-rest-go-0'));
  final reset = find.byKey(const ValueKey<String>('fs-rest-reset-0'));

  testWidgets('a started rest is alerted by the phone, and Reset and Pause '
      'take the alert back', (tester) async {
    final clock = await startAppOnLiftingDay(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final alerts = container.read(restAlertsProvider);
    final keeper = container.read(restAlertKeeperProvider);
    final clockAhead = container.read(restAlertClockAheadProvider);
    expect(alerts.supported, isTrue, reason: 'This device has no rest alerts.');
    expect(
      await alerts.allowed(),
      isFalse,
      reason:
          'Notifications are already allowed, so the phone will not ask. '
          'Uninstall the app from the device and run the test again.',
    );

    await openTodaysWorkout(tester);
    expect(
      await storedSession(tester, clock),
      isNull,
      reason:
          'A workout is already stored for this day. Uninstall the app '
          'from the device and run the test again.',
    );
    await tester.tap(startWorkoutButton);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
    await tester.ensureVisible(prayerAmenButton);
    await tester.pumpAndSettle();
    await tester.tap(prayerAmenButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, workoutClock);

    Future<void> expectAlerts({
      Set<int> waiting = const <int>{},
      Set<int> shown = const <int>{},
    }) async {
      await keeper.settled();
      expect((await alerts.waiting()).keys.toSet(), waiting, reason: 'waiting');
      final onScreen = await alerts.shown();
      expect(
        <int>[for (final alert in onScreen) alert.id],
        shown.toList(),
        reason: 'shown',
      );
    }

    /// When the first lift's running rest ends, by the phone's clock.
    Future<DateTime> restEndOnPhone() async {
      final lift = (await storedSession(tester, clock))!.exercises.first;
      expect(lift.restEndsAtUtc, isNotNull, reason: 'No rest is running.');
      return lift.restEndsAtUtc!.subtract(clockAhead()).toLocal();
    }

    // Nothing is asked, and nothing is held, before a rest is started.
    await keeper.settled();
    expect(await alerts.allowed(), isFalse);
    await expectAlerts();

    // The first lift's rest, set to the length this test uses.
    await showOnWorkoutPage(tester, go);
    var lift = (await storedSession(tester, clock))!.exercises.first;
    for (var taps = 0; taps < 50; taps++) {
      if (lift.restBaseSeconds == restSeconds) break;
      await tester.tap(lift.restBaseSeconds > restSeconds ? less : more);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      lift = (await storedSession(tester, clock))!.exercises.first;
    }
    expect(lift.restBaseSeconds, restSeconds);
    final id = restAlertId(lift.id);

    // Start. This is the first rest he ever starts, so the phone asks.
    await tester.tap(go);
    await tester.pump(const Duration(milliseconds: 500));
    // ignore: avoid_print
    print("DEVICE TEST: answer the phone's prompt (Allow)");
    // The rest is running while the prompt is open, so the answer has to
    // come soon: twenty seconds, and enough of the rest must be left after
    // it to leave the app and lock the phone in.
    for (var i = 0; i < 40 && !await alerts.allowed(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(
      await alerts.allowed(),
      isTrue,
      reason: 'The prompt was not answered with Allow within 20 seconds.',
    );
    await keeper.settled();

    // On time, or late: what the phone says, and what the page says.
    final onTime = await alerts.onTime();
    // ignore: avoid_print
    print('DEVICE TEST: the phone gives alerts on time: $onTime');
    if (onTime) {
      expect(lateNotice, findsNothing);
    } else {
      // The line and its button are at the top of the page.
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(WorkoutPage),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(lateNotice, findsOneWidget);
      if (onTimeMode == 'setting') {
        await tester.tap(onTimeButton);
        // ignore: avoid_print
        print(
          "DEVICE TEST: the phone's Alarms & reminders setting is open. "
          'Switch it on and come back.',
        );
        for (var i = 0; i < 80 && !await alerts.onTime(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        expect(
          await alerts.onTime(),
          isTrue,
          reason: 'The setting was not switched on within 40 seconds.',
        );
        // Back in the app: the keeper sets the alert again, on time, and
        // the line goes.
        for (var i = 0; i < 40 && lateNotice.evaluate().isNotEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(lateNotice, findsNothing);
        expect(onTimeButton, findsNothing);
        // ignore: avoid_print
        print('DEVICE TEST: the phone gives alerts on time now');
      }
    }
    await keeper.settled();

    // One alert, for this rest. The timer on the page is running.
    final phoneEnd = await restEndOnPhone();
    expect(
      phoneEnd.difference(DateTime.now()),
      greaterThan(const Duration(seconds: 25)),
      reason:
          'Too little of the rest is left to leave the app and lock the '
          'phone in. Remove the app and start the test again.',
    );
    await expectAlerts(waiting: <int>{id});
    final storedEnd = (await storedSession(
      tester,
      clock,
    ))!.exercises.first.restEndsAtUtc!;
    expect(
      (await alerts.waiting())[id]?.isAtSameMomentAs(storedEnd),
      isTrue,
      reason: 'The waiting alert does not carry the stored end of the rest.',
    );
    // ignore: avoid_print
    print(
      'DEVICE TEST: rest alert set, id $id, for $phoneEnd by the phone clock. '
      'Leave the app and lock the screen until '
      '${phoneEnd.add(slack)}.',
    );

    // Away from the app. It carries on from here when it is brought back.
    while (DateTime.now().isBefore(phoneEnd.add(slack))) {
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('DEVICE TEST: back at ${DateTime.now()}');

    // The rest ran out and he was alerted: the alert is shown and no
    // longer waiting. It is left for him to see.
    await expectAlerts(shown: <int>{id});
    expect(
      (await alerts.shown()).single.endsAtUtc?.isAtSameMomentAs(storedEnd),
      isTrue,
      reason: 'The shown alert does not carry the stored end of the rest.',
    );

    // Reset puts the timer back and clears the alert.
    await showOnWorkoutPage(tester, reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await expectAlerts();

    // A second rest, with the app left open. It asks nothing, and he is
    // alerted within a few seconds of its end.
    await tester.tap(go);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await expectAlerts(waiting: <int>{id});
    final secondEnd = await restEndOnPhone();
    // ignore: avoid_print
    print('DEVICE TEST: second rest, app open, ends $secondEnd');
    while (DateTime.now().isBefore(secondEnd)) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    for (var i = 0; i < 10 && (await alerts.shown()).isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    // ignore: avoid_print
    print('DEVICE TEST: alerted in the open app by ${DateTime.now()}');
    expect(
      DateTime.now().difference(secondEnd),
      lessThan(const Duration(seconds: 6)),
      reason: 'With the app open the alert came late.',
    );
    await expectAlerts(shown: <int>{id});

    // A third start clears the alert of the rest before it and holds one
    // waiting; Pause takes that back.
    await tester.tap(go);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await expectAlerts(waiting: <int>{id});
    await tester.tap(go);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await expectAlerts();
    // ignore: avoid_print
    print('DEVICE TEST: Reset and Pause each took the alert back');
  });
}
