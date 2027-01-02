import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_card.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:go_router/go_router.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show newSession;

/// S4a slice 4, F39 (the maintainer's decision D12 of 2026-12-10): from
/// Train, every workout of any day, past days included, is listed and opens
/// by its id. Two workouts on one day come only from his other phone or the
/// signed-out profile (W1), so the tests put them in the store.
///
/// The plan starts Monday, November 9: Monday to Friday train, Saturday is
/// the optional fourth day (off), and Sunday is the Sabbath, a rest day.
/// The clock is Sunday, November 15, in the evening, so the whole week is
/// on Train and every day before Sunday is past.
final DateTime _sundayEvening = DateTime(2026, 11, 15, 19);

WorkoutSession _workout(
  String id,
  String title,
  DateTime start, {
  DateTime? finish,
}) {
  final made = newSession(id, start, owner: 'local-test');
  return WorkoutSession(
    id: id,
    ownerId: 'local-test',
    day: LocalDate.of(start),
    program: made.program,
    planDay: made.planDay,
    planWeek: made.planWeek,
    title: title,
    sessionType: made.sessionType,
    minutes: made.minutes,
    startedAtUtc: start.toUtc(),
    startUtcOffset: start.timeZoneOffset,
    finishedAtUtc: finish?.toUtc(),
    finishUtcOffset: finish?.timeZoneOffset,
    finishEventId: eid('$id-finish'),
    exercises: made.exercises,
  );
}

Future<LocalStore> _store(
  WidgetTester tester,
  List<WorkoutSession> workouts,
) async {
  final store = testStore();
  await tester.runAsync(() async {
    await store.workouts.ensurePlan(
      'local-test',
      () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 9)),
    );
    for (final workout in workouts) {
      await store.workouts.storeOtherWorkout(workout);
    }
  });
  return store;
}

Finder _weekWorkout(String id) =>
    find.byKey(ValueKey<String>('fs-week-workout-$id'));

Future<void> _open(WidgetTester tester, Finder row) async {
  await tapVisible(tester, row);
  expect(find.byType(WorkoutPage), findsOneWidget);
}

String? _openedId(WidgetTester tester) =>
    tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId;

Future<void> _backToTrain(WidgetTester tester) async {
  await openTab(tester, 'Train');
  await openTab(tester, 'Train');
}

/// A past lifting day with two finished workouts.
List<WorkoutSession> _pastDayTwoFinished() => <WorkoutSession>[
  _workout(
    'mon-early',
    'From your other phone',
    DateTime(2026, 11, 9, 6),
    finish: DateTime(2026, 11, 9, 6, 50),
  ),
  _workout(
    'mon-late',
    'Full Body A: Back Squat',
    DateTime(2026, 11, 9, 17),
    finish: DateTime(2026, 11, 9, 17, 55),
  ),
];

void main() {
  setUpAll(loadAppFonts);

  Finder jump() => find.byKey(const ValueKey('fs-history-months'));
  Finder choice(String label) => find.byWidgetPredicate(
    (widget) => widget is FsButton && widget.label == label,
    description: label,
  );

  List<WorkoutSession> history() => [
    ..._pastDayTwoFinished(),
    for (var month = 1; month <= 12; month++)
      _workout(
        'older-$month',
        'Full Body A: Back Squat',
        DateTime(2025, month, 1, 6),
        finish: DateTime(2025, month, 1, 6, 30),
      ),
  ];

  testWidgets(
    'Earlier days month index reaches a date without hiding other workouts',
    (tester) async {
      final store = await _store(tester, history());
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 25, 19)),
        size: const Size(320, 568),
        textScale: 2,
      );
      await openTab(tester, 'Train');
      await tapVisible(tester, jump());
      expect(choice('November 2025'), findsOneWidget);
      expect(choice('November 2026'), findsOneWidget);
      expect(choice('December 2026'), findsNothing);
      await tapVisible(tester, choice('November 2026'));
      expect(choice('November 2025'), findsNothing);
      final heading = find.text('Monday, November 9, 2026');
      expect(heading.hitTestable(), findsOneWidget);
      expect(Focus.of(tester.element(heading)).hasPrimaryFocus, isTrue);
      expect(
        find.byKey(const ValueKey('fs-earlier-workout-older-11')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('fs-earlier-workout-mon-early')),
        findsOneWidget,
      );
      await _open(
        tester,
        find.byKey(const ValueKey('fs-earlier-workout-mon-late')),
      );
      expect(_openedId(tester), 'mon-late');
      expect(lockedSummary, findsOneWidget);
      await _backToTrain(tester);
      await tapVisible(tester, jump());
      await tapVisible(tester, choice('November 2025'));
      await _open(
        tester,
        find.byKey(const ValueKey('fs-earlier-workout-older-11')),
      );
      expect(_openedId(tester), 'older-11');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Earlier days month resolves the first stored day again on a live read',
    (tester) async {
      final store = await _store(tester, history());
      await pumpApp(
        tester,
        store: store,
        clock: TestClock(DateTime(2026, 11, 25, 19)),
      );
      await openTab(tester, 'Train');
      await tapVisible(tester, jump());
      final pick = tester.widget<FsButton>(choice('November 2026')).onPressed!;
      await tester.runAsync(
        () => store.workouts.storeOtherWorkout(
          _workout(
            'november-sunday',
            'An earlier Sunday',
            DateTime(2026, 11, 1, 6),
            finish: DateTime(2026, 11, 1, 7),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final incoming = find.text('Sunday, November 1, 2026');
      expect(incoming, findsOneWidget);
      expect(choice('November 2026'), findsOneWidget);
      pick();
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(incoming)).hasPrimaryFocus, isTrue);
      expect(incoming.hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'Earlier days month controls expire on cancel and store replacement',
    (tester) async {
      final first = await _store(tester, history());
      final second = await _store(tester, history());
      Future<void> launch(LocalStore store) async {
        await pumpApp(
          tester,
          store: store,
          clock: TestClock(DateTime(2026, 11, 25, 19)),
        );
        await openTab(tester, 'Train');
      }

      await launch(first);
      await tapVisible(tester, jump());
      final stale = tester.widget<FsButton>(choice('November 2026')).onPressed!;
      await tapVisible(tester, jump());
      expect(choice('November 2026'), findsNothing);
      stale();
      await tester.pumpAndSettle();
      expect(jump().hitTestable(), findsOneWidget);
      await tapVisible(tester, jump());
      final previous = tester
          .widget<FsButton>(choice('November 2025'))
          .onPressed!;
      await launch(second);
      expect(choice('November 2025'), findsNothing);
      await tapVisible(tester, jump());
      previous();
      await tester.pumpAndSettle();
      expect(choice('November 2025'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a past day with two finished workouts lists both on Train, '
      'and each opens by its id on its own summary', (tester) async {
    final store = await _store(tester, _pastDayTwoFinished());
    await pumpApp(tester, store: store, clock: TestClock(_sundayEvening));
    await openTab(tester, 'Train');

    expect(_weekWorkout('mon-early'), findsOneWidget);
    expect(_weekWorkout('mon-late'), findsOneWidget);
    // The day's own row does not open one of them for him.
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-week-2026-11-09')),
    );
    expect(find.byType(WorkoutPage), findsNothing);

    await _open(tester, _weekWorkout('mon-early'));
    expect(_openedId(tester), 'mon-early');
    expect(find.text('From your other phone'.toUpperCase()), findsWidgets);
    expect(lockedSummary, findsOneWidget);

    await _backToTrain(tester);
    await _open(tester, _weekWorkout('mon-late'));
    expect(_openedId(tester), 'mon-late');
    expect(find.text('Full Body A: Back Squat'.toUpperCase()), findsWidgets);
    expect(lockedSummary, findsOneWidget);
  });

  testWidgets('a past day with one workout in progress and one finished '
      'lists both: the one in progress opens to be finished, the finished one '
      'on its summary', (tester) async {
    final store = await _store(tester, <WorkoutSession>[
      _workout(
        'wed-done',
        'Finished on the other phone',
        DateTime(2026, 11, 11, 6),
        finish: DateTime(2026, 11, 11, 6, 45),
      ),
      _workout('wed-open', 'Still going', DateTime(2026, 11, 11, 18)),
    ]);
    await pumpApp(tester, store: store, clock: TestClock(_sundayEvening));
    await openTab(tester, 'Train');

    expect(_weekWorkout('wed-done'), findsOneWidget);
    expect(_weekWorkout('wed-open'), findsOneWidget);

    await _open(tester, _weekWorkout('wed-open'));
    expect(_openedId(tester), 'wed-open');
    expect(lockedSummary, findsNothing);
    await showOnWorkoutPage(tester, finishWorkoutButton);
    expect(finishWorkoutButton, findsOneWidget);

    await _backToTrain(tester);
    await _open(tester, _weekWorkout('wed-done'));
    expect(_openedId(tester), 'wed-done');
    expect(lockedSummary, findsOneWidget);
  });

  testWidgets(
    'a single stored workout on a past day the plan does not train '
    '(Saturday, the fourth day, off) is listed on Train and opens by its id',
    (tester) async {
      final store = await _store(tester, <WorkoutSession>[
        _workout(
          'sat-extra',
          'An extra from the other phone',
          DateTime(2026, 11, 14, 7),
          finish: DateTime(2026, 11, 14, 7, 40),
        ),
      ]);
      await pumpApp(tester, store: store, clock: TestClock(_sundayEvening));
      await openTab(tester, 'Train');

      expect(_weekWorkout('sat-extra'), findsOneWidget);
      await _open(tester, _weekWorkout('sat-extra'));
      expect(_openedId(tester), 'sat-extra');
      expect(lockedSummary, findsOneWidget);
    },
  );

  testWidgets('a single stored workout on today, a Sabbath, is offered on '
      "today's card and opens by its id", (tester) async {
    final store = await _store(tester, <WorkoutSession>[
      _workout(
        'sun-extra',
        'A walk he logged elsewhere',
        DateTime(2026, 11, 15, 8),
        finish: DateTime(2026, 11, 15, 8, 30),
      ),
    ]);
    await pumpApp(tester, store: store, clock: TestClock(_sundayEvening));
    await openTab(tester, 'Train');

    final row = find.byKey(
      const ValueKey<String>('fs-train-workout-sun-extra'),
    );
    expect(row, findsOneWidget);
    await _open(tester, row);
    expect(_openedId(tester), 'sun-extra');
    expect(lockedSummary, findsOneWidget);
  });

  testWidgets('a day with one stored workout on a lifting day is not listed '
      'apart: its row opens that workout by its id', (tester) async {
    final store = await _store(tester, <WorkoutSession>[
      _workout(
        'fri-one',
        'Full Body C',
        DateTime(2026, 11, 13, 18),
        finish: DateTime(2026, 11, 13, 18, 50),
      ),
    ]);
    await pumpApp(tester, store: store, clock: TestClock(_sundayEvening));
    await openTab(tester, 'Train');
    expect(_weekWorkout('fri-one'), findsNothing);
    // The row names the stored workout, not what the plan holds for the
    // day, and shows it finished though the day's box is not checked.
    final friday = find.byKey(const ValueKey<String>('fs-week-2026-11-13'));
    expect(
      find.descendant(of: friday, matching: find.text('Full Body C')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: friday,
        matching: find.text('Full Body C: Bench Press'),
      ),
      findsNothing,
    );
    expect(tester.widget<FsChevronRow>(friday).mark, FsRowMark.check);
    // Opened by its id, so another workout of that day arriving later can
    // never be the one this row opens.
    await _open(
      tester,
      find.byKey(const ValueKey<String>('fs-week-2026-11-13')),
    );
    expect(_openedId(tester), 'fri-one');
    expect(lockedSummary, findsOneWidget);
  });

  testWidgets('today with one stored workout opens it by its id from '
      "today's card", (tester) async {
    final store = await _store(tester, <WorkoutSession>[
      _workout('mon-one', 'Full Body A: Back Squat', DateTime(2026, 11, 9, 17)),
    ]);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await _open(tester, trainTodayRow);
    expect(_openedId(tester), 'mon-one');
  });

  testWidgets('every workout of a day before this week is listed under '
      '"Earlier days", a single one on a lifting day included, and each '
      'opens by its id', (tester) async {
    final store = await _store(tester, <WorkoutSession>[
      ..._pastDayTwoFinished(),
      _workout(
        'sat-extra',
        'An extra from the other phone',
        DateTime(2026, 11, 14, 7),
        finish: DateTime(2026, 11, 14, 7, 40),
      ),
      _workout(
        'fri-one',
        'Full Body C',
        DateTime(2026, 11, 13, 18),
        finish: DateTime(2026, 11, 13, 18, 50),
      ),
    ]);
    // Two weeks later: November 9 to 15 is no longer on "Your week".
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 25, 19)),
    );
    await openTab(tester, 'Train');
    Finder earlier(String id) =>
        find.byKey(ValueKey<String>('fs-earlier-workout-$id'));
    expect(_weekWorkout('mon-early'), findsNothing);
    expect(earlier('mon-early'), findsOneWidget);
    expect(earlier('mon-late'), findsOneWidget);
    expect(earlier('sat-extra'), findsOneWidget);
    expect(earlier('fri-one'), findsOneWidget);

    await _open(tester, earlier('mon-late'));
    expect(_openedId(tester), 'mon-late');
    expect(lockedSummary, findsOneWidget);
    await _backToTrain(tester);
    await _open(tester, earlier('sat-extra'));
    expect(_openedId(tester), 'sat-extra');
    await _backToTrain(tester);
    await _open(tester, earlier('fri-one'));
    expect(_openedId(tester), 'fri-one');
    expect(lockedSummary, findsOneWidget);
  });

  testWidgets('every workout of a day after this week (from a phone whose '
      'clock is ahead) is listed under "Later days" and opens by its id', (
    tester,
  ) async {
    final store = await _store(tester, <WorkoutSession>[
      _workout('next-a', 'Ahead one', DateTime(2026, 11, 18, 6)),
      _workout(
        'next-b',
        'Ahead two',
        DateTime(2026, 11, 18, 18),
        finish: DateTime(2026, 11, 18, 18, 40),
      ),
    ]);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    Finder later(String id) =>
        find.byKey(ValueKey<String>('fs-later-workout-$id'));
    expect(later('next-a'), findsOneWidget);
    expect(later('next-b'), findsOneWidget);
    await _open(tester, later('next-b'));
    expect(_openedId(tester), 'next-b');
    expect(lockedSummary, findsOneWidget);
  });

  testWidgets('a link with an id that is not stored, or that names a workout '
      'of another day, says the workout is not on this phone, and offers no '
      "start and no other workout", (tester) async {
    final store = await _store(tester, _pastDayTwoFinished());
    await pumpApp(tester, store: store, clock: TestClock(_sundayEvening));
    await openTab(tester, 'Train');
    final router = GoRouter.of(tester.element(find.byType(TrainPage)));
    final notFound = find.byKey(const ValueKey<String>('fs-workout-not-found'));

    router.go('/train/workout/2026-11-09?session=nope');
    await tester.pumpAndSettle();
    expect(notFound, findsOneWidget);
    expect(find.text('This workout is not on this phone.'), findsOneWidget);
    expect(lockedSummary, findsNothing);
    expect(startWorkoutButton, findsNothing);

    // mon-late is Monday's: asked for under Wednesday, it is not shown.
    router.go('/train/workout/2026-11-11?session=mon-late');
    await tester.pumpAndSettle();
    expect(notFound, findsOneWidget);
    expect(find.text('Full Body A: Back Squat'.toUpperCase()), findsNothing);
    expect(startWorkoutButton, findsNothing);
  });

  testWidgets('a link whose id is another owner\'s workout on that very day, '
      'or another day\'s workout asked for under a day with one of its own, '
      'shows neither', (tester) async {
    final store = await _store(tester, <WorkoutSession>[
      _workout(
        'wed-own',
        'Wednesday\'s own',
        DateTime(2026, 11, 11, 6),
        finish: DateTime(2026, 11, 11, 6, 40),
      ),
      ..._pastDayTwoFinished(),
    ]);
    final made = _workout(
      'not-his',
      'Another man\'s',
      DateTime(2026, 11, 11, 7),
      finish: DateTime(2026, 11, 11, 7, 40),
    );
    await tester.runAsync(
      () => store.workouts.storeOtherWorkout(
        WorkoutSession(
          id: made.id,
          ownerId: 'local-someone-else',
          day: made.day,
          program: made.program,
          planDay: made.planDay,
          planWeek: made.planWeek,
          title: made.title,
          sessionType: made.sessionType,
          minutes: made.minutes,
          startedAtUtc: made.startedAtUtc,
          startUtcOffset: made.startUtcOffset,
          finishedAtUtc: made.finishedAtUtc,
          finishUtcOffset: made.finishUtcOffset,
          finishEventId: made.finishEventId,
          exercises: const <SessionExercise>[],
        ),
      ),
    );
    await pumpApp(tester, store: store, clock: TestClock(_sundayEvening));
    await openTab(tester, 'Train');
    final router = GoRouter.of(tester.element(find.byType(TrainPage)));
    final notFound = find.byKey(const ValueKey<String>('fs-workout-not-found'));

    router.go('/train/workout/2026-11-11?session=not-his');
    await tester.pumpAndSettle();
    expect(notFound, findsOneWidget);
    expect(find.text('Another man\'s'.toUpperCase()), findsNothing);
    expect(find.text('Wednesday\'s own'.toUpperCase()), findsNothing);

    router.go('/train/workout/2026-11-11?session=mon-late');
    await tester.pumpAndSettle();
    expect(notFound, findsOneWidget);
    expect(find.text('Wednesday\'s own'.toUpperCase()), findsNothing);
    expect(lockedSummary, findsNothing);
  });

  for (final (name, themeMode) in <(String, ThemeMode)>[
    ('dark', ThemeMode.dark),
    ('light', ThemeMode.light),
  ]) {
    testWidgets('Train with a past day of two workouts, $name', (tester) async {
      final store = await _store(tester, _pastDayTwoFinished());
      await pumpApp(
        tester,
        store: store,
        themeMode: themeMode,
        clock: TestClock(_sundayEvening),
      );
      await openTab(tester, 'Train');
      // Frame the whole week independently of what comes after it.
      final week = find.ancestor(
        of: find.text('Your week'),
        matching: find.byType(FsCard),
      );
      await tester.ensureVisible(week);
      await tester.pumpAndSettle();
      expect(_weekWorkout('mon-early').hitTestable(), findsOneWidget);
      expect(_weekWorkout('mon-late').hitTestable(), findsOneWidget);
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/train_past_day_two_workouts_$name.png'),
      );
    }, skip: !Platform.isWindows);
  }
}
