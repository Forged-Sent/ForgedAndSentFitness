import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/workout/application/rest_alert_keeper.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

import '../../support/fs_test_support.dart';

/// The rest timer's alert, through the app as he uses it: the buttons of
/// the workout page on one side, what the phone was asked to hold on the
/// other. The phone is a [FakeRestAlerts].
///
/// The numbers in the names are the acceptance criteria of the contract's
/// section on the alert (FNS-004).

const LocalDate _monday = LocalDate(2026, 11, 9);

Finder _rest(String button, int exercise) =>
    find.byKey(ValueKey<String>('fs-rest-$button-$exercise'));

String _restTime(WidgetTester tester, int exercise) => tester
    .widget<Text>(find.byKey(ValueKey<String>('fs-rest-time-$exercise')))
    .data!;

String _goLabel(WidgetTester tester, int exercise) =>
    tester.widget<FsButton>(_rest('go', exercise)).label;

final Finder _offNotice = find.byKey(
  const ValueKey<String>('fs-rest-alerts-off'),
);

final Finder _lateNotice = find.byKey(
  const ValueKey<String>('fs-rest-alerts-late'),
);

final Finder _onTimeSetting = find.byKey(
  const ValueKey<String>('fs-rest-alerts-on-time'),
);

Future<void> _tapOnPage(WidgetTester tester, Finder finder) async {
  await showOnWorkoutPage(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Taps Finish workout and, if sets are blank, "Finish anyway".
Future<void> _finish(WidgetTester tester) async {
  await _tapOnPage(tester, finishWorkoutButton);
  final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
  if (anyway.evaluate().isNotEmpty) {
    await tester.tap(anyway);
    await tester.pumpAndSettle();
  }
}

/// The app on the lifting evening with a workout started and the first
/// exercise's rest timer on screen: two minutes, not started.
Future<AppHarness> _started(WidgetTester tester, FakeRestAlerts phone) async {
  final app = await pumpApp(
    tester,
    clock: TestClock(liftingEvening),
    restAlerts: phone,
  );
  await openTodaysWorkout(tester);
  await startWorkout(tester);
  await showOnWorkoutPage(tester, _rest('go', 0));
  return app;
}

/// The number the phone holds the alert of exercise [index] under.
Future<int> _alertId(WidgetTester tester, AppHarness app, int index) async =>
    restAlertId((await app.savedSession(tester, _monday))!.exercises[index].id);

void main() {
  setUpAll(loadAppFonts);

  final twoMinutes = liftingEvening.toUtc().add(const Duration(seconds: 120));

  group('starting a rest (1)', () {
    testWidgets('schedules exactly one alert, for the stored end of the rest', (
      tester,
    ) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      expect(phone.calls, isEmpty);

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      final lift = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(lift.restEndsAtUtc, twoMinutes);
      expect(phone.waitingAt, <int, DateTime>{
        restAlertId(lift.id): lift.restEndsAtUtc!,
      });
      expect(phone.shownIds, isEmpty);
      expect(phone.asks, 0, reason: 'The phone allows alerts already.');
      expect(_offNotice, findsNothing);
    });

    testWidgets('15 seconds more or less moves the one alert with the timer', (
      tester,
    ) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      await tester.tap(_rest('more', 0));
      await tester.pumpAndSettle();
      expect(phone.waitingAt, <int, DateTime>{
        id: twoMinutes.add(const Duration(seconds: 15)),
      });

      await tester.tap(_rest('less', 0));
      await tester.pumpAndSettle();
      await tester.tap(_rest('less', 0));
      await tester.pumpAndSettle();
      expect(phone.waitingAt, <int, DateTime>{
        id: twoMinutes.subtract(const Duration(seconds: 15)),
      });
      final lift = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(phone.waitingAt[id], lift.restEndsAtUtc);
    });

    testWidgets('two exercises resting at once each have their own alert', (
      tester,
    ) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      await _tapOnPage(tester, _rest('go', 1));

      final session = (await app.savedSession(tester, _monday))!;
      expect(phone.waitingAt, <int, DateTime>{
        restAlertId(session.exercises[0].id):
            session.exercises[0].restEndsAtUtc!,
        restAlertId(session.exercises[1].id):
            session.exercises[1].restEndsAtUtc!,
      });
    });

    testWidgets('logging a set neither starts a rest nor ends one: the timer '
        'and its alert stay as they are', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);

      // Before a rest is started: logging starts none.
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      expect(phone.calls, isEmpty);
      await showOnWorkoutPage(tester, _rest('go', 0));
      expect(_goLabel(tester, 0), 'Start');

      // During a rest: logging the next set leaves it running.
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      final held = Map<int, DateTime>.of(phone.waitingAt);
      expect(held, hasLength(1));
      await typeNumber(tester, repsField(0, 1), '5');
      await typeNumber(tester, weightField(0, 1), '135');

      expect(phone.waitingAt, held);
      final lift = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(lift.restEndsAtUtc, twoMinutes);
      expect(lift.sets[1].reps, 5);
    });
  });

  group('a rest that ends early (2)', () {
    testWidgets('Pause takes the alert back, and Resume sets it for the new '
        'end', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      app.clock.time = liftingEvening.add(const Duration(seconds: 30));
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(_goLabel(tester, 0), 'Resume');
      expect(phone.waitingAt, isEmpty);
      expect(phone.calls.last, 'take back $id');

      // A minute later he carries on: 90 seconds from then.
      app.clock.time = liftingEvening.add(const Duration(seconds: 90));
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(phone.waitingAt, <int, DateTime>{
        id: liftingEvening.toUtc().add(const Duration(seconds: 180)),
      });
    });

    testWidgets('Reset (he skips the rest) takes the alert back', (
      tester,
    ) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(phone.waitingAt, hasLength(1));

      await tester.tap(_rest('reset', 0));
      await tester.pumpAndSettle();

      expect(phone.waitingAt, isEmpty);
      expect(phone.calls.last, 'take back $id');
      expect(_goLabel(tester, 0), 'Start');
    });

    testWidgets('finishing the workout takes back the alert of a rest left '
        'running, and of every other', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      await _tapOnPage(tester, _rest('go', 1));
      expect(phone.waitingAt, hasLength(2));

      await _finish(tester);

      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
      expect(phone.waitingAt, isEmpty);
      expect(phone.shownIds, isEmpty);
    });

    testWidgets('finishing also clears an alert the phone has already shown', (
      tester,
    ) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      phone.fire(id);
      app.clock.time = liftingEvening.add(const Duration(minutes: 3));

      await _finish(tester);

      expect(phone.shownIds, isEmpty);
      expect(phone.waitingAt, isEmpty);
    });

    testWidgets('starting the rest again after it ran out clears the old '
        'alert and sets one new one', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      phone.fire(id);
      app.clock.time = liftingEvening.add(const Duration(minutes: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(_restTime(tester, 0), 'GO');

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      expect(phone.shownIds, isEmpty);
      expect(phone.waitingAt, <int, DateTime>{
        id: liftingEvening.toUtc().add(const Duration(minutes: 5)),
      });
    });
  });

  group('the permission (3)', () {
    testWidgets('nothing is asked when the app starts, when the workout page '
        'opens or when a workout starts', (tester) async {
      final phone = FakeRestAlerts();
      await _started(tester, phone);

      expect(phone.asks, 0);
      expect(_offNotice, findsNothing);
    });

    testWidgets('he is asked when he first starts a rest timer; allowed, the '
        'alert is set and nothing more is said', (tester) async {
      final phone = FakeRestAlerts();
      final app = await _started(tester, phone);

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      expect(phone.asks, 1);
      expect(phone.waitingAt, <int, DateTime>{
        await _alertId(tester, app, 0): twoMinutes,
      });
      expect(_offNotice, findsNothing);
      expect(await app.store.settings.restAlertAsked(), isTrue);
    });

    testWidgets('refused: no alert is scheduled, the timer runs on screen as '
        'before, and he is not asked again', (tester) async {
      final phone = FakeRestAlerts(answer: false);
      final app = await _started(tester, phone);

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      expect(phone.asks, 1);
      expect(phone.calls, isEmpty);
      // The timer itself is as it always was.
      expect(_goLabel(tester, 0), 'Pause');
      app.clock.time = liftingEvening.add(const Duration(seconds: 45));
      await tester.pump(const Duration(seconds: 1));
      expect(_restTime(tester, 0), '1:15');
      expect(
        (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.restEndsAtUtc,
        twoMinutes,
      );

      // Pause, resume, reset, start, another exercise: never asked again.
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      await tester.tap(_rest('reset', 0));
      await tester.pumpAndSettle();
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      await _tapOnPage(tester, _rest('go', 1));
      expect(phone.asks, 1);
      expect(phone.calls, isEmpty);

      // At zero it says go, as before.
      app.clock.time = liftingEvening.add(const Duration(minutes: 10));
      await tester.pump(const Duration(minutes: 10));
      await showOnWorkoutPage(tester, _rest('go', 0));
      expect(_restTime(tester, 0), 'GO');
      expect(phone.calls, isEmpty);
    });

    testWidgets('refused: one quiet line on the workout page says alerts are '
        'off, and it is not there before he is asked', (tester) async {
      final phone = FakeRestAlerts(answer: false);
      await _started(tester, phone);
      expect(_offNotice, findsNothing);

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_offNotice, findsOneWidget);
      expect(find.text(restAlertsOffNotice), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      // Off is all it says: the way to alerts on time is not offered.
      expect(_lateNotice, findsNothing);
      expect(_onTimeSetting, findsNothing);
    });

    testWidgets('refused, then the app is killed and started again: still '
        'not asked, and the line is still there', (tester) async {
      final phone = FakeRestAlerts(answer: false);
      final app = await _started(tester, phone);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);
      expect(_offNotice, findsOneWidget);
      await _tapOnPage(tester, _rest('reset', 0));
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      expect(phone.asks, 1);
      expect(phone.calls, isEmpty);
    });

    testWidgets('if he turns notifications on in the phone\'s settings and '
        'comes back, the running rest gets its alert and the line goes', (
      tester,
    ) async {
      final phone = FakeRestAlerts(answer: false);
      final app = await _started(tester, phone);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(phone.waitingAt, isEmpty);

      phone.permitted = true;
      await backgroundAndResume(tester);

      expect(phone.asks, 1);
      expect(phone.waitingAt, <int, DateTime>{
        await _alertId(tester, app, 0): twoMinutes,
      });
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_offNotice, findsNothing);
    });

    testWidgets('a rest timer that could not be stored asks nothing', (
      tester,
    ) async {
      final phone = FakeRestAlerts();
      final app = await _started(tester, phone);
      (app.store.workouts as TestWorkoutRepository).failNextWrite = true;

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      expect(phone.asks, 0);
      expect(phone.calls, isEmpty);
      expect(await app.store.settings.restAlertAsked(), isFalse);
    });
  });

  group('killed and started again during a rest (4)', () {
    testWidgets('the phone kept the alert: one alert, at the stored end, and '
        'nothing is asked', (tester) async {
      final phone = FakeRestAlerts();
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(phone.asks, 1);

      app.clock.time = liftingEvening.add(const Duration(seconds: 50));
      await relaunchApp(tester, app);

      expect(phone.waitingAt, <int, DateTime>{id: twoMinutes});
      expect(phone.shownIds, isEmpty);
      expect(phone.asks, 1);
      // The timer on the page counts to the same instant.
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, _rest('go', 0));
      expect(_restTime(tester, 0), '1:10');
    });

    testWidgets('the phone dropped the alert when the app was stopped: it is '
        'set again at launch, once, before any page is opened', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      phone.dropAlarms();
      phone.calls.clear();

      app.clock.time = liftingEvening.add(const Duration(seconds: 50));
      await relaunchApp(tester, app);

      expect(find.byType(WorkoutPage), findsNothing);
      expect(phone.calls, <String>['schedule $id']);
      expect(phone.waitingAt, <int, DateTime>{id: twoMinutes});
    });

    testWidgets('started again after the rest ended and the phone alerted: '
        'he is not alerted a second time', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      phone.fire(id);
      phone.calls.clear();

      app.clock.time = liftingEvening.add(const Duration(minutes: 4));
      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);

      expect(phone.calls, isEmpty);
      expect(phone.shownIds, <int>{id});
    });
  });

  group('with the app open at zero', () {
    testWidgets('he is alerted there too: if the phone has not shown the '
        'alert a moment after zero, the app has it shown, once', (
      tester,
    ) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      app.clock.time = liftingEvening.add(const Duration(seconds: 119));
      await tester.pump(const Duration(seconds: 119));
      expect(phone.shownIds, isEmpty);

      app.clock.time = liftingEvening.add(const Duration(seconds: 123));
      await tester.pump(const Duration(seconds: 4));
      expect(_restTime(tester, 0), 'GO');
      expect(phone.shownIds, <int>{id});
      expect(phone.waitingAt, isEmpty);

      app.clock.time = liftingEvening.add(const Duration(minutes: 6));
      await tester.pump(const Duration(minutes: 4));
      await backgroundAndResume(tester);
      expect(phone.calls.where((call) => call == 'show $id'), hasLength(1));
    });

    testWidgets('on another tab of the app it is the same', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      await systemBack(tester);
      await openTab(tester, 'Today');

      app.clock.time = liftingEvening.add(const Duration(seconds: 123));
      await tester.pump(const Duration(seconds: 123));

      expect(phone.shownIds, <int>{id});
    });
  });

  group('alerts on time (the maintainer\'s decision of 2026-11-29)', () {
    testWidgets('where the phone gives alerts on time the page says nothing '
        'about it', (tester) async {
      final phone = FakeRestAlerts(permitted: true);
      await _started(tester, phone);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_lateNotice, findsNothing);
      expect(_onTimeSetting, findsNothing);
      expect(phone.settingOpened, 0);
    });

    testWidgets('where it does not, the alert is set as before, one quiet '
        'line says it may come late, and nothing is opened or '
        'asked', (tester) async {
      final phone = FakeRestAlerts(permitted: true, exact: false);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();

      expect(phone.waitingAt, <int, DateTime>{id: twoMinutes});
      expect(phone.waitingExact, <int, bool>{id: false});
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_lateNotice, findsOneWidget);
      expect(find.text(restAlertsLateNotice), findsOneWidget);
      expect(_offNotice, findsNothing);
      expect(
        tester.widget<FsButton>(_onTimeSetting).label,
        'Alarms & reminders',
      );
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(phone.settingOpened, 0);
      expect(phone.asks, 0);
    });

    testWidgets('the button under the line opens the phone\'s setting; he '
        'allows it there, the running rest\'s alert is set again on time, '
        'and the line and the button go', (tester) async {
      final phone = FakeRestAlerts(permitted: true, exact: false);
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      phone.calls.clear();

      await _tapOnPage(tester, _onTimeSetting);

      expect(phone.settingOpened, 1);
      expect(phone.calls, <String>['schedule $id']);
      expect(phone.waitingExact, <int, bool>{id: true});
      expect(phone.waitingAt, <int, DateTime>{id: twoMinutes});
      expect(_lateNotice, findsNothing);
      expect(_onTimeSetting, findsNothing);
    });

    testWidgets('he opens the setting and leaves it off: the line stays, the '
        'timer and its alert are as they were', (tester) async {
      final phone = FakeRestAlerts(
        permitted: true,
        exact: false,
        exactAnswer: false,
      );
      final app = await _started(tester, phone);
      final id = await _alertId(tester, app, 0);
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      phone.calls.clear();

      await _tapOnPage(tester, _onTimeSetting);

      expect(phone.settingOpened, 1);
      expect(phone.calls, isEmpty);
      expect(phone.waitingAt, <int, DateTime>{id: twoMinutes});
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_lateNotice, findsOneWidget);
      expect(_onTimeSetting, findsOneWidget);
      await showOnWorkoutPage(tester, _rest('go', 0));
      expect(_goLabel(tester, 0), 'Pause');
    });

    testWidgets('the line is not there before a workout is started, nor '
        'after it is finished', (tester) async {
      final phone = FakeRestAlerts(permitted: true, exact: false);
      await pumpApp(
        tester,
        clock: TestClock(liftingEvening),
        restAlerts: phone,
      );
      await openTodaysWorkout(tester);
      expect(_lateNotice, findsNothing);

      await startWorkout(tester);
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_lateNotice, findsOneWidget);

      await _finish(tester);
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_lateNotice, findsNothing);
    });
  });

  group('where the platform has no alerts (the web preview)', () {
    testWidgets('nothing is asked, set or said, and the timer works', (
      tester,
    ) async {
      final phone = FakeRestAlerts(supported: false);
      final app = await _started(tester, phone);

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      app.clock.time = liftingEvening.add(const Duration(seconds: 45));
      await tester.pump(const Duration(seconds: 1));

      expect(_restTime(tester, 0), '1:15');
      expect(phone.asks, 0);
      expect(phone.calls, isEmpty);
      expect(await app.store.settings.restAlertAsked(), isFalse);
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_offNotice, findsNothing);
    });
  });
}
