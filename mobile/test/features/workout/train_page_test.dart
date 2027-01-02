import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_view_model.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show AskedOfAWeek, newSession;

FsChevronRow _weekRow(WidgetTester tester, LocalDate day) => tester
    .widget<FsChevronRow>(find.byKey(ValueKey<String>('fs-week-${day.iso}')));

String _status(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('fs-train-status')),
        matching: find.byType(Text),
      ),
    )
    .data!;

/// Puts another order of the week in the store, behind the pages' backs.
Future<void> orderWeekOf(
  WidgetTester tester,
  LocalStore store,
  LocalDate week,
  WeekOrder? Function(WeekOrder? stored, Map<LocalDate, String> started) change,
) async {
  final done = await tester.runAsync(
    () => store.workouts.orderWeek(store.ownerId, week, change),
  );
  expect(done, isTrue);
}

void main() {
  setUpAll(loadAppFonts);

  const monday = LocalDate(2026, 11, 9);

  testWidgets('Train shows today and this week, Monday to Sunday', (
    tester,
  ) async {
    // Tuesday, November 10: a recovery day of the plan's first week.
    final app = await pumpApp(tester);
    await openTab(tester, 'Train');

    // Another Train card can use the same store as its identity. The
    // week must be keyed independently of that sibling.
    expect(
      find.ancestor(
        of: find.text('Your week'),
        matching: find.byKey(ObjectKey(app.store)),
      ),
      findsNothing,
    );
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.text('TRAIN'), findsWidgets);
    expect(find.text('STRENGTH IS FOR SERVING'), findsOneWidget);
    expect(find.text('TUESDAY, NOVEMBER 10'), findsOneWidget);
    expect(_status(tester), 'READY TO TRAIN');

    final today = tester.widget<FsChevronRow>(trainTodayRow);
    expect(today.title, 'Active Recovery: Zone 2 Cardio');
    expect(today.subtitle, 'Recovery · 30 min · Tap to open');
    expect(today.mark, FsRowMark.chevron);

    expect(find.text('Your week'), findsOneWidget);
    final rows = <FsChevronRow>[
      for (var i = 0; i < 7; i++) _weekRow(tester, monday.addDays(i)),
    ];
    expect(rows.map((row) => row.title), <String>[
      'Full Body A: Back Squat',
      'Active Recovery: Zone 2 Cardio',
      'Full Body B: Deadlift',
      'Active Recovery: Zone 2 Cardio',
      'Full Body C: Bench Press',
      'Rest day',
      'Sabbath',
    ]);
    expect(rows.map((row) => row.subtitle), <String>[
      'Core · 45 min',
      'Today · Recovery · 30 min',
      'Core · 45 min',
      'Recovery · 30 min',
      'Core · 45 min',
      'Optional day is off',
      'Rest, worship, family',
    ]);
    // Today's row stands out; days with a session open it; the others
    // are plain text.
    expect(rows[1].emphasis, FsRowEmphasis.current);
    expect(rows[0].emphasis, FsRowEmphasis.plain);
    expect(rows.take(5).every((row) => row.onTap != null), isTrue);
    expect(rows.take(5).every((row) => row.mark == FsRowMark.chevron), isTrue);
    expect(rows[5].onTap, isNull);
    expect(rows[6].onTap, isNull);
    expect(rows[5].dim, isTrue);
    expect(rows[6].mark, FsRowMark.none);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new member gets a session on his next lifting day, not '
      'next week (review finding U1)', (tester) async {
    // He first opens the app on a Thursday.
    final clock = TestClock(DateTime(2026, 11, 12, 7, 30));
    await pumpApp(tester, clock: clock);
    await openTab(tester, 'Train');

    // Friday, tomorrow, is a lifting day of week 1, not "Plan starts".
    final friday = _weekRow(tester, monday.addDays(4));
    expect(friday.title, 'Full Body C: Bench Press');
    expect(friday.onTap, isNotNull);
    expect(find.textContaining('Plan starts'), findsNothing);
    // Today has its recovery session too.
    expect(_status(tester), 'READY TO TRAIN');
    expect(
      tester.widget<FsChevronRow>(trainTodayRow).title,
      'Active Recovery: Zone 2 Cardio',
    );

    // On Friday the session is there to start.
    clock.time = DateTime(2026, 11, 13, 17);
    await backgroundAndResume(tester);
    expect(find.text('FRIDAY, NOVEMBER 13'), findsOneWidget);
    await tester.tap(trainTodayRow);
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(find.text('WEEK 1 · DAY 5 · 45 MIN'), findsOneWidget);
    expect(startWorkoutButton, findsOneWidget);
  });

  testWidgets('first opened on a Saturday, the plan starts on Monday, his '
      'next lifting day', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 14, 9));
    await pumpApp(tester, clock: clock);
    await openTab(tester, 'Train');

    expect(_status(tester), 'NOTHING FINISHED YET TODAY');
    expect(trainTodayRow, findsNothing);
    expect(find.text('Your plan starts Monday, November 16.'), findsOneWidget);
    expect(_weekRow(tester, monday.addDays(5)).title, 'Plan starts Monday');
    expect(_weekRow(tester, monday.addDays(5)).onTap, isNull);

    clock.time = DateTime(2026, 11, 16, 6);
    await backgroundAndResume(tester);
    expect(_status(tester), 'READY TO TRAIN');
    expect(
      tester.widget<FsChevronRow>(trainTodayRow).title,
      'Full Body A: Back Squat',
    );
    expect(
      _weekRow(tester, const LocalDate(2026, 11, 16)).subtitle,
      'Today · Core · 45 min',
    );
  });

  testWidgets('a rest day says so and offers no session', (tester) async {
    // Sunday of the plan's first week.
    final clock = TestClock(DateTime(2026, 11, 10, 7));
    await pumpApp(tester, clock: clock);
    await openTab(tester, 'Train');
    clock.time = DateTime(2026, 11, 15, 9);
    await backgroundAndResume(tester);

    expect(_status(tester), 'REST DAY');
    expect(trainTodayRow, findsNothing);
    expect(
      find.text('Sabbath. Full rest. An easy walk or stretch is optional.'),
      findsOneWidget,
    );

    // Saturday: the optional fourth day is off.
    clock.time = DateTime(2026, 11, 21, 9);
    await backgroundAndResume(tester);
    expect(_status(tester), 'REST DAY');
    expect(
      find.text('Rest day. The optional 4th training day is off.'),
      findsOneWidget,
    );
  });

  testWidgets('when the calendar has run past the plan, Train says the plan '
      'has ended, not that he finished it', (tester) async {
    // He opens the app once, on the plan's first Monday, and logs nothing.
    final clock = TestClock(DateTime(2026, 11, 9, 7));
    await pumpApp(tester, clock: clock);
    await openTab(tester, 'Train');
    expect(_status(tester), 'READY TO TRAIN');

    // More than the plan's 365 days later.
    clock.time = DateTime(2027, 11, 15, 7);
    await backgroundAndResume(tester);

    expect(find.text('You have reached the end of this plan.'), findsOneWidget);
    expect(find.textContaining('finished'), findsNothing);
    expect(trainTodayRow, findsNothing);
  });

  testWidgets('a day\'s row opens its workout, and back returns to Train', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);

    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(find.text('MONDAY, NOVEMBER 9'), findsOneWidget);
    // The page sits inside the shell: the bars are still there.
    expect(find.text('FORGED & SENT'), findsOneWidget);

    await systemBack(tester);
    expect(find.byType(WorkoutPage), findsNothing);
    expect(find.byType(TrainPage), findsOneWidget);

    // Another day of the week, from its row; the page's own Back button.
    final friday = find.byKey(const ValueKey<String>('fs-week-2026-11-13'));
    await tester.ensureVisible(friday);
    await tester.pumpAndSettle();
    await tester.tap(friday);
    await tester.pumpAndSettle();
    expect(find.text('FRIDAY, NOVEMBER 13'), findsOneWidget);
    expect(find.text('FULL BODY C: BENCH PRESS'), findsOneWidget);
    // Only today's session can be started.
    expect(startWorkoutButton, findsNothing);
    expect(find.text('You can start this workout on its day.'), findsOneWidget);

    await tester.tap(find.text('‹ BACK'));
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);

    // A rest day's row is not a button.
    final sunday = find.byKey(const ValueKey<String>('fs-week-2026-11-15'));
    await tester.ensureVisible(sunday);
    await tester.pumpAndSettle();
    await tester.tap(sunday, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(WorkoutPage), findsNothing);
  });

  testWidgets('the Workout box on Today opens Train and cannot be checked '
      'by tapping it', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await showBox(tester, 't_workout');

    final row = tester.widget<FsBoxRow>(box('t_workout'));
    expect(row.title, 'Workout');
    expect(row.subtitle, 'Checks itself when you finish a workout');
    expect(row.checked, isFalse);
    expect(row.showChevron, isTrue);
    expect(
      tester.getSemantics(box('t_workout')),
      isSemantics(
        label: 'Workout. Checks itself when you finish a workout',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        hasCheckedState: true,
        isChecked: false,
      ),
    );

    await tester.tap(box('t_workout'));
    await tester.pumpAndSettle();

    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(TodayPage), findsNothing);
    // Nothing was recorded: only finishing a workout checks the box.
    expect(await app.savedDoneDays(tester), isEmpty);
    expect((app.store.days as TestDayRepository).saveAttempts, 0);
    handle.dispose();
  });

  testWidgets('if today\'s session cannot be read, Train says so, and "Try '
      'again" reads it again', (tester) async {
    final store = testStore();
    final workouts = store.workouts as TestWorkoutRepository;
    workouts.failSessionReads = true;
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');

    expect(find.text('Your plan could not be loaded.'), findsOneWidget);
    expect(trainTodayRow, findsNothing);

    // Still broken: trying again says the same.
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan could not be loaded.'), findsOneWidget);

    // The session can be read again: trying again shows the day.
    workouts.failSessionReads = false;
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan could not be loaded.'), findsNothing);
    expect(_status(tester), 'READY TO TRAIN');
    expect(trainTodayRow, findsOneWidget);
  });

  testWidgets('week rows tell a screen reader the day and what it holds', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await openTab(tester, 'Train');
    final wednesday = find.byKey(const ValueKey<String>('fs-week-2026-11-11'));
    await tester.ensureVisible(wednesday);
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Wednesday, November 11')),
      ),
      isSemantics(
        label: 'Wednesday, November 11: Full Body B: Deadlift. Core · 45 min',
        isButton: true,
        hasTapAction: true,
      ),
    );
    final sunday = find.byKey(const ValueKey<String>('fs-week-2026-11-15'));
    await tester.ensureVisible(sunday);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(sunday),
      isSemantics(
        label: 'Sunday, November 15: Sabbath. Rest, worship, family',
        isButton: false,
        hasTapAction: false,
      ),
    );
    handle.dispose();
  });

  group('trading two days (choice A of the record '
      '2026-12-06-train-move-day)', () {
    const wednesday = LocalDate(2026, 11, 11);
    const thursday = LocalDate(2026, 11, 12);
    const friday = LocalDate(2026, 11, 13);
    const saturday = LocalDate(2026, 11, 14);
    const sunday = LocalDate(2026, 11, 15);
    final resetWeek = find.byKey(const ValueKey<String>('fs-reset-week'));
    final problem = find.byKey(const ValueKey<String>('fs-move-problem'));
    Finder move(LocalDate day) =>
        find.byKey(ValueKey<String>('fs-move-${day.iso}'));
    Finder target(LocalDate day) =>
        find.byKey(ValueKey<String>('fs-move-to-${day.iso}'));

    Future<void> openMove(WidgetTester tester, LocalDate day) async {
      await tapVisible(tester, move(day));
      await tester.pumpAndSettle();
    }

    Future<void> trade(WidgetTester tester, LocalDate a, LocalDate b) async {
      await openMove(tester, a);
      await tapVisible(tester, target(b));
      await tester.pumpAndSettle();
    }

    List<String> titles(WidgetTester tester) => <String>[
      for (var i = 0; i < 7; i++) _weekRow(tester, monday.addDays(i)).title,
    ];
    const planned = <String>[
      'Full Body A: Back Squat',
      'Active Recovery: Zone 2 Cardio',
      'Full Body B: Deadlift',
      'Active Recovery: Zone 2 Cardio',
      'Full Body C: Bench Press',
      'Rest day',
      'Sabbath',
    ];

    testWidgets('"Move" stands on today and later days, not on a past day '
        'or his weekly rest day', (tester) async {
      await pumpApp(tester, clock: TestClock(DateTime(2026, 11, 11, 7)));
      await openTab(tester, 'Train');
      expect(
        <bool>[
          for (var i = 0; i < 7; i++)
            move(monday.addDays(i)).evaluate().isNotEmpty,
        ],
        <bool>[false, false, true, true, true, true, false],
      );
      expect(resetWeek, findsNothing);

      await openMove(tester, friday);
      FsChevronRow line(LocalDate day) =>
          tester.widget<FsChevronRow>(target(day));
      expect(line(monday).subtitle, 'Already past');
      expect(line(monday).onTap, isNull);
      expect(line(sunday).subtitle, 'Your weekly rest day');
      expect(line(sunday).onTap, isNull);
      expect(line(wednesday).onTap, isNotNull);
      expect(line(saturday).onTap, isNotNull);
      expect(target(friday), findsNothing);
    });

    testWidgets('the two days change places, the workout opens on its new '
        'day, and a restart keeps it', (tester) async {
      var app = await pumpApp(
        tester,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      await trade(tester, wednesday, saturday);

      void traded() {
        expect(titles(tester), <String>[
          ...planned.take(2),
          'Rest day',
          ...planned.skip(3).take(2),
          'Full Body B: Deadlift',
          'Sabbath',
        ]);
        expect(
          _weekRow(tester, saturday).subtitle,
          'Core · 45 min · From Wednesday',
        );
        // Today has become a rest day.
        expect(_status(tester), 'REST DAY');
        expect(trainTodayRow, findsNothing);
      }

      traded();
      app = await relaunchApp(tester, app);
      await showBox(tester, 't_workout');
      expect(tester.widget<FsBoxRow>(box('t_workout')).subtitle, 'Rest day');
      await openTab(tester, 'Train');
      traded();

      // On Saturday it is that day's workout, and it can be started.
      app.clock.time = DateTime(2026, 11, 14, 8);
      await backgroundAndResume(tester);
      await openTodaysWorkout(tester);
      expect(find.text('FULL BODY B: DEADLIFT'), findsOneWidget);
      await startWorkout(tester);
      final session = (await app.savedSession(tester, saturday))!;
      expect(session.title, 'Full Body B: Deadlift');
      expect(session.planDay, 3);
    });

    testWidgets(
      'a traded optional day saves its own workout without a completion event',
      (tester) async {
        final app = await pumpApp(
          tester,
          clock: TestClock(DateTime(2026, 11, 11, 7)),
        );
        await openTab(tester, 'Train');
        await trade(tester, wednesday, saturday);
        final optional = find.byKey(
          const ValueKey<String>('fs-train-optional-workout'),
        );
        await tester.ensureVisible(optional);
        await tester.pumpAndSettle();
        expect(optional.hitTestable(), findsOneWidget);
        await tester.tap(optional);
        await tester.pumpAndSettle();
        await startWorkout(tester);
        await showOnWorkoutPage(tester, finishWorkoutButton);
        await tester.tap(finishWorkoutButton);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('fs-finish-anyway')),
        );
        await tester.pumpAndSettle();
        final saved = (await app.savedSession(tester, wednesday))!;
        expect(saved.fourthDayWorkout, isTrue);
        expect(saved.planDay, 6);
        expect(saved.finished, isTrue);
        expect(
          await app.savedEvents(tester, wednesday, DayItems.workout),
          isEmpty,
        );
      },
    );

    testWidgets('next week is the plan again', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      await pumpApp(tester, clock: clock);
      await openTab(tester, 'Train');
      await trade(tester, wednesday, saturday);
      expect(titles(tester), isNot(planned));
      expect(resetWeek, findsOneWidget);
      clock.time = DateTime(2026, 11, 16, 7);
      await backgroundAndResume(tester);
      expect(<String>[
        for (var i = 7; i < 14; i++) _weekRow(tester, monday.addDays(i)).title,
      ], planned);
      expect(resetWeek, findsNothing);
    });

    testWidgets('"Reset week" puts the plan back, and then is gone', (
      tester,
    ) async {
      final app = await pumpApp(
        tester,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      await trade(tester, wednesday, saturday);
      await tapVisible(tester, resetWeek);
      await tester.pumpAndSettle();
      expect(titles(tester), planned);
      expect(resetWeek, findsNothing);
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      expect(titles(tester), planned);
    });

    testWidgets('"Reset week" is not offered once a traded day is past', (
      tester,
    ) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      await pumpApp(tester, clock: clock);
      await openTab(tester, 'Train');
      await trade(tester, wednesday, saturday);
      expect(resetWeek, findsOneWidget);
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      expect(resetWeek, findsNothing);
      expect(_weekRow(tester, saturday).title, 'Full Body B: Deadlift');
    });

    testWidgets('a day whose workout is started cannot be moved', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await systemBack(tester);
      expect(find.byType(TrainPage), findsOneWidget);
      expect(move(monday), findsNothing);
      await openMove(tester, friday);
      final line = tester.widget<FsChevronRow>(target(monday));
      expect(line.subtitle, 'Already started');
      expect(line.onTap, isNull);
    });

    testWidgets('a trade that cannot be stored changes nothing and says so; '
        'the next tap stores it', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      workouts.failNextWrite = true;
      await trade(tester, wednesday, friday);
      expect(problem, findsOneWidget);
      expect(find.text('That did not save. Try again.'), findsOneWidget);
      expect(titles(tester), planned);
      await tapVisible(tester, target(friday));
      await tester.pumpAndSettle();
      expect(problem, findsNothing);
      expect(_weekRow(tester, wednesday).title, 'Full Body C: Bench Press');

      workouts.failNextWrite = true;
      await tapVisible(tester, resetWeek);
      await tester.pumpAndSettle();
      expect(find.text('The week was not reset. Try again.'), findsOneWidget);
      expect(_weekRow(tester, wednesday).title, 'Full Body C: Bench Press');
    });

    testWidgets('a trade tapped after midnight is refused if a day has '
        'passed since the box opened', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 23, 59));
      await pumpApp(tester, clock: clock);
      await openTab(tester, 'Train');
      await openMove(tester, wednesday);
      clock.time = DateTime(2026, 11, 12, 0, 1);
      await tapVisible(tester, target(friday));
      await tester.pumpAndSettle();
      expect(
        find.text('One of these days can no longer be moved.'),
        findsOneWidget,
      );
      expect(_weekRow(tester, friday).title, 'Full Body C: Bench Press');
    });

    testWidgets('"Reset week" tapped after midnight is refused, and says so, '
        'if a traded day has passed', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 23, 59));
      await pumpApp(tester, clock: clock);
      await openTab(tester, 'Train');
      await trade(tester, wednesday, saturday);
      clock.time = DateTime(2026, 11, 12, 0, 1);
      await tapVisible(tester, resetWeek);
      await tester.pumpAndSettle();
      expect(
        find.text('These days can no longer be put back.'),
        findsOneWidget,
      );
      expect(_weekRow(tester, saturday).title, 'Full Body B: Deadlift');
    });

    for (final (way, then) in <(String, DateTime)>[
      ('back', DateTime(2026, 11, 6, 12)),
      ('forward', DateTime(2026, 11, 17, 12)),
    ]) {
      testWidgets('a trade tapped once the clock went $way to another week is '
          'refused, and no week changes', (tester) async {
        final store = testStore();
        final clock = TestClock(DateTime(2026, 11, 11, 12));
        await pumpApp(tester, store: store, clock: clock);
        await openTab(tester, 'Train');
        await openMove(tester, wednesday);
        clock.time = then;
        await tapVisible(tester, target(friday));
        await tester.pumpAndSettle();
        expect(
          find.text('One of these days can no longer be moved.'),
          findsOneWidget,
        );
        for (final week in <LocalDate>[
          monday.addDays(-7),
          monday,
          monday.addDays(7),
        ]) {
          final order = await tester.runAsync(
            () => store.workouts.watchWeekOrder(store.ownerId, week).first,
          );
          expect(order, isNull);
        }
      });
    }

    testWidgets('"Reset week" tapped on last week\'s rows does not touch this '
        'week\'s trades', (tester) async {
      final store = testStore();
      final clock = TestClock(DateTime(2026, 11, 11, 12));
      await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await trade(tester, wednesday, friday);
      final next = monday.addDays(7);
      final plan = await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      );
      await orderWeekOf(
        tester,
        store,
        next,
        (_, _) => WeekOrder.planned(
          next,
          plan!,
        ).trade(next.addDays(2), next.addDays(4)),
      );
      await tester.ensureVisible(resetWeek);
      await tester.pumpAndSettle();
      final seen = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      ).read(trainViewModelProvider).value!.seen;
      // The week turns, and he taps the row still drawn for the old one.
      clock.time = DateTime(2026, 11, 16, 7);
      final model = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      model.read(todayDateProvider.notifier).refresh();
      final result = await tester.runAsync(
        () => model
            .read(trainViewModelProvider.notifier)
            .resetWeek(store, seen, monday),
      );
      expect(result, WeekChange.refused);
      await tester.pumpAndSettle();
      final order = await tester.runAsync(
        () => store.workouts.watchWeekOrder(store.ownerId, next).first,
      );
      expect(order!.sourceOf(next.addDays(2)), next.addDays(4));
    });

    testWidgets('a stored trade he could never have made changes nothing: '
        'today\'s workout starts as planned', (tester) async {
      final store = testStore();
      final app = await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final plan = await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      );
      await orderWeekOf(
        tester,
        store,
        monday,
        (_, _) => WeekOrder.planned(
          monday,
          plan!,
        ).trade(wednesday, monday.addDays(6)),
      );
      await tester.pumpAndSettle();
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final session = await app.savedSession(tester, wednesday);
      expect(session?.title, 'Full Body B: Deadlift');
    });

    testWidgets('"Move" is not offered when no other day of the week can '
        'take the session', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      await pumpApp(tester, clock: clock);
      await openTab(tester, 'Train');
      expect(_weekRow(tester, saturday).action, isNotNull);
      clock.time = DateTime(2026, 11, 14, 7);
      await backgroundAndResume(tester);
      expect(_weekRow(tester, saturday).title, 'Rest day');
      expect(_weekRow(tester, saturday).action, isNull);
    });

    testWidgets('a workout started on a traded day stays in reach if the '
        'trade can no longer be read', (tester) async {
      final store = testStore();
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await trade(tester, wednesday, saturday);
      clock.time = DateTime(2026, 11, 14, 7);
      await backgroundAndResume(tester);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);

      // The order is lost. Saturday is the plan's free day again.
      final plan = await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      );
      await orderWeekOf(
        tester,
        store,
        monday,
        (_, _) => WeekOrder.planned(monday, plan!),
      );
      await relaunchApp(tester, app);
      await showBox(tester, 't_workout');
      final box = tester.widget<FsBoxRow>(
        find.byKey(const ValueKey<String>('fs-box-t_workout')),
      );
      expect(box.subtitle, isNot('Rest day'));
      expect(box.onTap, isNotNull);
      await openTab(tester, 'Train');
      expect(
        tester.widget<FsChevronRow>(trainTodayRow).title,
        'Full Body B: Deadlift',
      );
      final row = _weekRow(tester, saturday);
      expect(row.title, 'Full Body B: Deadlift');
      expect(row.onTap, isNotNull);
      expect(move(saturday), findsNothing);
    });

    testWidgets('a workout started on a traded day, and the trade lost: '
        'every session of the week is still on one day, none twice, and '
        'the day it came from starts the other one', (tester) async {
      final store = testStore();
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      final planned = <LocalDate, String>{
        for (var i = 0; i < 7; i++)
          monday.addDays(i): _weekRow(tester, monday.addDays(i)).title,
      };
      expect(planned[wednesday], isNot(planned[friday]));
      await trade(tester, wednesday, friday);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      expect(
        (await app.savedSession(tester, wednesday))?.title,
        planned[friday],
      );

      // The order is lost.
      final plan = await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      );
      await orderWeekOf(
        tester,
        store,
        monday,
        (_, _) => WeekOrder.planned(monday, plan!),
      );
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      for (var i = 0; i < 7; i++) {
        final day = monday.addDays(i);
        final shows = day == wednesday
            ? friday
            : day == friday
            ? wednesday
            : day;
        expect(_weekRow(tester, day).title, planned[shows], reason: day.iso);
      }

      // Friday comes: it starts Wednesday's session, not its own again.
      clock.time = DateTime(2026, 11, 13, 7);
      await backgroundAndResume(tester);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      expect(
        (await app.savedSession(tester, friday))?.title,
        planned[wednesday],
      );
    });

    testWidgets('the trade lost, then the workout started under it '
        'discarded on a later day: the past day keeps the session it '
        'showed, and the other day does not take its own back', (tester) async {
      final store = testStore();
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      final planned = <LocalDate, String>{
        for (var i = 0; i < 7; i++)
          monday.addDays(i): _weekRow(tester, monday.addDays(i)).title,
      };
      await trade(tester, wednesday, friday);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      final plan = await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      );
      await orderWeekOf(
        tester,
        store,
        monday,
        (_, _) => WeekOrder.planned(monday, plan!),
      );
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      await tester.pumpAndSettle();

      // What the week was put in line with is stored again, so it does
      // not hang on the workout staying.
      final healed = await tester.runAsync(
        () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
      );
      expect(healed?.sourceOf(wednesday), friday);
      expect(healed?.sourceOf(friday), wednesday);

      // Thursday: he discards Wednesday's unfinished workout.
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, wednesday), isNull);
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      expect(_weekRow(tester, wednesday).title, planned[friday]);
      expect(_weekRow(tester, friday).title, planned[wednesday]);
    });

    /// Wednesday and Friday traded, Wednesday's workout started, the trade
    /// then lost from the store, and the app opened again while the order
    /// of a week cannot be stored: Train shows the trade worked out from
    /// the workout, and the store holds none.
    Future<(AppHarness, TestWorkoutRepository, Map<LocalDate, String>)>
    tradeLostAndNotKept(WidgetTester tester, TestClock clock) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      final planned = <LocalDate, String>{
        for (var i = 0; i < 7; i++)
          monday.addDays(i): _weekRow(tester, monday.addDays(i)).title,
      };
      await trade(tester, wednesday, friday);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      final plan = await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      );
      await orderWeekOf(
        tester,
        store,
        monday,
        (_, _) => WeekOrder.planned(monday, plan!),
      );
      workouts.failWeekOrderWrites = true;
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      await tester.pumpAndSettle();
      expect(_weekRow(tester, wednesday).title, planned[friday]);
      expect(_weekRow(tester, friday).title, planned[wednesday]);
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        isNull,
      );
      return (app, workouts, planned);
    }

    testWidgets('the trade lost and the order worked out again could not be '
        'stored: a discard of the workout it stands on is refused and says '
        'so, the workout stays; once the order can be stored the discard '
        'goes through, and the past day keeps the session it showed', (
      tester,
    ) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final (app, workouts, planned) = await tradeLostAndNotKept(tester, clock);
      final discard = find.byKey(const ValueKey<String>('fs-train-discard'));
      final confirm = find.byKey(const ValueKey<String>('fs-discard-confirm'));

      // Thursday: he discards Wednesday's unfinished workout.
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      await tapVisible(tester, discard);
      await tapVisible(tester, confirm);
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, wednesday), isNotNull);
      expect(
        find.text(
          'That did not discard. Your workout is still here. Try again.',
        ),
        findsOneWidget,
      );
      expect(_weekRow(tester, wednesday).title, planned[friday]);

      workouts.failWeekOrderWrites = false;
      await tapVisible(tester, discard);
      await tapVisible(tester, confirm);
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, wednesday), isNull);
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      expect(_weekRow(tester, wednesday).title, planned[friday]);
      expect(_weekRow(tester, friday).title, planned[wednesday]);
    });

    testWidgets('the trade lost and the order worked out again could not be '
        'stored: another trade is not made on the order the store holds, '
        'which is not the one he sees; nothing changes, and once the order '
        'can be stored the trade is made on top of it', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final (app, workouts, planned) = await tradeLostAndNotKept(tester, clock);
      final thursday = monday.addDays(3);
      final saturday = monday.addDays(5);
      Future<WeekOrder?> stored() => tester.runAsync<WeekOrder?>(
        () =>
            app.store.workouts.watchWeekOrder(app.store.ownerId, monday).first,
      );

      // The order he sees cannot be stored this once; the trade itself
      // could be.
      workouts
        ..failWeekOrderWrites = false
        ..failNextWeekOrderWrite = true;
      await trade(tester, thursday, saturday);
      expect(workouts.failNextWeekOrderWrite, isFalse);
      expect(await stored(), isNull);
      expect(_weekRow(tester, thursday).title, planned[thursday]);
      expect(_weekRow(tester, wednesday).title, planned[friday]);

      // The box says so and stays, and the same tap again is the retry.
      expect(find.text('That did not save. Try again.'), findsOneWidget);
      await tester.tap(target(saturday));
      await tester.pumpAndSettle();
      expect(target(saturday), findsNothing);
      final now = (await stored())!;
      expect(now.sourceOf(wednesday), friday);
      expect(now.sourceOf(friday), wednesday);
      expect(now.sourceOf(thursday), saturday);
      expect(_weekRow(tester, thursday).title, planned[saturday]);
      expect(_weekRow(tester, wednesday).title, planned[friday]);
    });

    testWidgets('after a change of plan the day of a workout he did is his '
        'rest day: the workout stays on it, and the day that would give '
        'him the same session again offers nothing and says why', (
      tester,
    ) async {
      final store = testStore();
      final clock = TestClock(DateTime(2026, 11, 9, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      // Monday's session, the plan's first, goes to Wednesday.
      await trade(tester, monday, wednesday);
      clock.time = DateTime(2026, 11, 11, 7);
      await backgroundAndResume(tester);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      final done = (await app.savedSession(tester, wednesday))!.title;

      // The new plan starts on Thursday, after its rest day, Wednesday.
      // Its first session, the one he did, falls on Friday.
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await store.workouts.savePlan(
        store.ownerId,
        WorkoutPlan(
          program: plan.program,
          equipment: plan.equipment,
          start: const LocalDate(2026, 11, 12),
          liftWeekdays: const <int>[5, 7, 2],
          fourthDay: plan.fourthDay,
          restWeekday: DateTime.wednesday,
        ),
      );
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      expect(_weekRow(tester, wednesday).title, done);
      expect(_weekRow(tester, friday).title, done);
      expect(
        _weekRow(tester, friday).subtitle,
        contains('Already started Wednesday'),
      );
      expect(_weekRow(tester, friday).onTap, isNull);
      expect(move(friday), findsNothing);

      // Friday itself: nothing to start on Train, on Today or on the page.
      clock.time = DateTime(2026, 11, 13, 7);
      await backgroundAndResume(tester);
      expect(trainTodayRow, findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('fs-train-message')))
            .data,
        contains('Already started Wednesday'),
      );
      await openTab(tester, 'Today');
      await showBox(tester, 't_workout');
      final box = tester.widget<FsBoxRow>(
        find.byKey(const ValueKey<String>('fs-box-t_workout')),
      );
      expect(box.subtitle, 'Already started Wednesday');
      GoRouter.of(
        tester.element(find.byType(FsBoxRow).first),
      ).go(ShellDestinations.workoutPath(friday.iso));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fs-start-workout')), findsNothing);
      expect(find.textContaining('Already started Wednesday'), findsOneWidget);
    });

    testWidgets('a stored order that contradicts a workout is put back to '
        'the plan\'s own, and the start that does it goes through at once', (
      tester,
    ) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 9, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      // Wednesday: the order says Monday's session is on Wednesday, and he
      // did it on Monday.
      clock.time = DateTime(2026, 11, 11, 7);
      workouts.failWeekOrderWrites = false;
      await orderWeekOf(
        tester,
        store,
        monday,
        (_, _) => WeekOrder.planned(monday, plan).trade(monday, wednesday),
      );
      workouts.failWeekOrderWrites = true;
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      // No page could put it right until the prayer is open. Amen follows at
      // once, so the start is the one that does.
      await startWorkout(
        tester,
        beforeAmen: () async {
          expect(
            await tester.runAsync(
              () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
            ),
            WeekOrder.planned(monday, plan).trade(monday, wednesday),
          );
          workouts
            ..failWeekOrderWrites = false
            ..weekOrderWrites = 0;
        },
      );
      expect(
        (await app.savedSession(tester, wednesday))?.title,
        'Full Body B: Deadlift',
      );
      expect(workouts.weekOrderWrites, 1);
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        isNull,
      );
    });

    testWidgets('a plan put in place of his while a trade is on its way: the '
        'trade is refused and nothing of it is stored', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await openMove(tester, wednesday);
      workouts.hold();
      await tester.tap(target(friday));
      await tester.pump();
      await store.workouts.savePlan(
        store.ownerId,
        WorkoutPlan(
          program: plan.program,
          equipment: plan.equipment,
          start: const LocalDate(2026, 11, 7),
          liftWeekdays: const <int>[6, 1, 3],
          fourthDay: plan.fourthDay,
          restWeekday: DateTime.friday,
        ),
      );
      workouts.release();
      await tester.pumpAndSettle();
      expect(find.text(weekChangedNotice), findsOneWidget);
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        isNull,
      );
    });

    testWidgets('while a discard is on its way and the phone\'s date goes '
        'back to the workout\'s day, Train\'s row for today does not '
        'open it', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      workouts.hold();
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      clock.time = DateTime(2026, 11, 11, 20);
      await backgroundAndResume(tester);
      expect(trainTodayRow, findsOneWidget);
      expect(tester.widget<FsChevronRow>(trainTodayRow).onTap, isNull);
      await tester.tap(trainTodayRow, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsNothing);
      workouts.release();
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, wednesday), isNull);
      expect(find.text(trainDiscardFailedNotice), findsNothing);
    });

    for (final fails in [false, true]) {
      testWidgets(
        fails
            ? 'discard failure is told when it answers before a Train refresh'
            : 'discard releases the next carryover during a Train refresh',
        (tester) async {
          final store = testStore();
          final workouts = store.workouts as TestWorkoutRepository;
          final earlier = newSession(
            'earlier',
            DateTime(2026, 11, 9, 7),
            owner: store.ownerId,
          );
          final recent = newSession(
            'recent',
            DateTime(2026, 11, 11, 7),
            owner: store.ownerId,
          );
          await tester.runAsync(() async {
            await workouts.seedSession(earlier);
            await workouts.seedSession(recent);
          });
          final clock = TestClock(DateTime(2026, 11, 12, 7));
          await pumpApp(tester, store: store, clock: clock);
          await openTab(tester, 'Train');
          final container = ProviderScope.containerOf(
            tester.element(find.byType(TrainPage)),
          );
          final discard = find.byKey(
            const ValueKey<String>('fs-train-discard'),
          );
          final confirm = find.byKey(
            const ValueKey<String>('fs-discard-confirm'),
          );
          workouts.hold();
          await tapVisible(tester, discard);
          await tapVisible(tester, confirm);
          expect(container.read(workoutBeingDiscardedProvider), recent.id);

          clock.time = DateTime(2026, 11, 13, 7);
          container.read(todayDateProvider.notifier).refresh();
          workouts.failWrites = fails;
          workouts.release();
          // Let the store answer before Flutter draws the replacement Train view.
          await tester.idle();
          expect(
            (await workouts.readSessionById(recent.id))?.id,
            fails ? recent.id : null,
          );
          await tester.pumpAndSettle();

          expect(
            container.read(trainViewModelProvider).value?.carriedOver?.id,
            fails ? recent.id : earlier.id,
          );
          expect(
            find.text(trainDiscardFailedNotice),
            fails ? findsOneWidget : findsNothing,
          );
          expect(tester.widget<FsButton>(discard).onPressed, isNotNull);
          expect(container.read(workoutBeingDiscardedProvider), isNull);
        },
      );
    }

    testWidgets('an older store cannot clear a discard with the same ID', (
      tester,
    ) async {
      final first = testStore();
      final second = testStore();
      await tester.runAsync(() async {
        for (final store in [first, second]) {
          await store.workouts.seedSession(
            newSession('same', DateTime(2026, 11, 11, 7), owner: store.ownerId),
          );
        }
      });
      await pumpApp(
        tester,
        store: first,
        clock: TestClock(DateTime(2026, 11, 12, 7)),
      );
      await openTab(tester, 'Train');
      final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      final discard = find.byKey(const ValueKey('fs-train-discard'));
      final confirm = find.byKey(const ValueKey('fs-discard-confirm'));
      final firstWorkouts = first.workouts as TestWorkoutRepository;
      final secondWorkouts = second.workouts as TestWorkoutRepository;
      firstWorkouts.hold();
      await tapVisible(tester, discard);
      await tapVisible(tester, confirm);
      expect(container.read(workoutBeingDiscardedProvider), 'same');

      container.updateOverrides([
        localStoreProvider.overrideWithValue(second),
        ...scope.overrides.skip(1),
      ]);
      await tester.pumpAndSettle();
      expect(tester.widget<FsButton>(discard).onPressed, isNotNull);
      secondWorkouts.hold();
      await tapVisible(tester, discard);
      await tapVisible(tester, confirm);

      firstWorkouts.failWrites = true;
      firstWorkouts.release();
      await tester.pumpAndSettle();
      expect(container.read(workoutBeingDiscardedProvider), 'same');
      expect(container.read(discardProblemProvider), isNull);
      expect(tester.widget<FsButton>(discard).onPressed, isNull);
      expect(await secondWorkouts.readSessionById('same'), isNotNull);

      secondWorkouts.release();
      await tester.pumpAndSettle();
      expect(container.read(workoutBeingDiscardedProvider), isNull);
      expect(await secondWorkouts.readSessionById('same'), isNull);
      expect(await firstWorkouts.readSessionById('same'), isNotNull);
    });

    testWidgets('a discard that fails after its card is gone is said on '
        'Train, and the workout is still there', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      workouts.hold();
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      clock.time = DateTime(2026, 11, 11, 20);
      await backgroundAndResume(tester);
      expect(
        find.byKey(const ValueKey<String>('fs-train-discard')),
        findsNothing,
      );
      workouts
        ..failWrites = true
        ..release();
      await tester.pumpAndSettle();
      expect(find.text(trainDiscardFailedNotice), findsOneWidget);
      expect(await app.savedSession(tester, wednesday), isNotNull);
    });

    testWidgets('a workout finished while its discard was on its way is kept, '
        'and Train says so', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      final session = (await app.savedSession(tester, wednesday))!;
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      workouts.hold();
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      final set = session.exercises.first.sets.first.id;
      // The finish reaches the store first; the discard waits behind it.
      await workouts.finishAheadOfHeld(set, session.id, clock.now());
      workouts.release();
      await tester.pumpAndSettle();
      expect(find.text(trainDiscardFinishedNotice), findsOneWidget);
      expect((await app.savedSession(tester, wednesday))?.finished, isTrue);
    });

    testWidgets('another order stored while a trade is on its way: the trade '
        'is refused, and the other order stands', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await openMove(tester, wednesday);
      workouts.hold();
      await tester.tap(target(friday));
      await tester.pump();
      final other = WeekOrder.planned(monday, plan).trade(wednesday, saturday);
      await workouts.orderAheadOfHeld(store.ownerId, monday, plan, other);
      workouts.release();
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        other,
      );
      expect(find.text(weekChangedNotice), findsOneWidget);
    });

    testWidgets('the week changes between the row he sees and his tap: the '
        'trade is made on the week the row was drawn from, so it is '
        'refused, and the other order stands', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await openMove(tester, wednesday);
      final tap = tester.widget<FsChevronRow>(target(friday)).onTap!;
      final other = WeekOrder.planned(monday, plan).trade(wednesday, saturday);
      await workouts.orderAheadOfHeld(store.ownerId, monday, plan, other);
      // Everything that is told of the new order has been, Train's view of
      // the week with it. The row he taps is still the old one.
      await tester.pumpAndSettle();
      expect(container.read(storedWeekOrderProvider(monday)).value, other);
      expect(container.read(trainViewModelProvider).value!.seen.order, other);
      tap();
      await tester.pumpAndSettle();
      expect(find.text(weekChangedNotice), findsOneWidget);
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        other,
      );
    });

    testWidgets('and so with "Reset week"', (tester) async {
      final store = testStore();
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      await trade(tester, wednesday, friday);
      await tester.ensureVisible(resetWeek);
      await tester.pumpAndSettle();
      final tap = tester.widget<FsButton>(resetWeek).onPressed!;
      late final WeekOrder other;
      await orderWeekOf(
        tester,
        store,
        monday,
        (stored, _) => other = stored!.trade(thursday, saturday),
      );
      await tester.pumpAndSettle();
      tap();
      await tester.pumpAndSettle();
      expect(find.text(weekChangedNotice), findsOneWidget);
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        other,
      );
    });

    testWidgets('a workout started since he opened the box, and discarded '
        'again while his trade is on its way, leaves no trade of its own', (
      tester,
    ) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await openMove(tester, thursday);
      // Monday takes the session the plan gives Friday: with it on Monday
      // the week reads as those two traded.
      final session = await workouts.startAheadOfHeld(
        NewSession(
          id: 'mon',
          ownerId: store.ownerId,
          program: plan.program,
          planDay: 5,
          planWeek: 1,
          title: 'Friday\'s session',
          sessionType: 'Core',
          minutes: 45,
          startedAt: DateTime(2026, 11, 9, 18),
          finishEventId: 'mon-finish',
          exercises: const <SessionExercise>[],
          seen: WeekSeen(plan, null),
        ),
      );
      // Only the box keeps the week without it; Train may not repair yet.
      workouts.failWeekOrderWrites = true;
      await tester.pumpAndSettle();
      workouts
        ..failWeekOrderWrites = false
        ..hold();
      await tester.tap(target(saturday));
      await tester.pump();
      expect(
        await workouts.discardAheadOfHeld(
          session,
          WeekSeen(
            plan,
            null,
            started: startedDays(<WorkoutSession?>[session]),
          ),
        ),
        DiscardOutcome.discarded,
      );
      workouts.release();
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        isNull,
      );
      expect(find.text(weekChangedNotice), findsOneWidget);
    });

    testWidgets('a workout started while the question "Discard?" is open, and '
        'discarded again while the answer is on its way, leaves no trade', (
      tester,
    ) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      final open = (await app.savedSession(tester, wednesday))!;
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      final other = await workouts.startAheadOfHeld(
        NewSession(
          id: 'mon',
          ownerId: store.ownerId,
          program: plan.program,
          planDay: 5,
          planWeek: 1,
          title: 'Friday\'s session',
          sessionType: 'Core',
          minutes: 45,
          startedAt: DateTime(2026, 11, 9, 18),
          finishEventId: 'mon-finish',
          exercises: const <SessionExercise>[],
          seen: WeekSeen(
            plan,
            null,
            started: startedDays(<WorkoutSession?>[open]),
          ),
        ),
      );
      workouts.failWeekOrderWrites = true;
      await tester.pumpAndSettle();
      workouts
        ..failWeekOrderWrites = false
        ..hold();
      await tester.tap(
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      await tester.pump();
      expect(
        await workouts.discardAheadOfHeld(
          other,
          WeekSeen(
            plan,
            null,
            started: startedDays(<WorkoutSession?>[other, open]),
          ),
        ),
        DiscardOutcome.discarded,
      );
      workouts.release();
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        isNull,
      );
      expect(await app.savedSession(tester, wednesday), isNotNull);
      expect(find.text(trainDiscardFailedNotice), findsOneWidget);
    });

    testWidgets('a workout started while a trade is on its way: the trade is '
        'refused, though the order stored is still the same', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final app = await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await openMove(tester, wednesday);
      workouts.hold();
      await tester.tap(target(friday));
      await tester.pump();
      // Monday now holds the session the plan gives Friday, the fifth.
      await workouts.startAheadOfHeld(
        NewSession(
          id: 'mon',
          ownerId: store.ownerId,
          program: plan.program,
          planDay: 5,
          planWeek: 1,
          title: 'Friday\'s session',
          sessionType: 'Core',
          minutes: 45,
          startedAt: DateTime(2026, 11, 9, 18),
          finishEventId: 'mon-finish',
          exercises: const <SessionExercise>[],
          seen: WeekSeen(plan, null),
        ),
      );
      workouts.failWeekOrderWrites = false;
      workouts.release();
      await tester.pumpAndSettle();
      expect(find.text(weekChangedNotice), findsOneWidget);
      expect((await app.savedSession(tester, monday))?.id, 'mon');
      final order = await tester.runAsync(
        () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
      );
      expect(order?.sourceOf(wednesday) ?? wednesday, wednesday);
    });

    testWidgets('another order stored while the week is first put in line '
        'with a workout: the trade says the week changed, not that it did '
        'not save', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final (app, workouts, _) = await tradeLostAndNotKept(tester, clock);
      final session = (await app.savedSession(tester, wednesday))!;
      final plan = (await tester.runAsync(
        () => workouts.watchPlan(app.store.ownerId).first,
      ))!;
      workouts.failWeekOrderWrites = false;
      await openMove(tester, thursday);
      workouts.hold();
      await tester.tap(target(saturday));
      await tester.pump();
      final other = WeekOrder.planned(monday, plan).trade(thursday, friday);
      expect(
        await workouts.orderAheadOfHeld(
          app.store.ownerId,
          monday,
          plan,
          other,
          sessions: <WorkoutSession?>[session],
        ),
        isTrue,
      );
      workouts.release();
      await tester.pumpAndSettle();
      expect(find.text(weekChangedNotice), findsOneWidget);
      expect(find.text('That did not save. Try again.'), findsNothing);
    });

    testWidgets('a discard that fails after the phone\'s date went back '
        'before the workout\'s day, with another workout on the card: Train '
        'names the workout that is still there', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      clock.time = DateTime(2026, 11, 13, 7);
      await backgroundAndResume(tester);
      workouts.hold();
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      clock.time = DateTime(2026, 11, 11, 20);
      await backgroundAndResume(tester);
      workouts
        ..failWrites = true
        ..release();
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, thursday), isNotNull);
      expect(
        find.text(
          'Your workout of Thursday, November 12 did not discard. '
          'It is still there.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('the week changes while he prays before a workout: nothing is '
        'started, the page says so and shows the day as it is now, and Start '
        'then starts that', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final app = await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(
        tester,
        beforeAmen: () async {
          await workouts.orderAheadOfHeld(
            store.ownerId,
            monday,
            plan,
            WeekOrder.planned(monday, plan).trade(wednesday, friday),
          );
          await tester.pumpAndSettle();
        },
      );
      expect(await app.savedSession(tester, wednesday), isNull);
      expect(find.text(weekChangedNotice), findsOneWidget);
      expect(find.text(workoutSaveFailedNotice), findsNothing);
      await startWorkout(tester);
      expect((await app.savedSession(tester, wednesday))?.title, planned[4]);
      expect(find.text(weekChangedNotice), findsNothing);
    });

    testWidgets('the week changes while the question "Discard?" is open: '
        'nothing is deleted, and Train says so', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      final session = (await app.savedSession(tester, wednesday))!;
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      final discard = find.byKey(const ValueKey<String>('fs-train-discard'));
      final confirm = find.byKey(const ValueKey<String>('fs-discard-confirm'));
      await tapVisible(tester, discard);
      await workouts.orderAheadOfHeld(
        store.ownerId,
        monday,
        plan,
        WeekOrder.planned(monday, plan).trade(thursday, saturday),
        sessions: <WorkoutSession?>[session],
      );
      await tester.pumpAndSettle();
      await tapVisible(tester, confirm);
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, wednesday), isNotNull);
      expect(find.text(trainDiscardFailedNotice), findsOneWidget);
      // Asked again on the week as it is now, it goes.
      await tapVisible(tester, discard);
      await tapVisible(tester, confirm);
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, wednesday), isNull);
    });

    testWidgets('a workout left open in an earlier week is discarded', (
      tester,
    ) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, clock: clock);
      await openTab(tester, 'Train');
      await trade(tester, wednesday, friday);
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      clock.time = DateTime(2026, 11, 18, 7);
      await backgroundAndResume(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, wednesday), isNull);
    });

    testWidgets('the week changes while the box "Move Wednesday" is open: '
        'what he picks is refused, the box closes, and Train says so', (
      tester,
    ) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final plan = (await tester.runAsync(
        () => store.workouts.watchPlan(store.ownerId).first,
      ))!;
      await openMove(tester, wednesday);
      final other = WeekOrder.planned(monday, plan).trade(wednesday, saturday);
      await workouts.orderAheadOfHeld(store.ownerId, monday, plan, other);
      await tester.pumpAndSettle();
      await tapVisible(tester, target(friday));
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(
          () => store.workouts.watchWeekOrder(store.ownerId, monday).first,
        ),
        other,
      );
      expect(target(friday), findsNothing);
      expect(find.text(weekChangedNotice), findsOneWidget);
    });

    testWidgets('the week is put in line with a workout by the page itself '
        'while his trade is on its way: the trade is made', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final (app, workouts, _) = await tradeLostAndNotKept(tester, clock);
      final session = (await app.savedSession(tester, wednesday))!;
      final plan = (await tester.runAsync(
        () => workouts.watchPlan(app.store.ownerId).first,
      ))!;
      workouts.failWeekOrderWrites = false;
      await openMove(tester, thursday);
      workouts.hold();
      await tester.tap(target(saturday));
      await tester.pump();
      final inLine = WeekOrder.planned(monday, plan).trade(wednesday, friday);
      await workouts.orderAheadOfHeld(
        app.store.ownerId,
        monday,
        plan,
        inLine,
        sessions: <WorkoutSession?>[session],
      );
      workouts.release();
      await tester.pumpAndSettle();
      expect(find.text(weekChangedNotice), findsNothing);
      expect(
        await tester.runAsync(
          () => workouts.watchWeekOrder(app.store.ownerId, monday).first,
        ),
        inLine.trade(thursday, saturday),
      );
    });

    testWidgets('the week\'s order cannot be kept, and the workout was '
        'finished while the question was open: Train says it was finished', (
      tester,
    ) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final (app, workouts, _) = await tradeLostAndNotKept(tester, clock);
      final session = (await app.savedSession(tester, wednesday))!;
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await workouts.finishAheadOfHeld(
        session.exercises.first.sets.first.id,
        session.id,
        clock.now(),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      await tester.pumpAndSettle();
      expect(find.text(trainDiscardFinishedNotice), findsOneWidget);
    });

    testWidgets('a repair worked out from a workout that is gone by then is '
        'not stored', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final (app, workouts, _) = await tradeLostAndNotKept(tester, clock);
      final session = (await app.savedSession(tester, wednesday))!;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      final library = container.read(workoutLibraryProvider).value!;
      final plan = container.read(workoutPlanProvider).value!;
      final order = weekOrderUnder(
        library,
        plan,
        monday,
        null,
        sessions: <WorkoutSession?>[session],
      );
      expect(order.isPlanned, isFalse);
      workouts.failWeekOrderWrites = false;
      Future<WeekSeen> keep() => keepWeekOrder(
        app.store,
        library,
        plan,
        WeekSeen(plan, null, started: startedDays(<WorkoutSession?>[session])),
        order,
      );
      expect(
        await workouts.discardSession(
          session.id,
          ownerId: app.ownerId,
          seen: WeekSeen(
            plan,
            null,
            started: startedDays(<WorkoutSession?>[session]),
          ),
        ),
        DiscardOutcome.discarded,
      );
      await keep();
      expect(
        await tester.runAsync(
          () => workouts.watchWeekOrder(app.store.ownerId, monday).first,
        ),
        isNull,
      );
    });

    testWidgets('a workout finished while the question "Discard?" is open is '
        'kept, and Train says so once he confirms, for that day', (
      tester,
    ) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      final session = (await app.savedSession(tester, wednesday))!;
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      final set = session.exercises.first.sets.first.id;
      await workouts.finishAheadOfHeld(set, session.id, clock.now());
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('fs-train-discard')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      await tester.pumpAndSettle();
      expect(find.text(trainDiscardFinishedNotice), findsOneWidget);
      expect((await app.savedSession(tester, wednesday))?.finished, isTrue);

      clock.time = DateTime(2026, 11, 13, 7);
      await backgroundAndResume(tester);
      expect(find.text(trainDiscardFinishedNotice), findsNothing);
    });

    testWidgets('a discard that failed is not spoken of any more once the '
        'workout is finished', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      final clock = TestClock(DateTime(2026, 11, 11, 7));
      final app = await pumpApp(tester, store: store, clock: clock);
      await openTab(tester, 'Train');
      await tapVisible(tester, trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await systemBack(tester);
      final session = (await app.savedSession(tester, wednesday))!;
      clock.time = DateTime(2026, 11, 12, 7);
      await backgroundAndResume(tester);
      workouts.failWrites = true;
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-discard')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-discard-confirm')),
      );
      await tester.pumpAndSettle();
      expect(find.text(trainDiscardFailedNotice), findsOneWidget);
      workouts.failWrites = false;
      final set = session.exercises.first.sets.first.id;
      await workouts.finishAheadOfHeld(set, session.id, clock.now());
      await tester.pumpAndSettle();
      expect(find.text(trainDiscardFailedNotice), findsNothing);
      expect(find.text(trainDiscardFinishedNotice), findsNothing);
    });

    testWidgets('while a trade is being stored, no second one is taken and '
        'the box stays', (tester) async {
      final store = testStore();
      final workouts = store.workouts as TestWorkoutRepository;
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      await openMove(tester, wednesday);
      workouts.hold();
      await tester.tap(target(friday));
      await tester.pump();
      expect(tester.widget<FsChevronRow>(target(saturday)).onTap, isNull);
      await systemBack(tester);
      expect(target(friday), findsOneWidget);
      workouts.release();
      await tester.pumpAndSettle();
      expect(target(friday), findsNothing);
      expect(_weekRow(tester, wednesday).title, 'Full Body C: Bench Press');
    });

    testWidgets('a screen reader can do it all, and hears where a session '
        'came from', (tester) async {
      final handle = tester.ensureSemantics();
      final store = testStore();
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      await tester.ensureVisible(move(friday));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Move Friday: Full Body C: Bench Press'),
        ),
        isSemantics(isButton: true, hasTapAction: true),
      );
      // The row beside it still opens the workout by its own words.
      expect(
        tester.getSemantics(
          find.bySemanticsLabel(
            'Friday, November 13: Full Body C: Bench Press. Core · 45 min',
          ),
        ),
        isSemantics(isButton: true, hasTapAction: true),
      );
      await semanticsTap(tester, move(friday));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Sunday: Sabbath. Your weekly rest day'),
        findsOneWidget,
      );
      // A day he can pick says what is on it, as the row shows it.
      expect(
        tester.getSemantics(target(wednesday)),
        isSemantics(
          label: 'Trade with Wednesday: Full Body B: Deadlift. Core · 45 min',
          hasTapAction: true,
        ),
      );
      (store.workouts as TestWorkoutRepository).failNextWrite = true;
      await semanticsTap(tester, target(saturday));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey<String>('fs-move-problem')),
        ),
        isSemantics(label: 'That did not save. Try again.', isLiveRegion: true),
      );
      await semanticsTap(tester, target(saturday));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          'Saturday, November 14: Full Body C: Bench Press. Core · 45 min. '
          'Moved here from Friday',
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(resetWeek);
      await tester.pumpAndSettle();
      (store.workouts as TestWorkoutRepository).failNextWrite = true;
      await semanticsTap(tester, resetWeek);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey<String>('fs-reset-problem')),
        ),
        isSemantics(
          label: 'The week was not reset. Try again.',
          isLiveRegion: true,
        ),
      );
      await semanticsTap(tester, resetWeek);
      await tester.pumpAndSettle();
      expect(titles(tester), planned);
      handle.dispose();
    });

    testWidgets('it can be done at the largest text on an iPhone SE', (
      tester,
    ) async {
      final app = await pumpApp(
        tester,
        size: const Size(375, 667),
        textScale: 3.12,
        clock: TestClock(DateTime(2026, 11, 11, 7)),
      );
      await openTab(tester, 'Train');
      final train = find
          .descendant(
            of: find.byType(TrainPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(move(friday), 200, scrollable: train);
      await openMove(tester, friday);
      expect(tester.takeException(), isNull);
      // What went wrong is said in view, below a list longer than the phone.
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failNextWrite = true;
      await tapVisible(tester, target(wednesday));
      await tester.pumpAndSettle();
      final said = tester.getRect(
        find.byKey(const ValueKey<String>('fs-move-problem')),
      );
      expect(said.top, greaterThanOrEqualTo(0));
      expect(said.bottom, lessThanOrEqualTo(667));
      await tapVisible(tester, target(saturday));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(resetWeek, 200, scrollable: train);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(resetWeek).width, lessThanOrEqualTo(375));
      await tapVisible(tester, resetWeek);
      await tester.pumpAndSettle();
      expect(resetWeek, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  for (final (name, size, scale) in <(String, Size, double)>[
    ('at 1.3 times the text size', phone, 1.3),
    ('at 2.0 times the text size', phone, 2.0),
    ('on a small phone at 1.3 times the text size', const Size(320, 568), 1.3),
  ]) {
    testWidgets('nothing on Train overflows $name', (tester) async {
      await pumpApp(
        tester,
        size: size,
        textScale: scale,
        clock: TestClock(liftingEvening),
      );
      await openTab(tester, 'Train');
      final scrollable = find
          .descendant(
            of: find.byType(TrainPage),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}
