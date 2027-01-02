import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart'
    show WorkoutKey, workoutViewModelProvider;
import 'package:go_router/go_router.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show newSession;

/// S4a slice 4, P19: a day with two workouts. Train opens the one in
/// progress, or else the one finished last, says the day has more than
/// one, and opens each, a finished one on its summary and one in progress
/// on its own page. Two workouts on one day come only from his other phone
/// or the signed-out profile (W1), so the test puts them in the store.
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

Future<LocalStore> _storeWithTwo(WidgetTester tester) async {
  final store = testStore();
  await tester.runAsync(() async {
    await store.workouts.storeOtherWorkout(
      _workout(
        'w-early',
        'From your other phone',
        DateTime(2026, 11, 9, 6),
        finish: DateTime(2026, 11, 9, 6, 50),
      ),
    );
    await store.workouts.storeOtherWorkout(
      _workout('w-late', 'Full Body A: Back Squat', DateTime(2026, 11, 9, 17)),
    );
  });
  return store;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('Train says the day has two workouts and opens each by its id', (
    tester,
  ) async {
    final store = await _storeWithTwo(tester);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');

    expect(
      find.byKey(const ValueKey<String>('fs-train-more-than-one')),
      findsOneWidget,
    );
    expect(find.text('This day has 2 workouts.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('fs-train-today')), findsNothing);

    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-train-workout-w-early')),
    );
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(
      tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId,
      'w-early',
    );
    expect(find.text('From your other phone'.toUpperCase()), findsWidgets);
    expect(lockedSummary, findsOneWidget);

    await openTab(tester, 'Train');
    await openTab(tester, 'Train');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-train-workout-w-late')),
    );
    expect(
      tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId,
      'w-late',
    );
    expect(lockedSummary, findsNothing);
    await showOnWorkoutPage(tester, finishWorkoutButton);
    expect(finishWorkoutButton, findsOneWidget);
  });

  for (final action in ['Close', 'Back', 'Save']) {
    testWidgets('journal $action returns to the selected same-day workout', (
      tester,
    ) async {
      final store = await _storeWithTwo(tester);
      final app = await pumpApp(
        tester,
        store: store,
        clock: TestClock(liftingEvening),
      );
      await openTab(tester, 'Train');
      final router = GoRouter.of(tester.element(find.byType(TrainPage)));
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-workout-w-early')),
      );
      final write = find.byKey(
        const ValueKey<String>('fs-workout-write-about'),
      );
      await showOnWorkoutPage(tester, write);
      await tester.tap(write);
      await tester.pumpAndSettle();
      expect(find.textContaining('From your other phone'), findsOneWidget);
      await typeInto(tester, entryBox, 'A private reflection.');
      expect(
        router.state.uri.toString(),
        '/train/workout/2026-11-09/write?session=w-early',
      );
      if (action == 'Save') {
        await tapVisible(tester, entrySave);
      } else if (action == 'Close') {
        await tapVisible(
          tester,
          find.byKey(const ValueKey<String>('fs-entry-close')),
        );
      } else {
        await systemBack(tester);
      }
      expect(
        router.state.uri.toString(),
        '/train/workout/2026-11-09?session=w-early',
      );
      expect(
        tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId,
        'w-early',
      );
      expect(lockedSummary, findsOneWidget);
      final entries = await app.savedJournal(tester);
      if (action == 'Save') {
        expect(entries.single.prompt, contains('From your other phone'));
        final wrote = find.byKey(
          const ValueKey<String>('fs-workout-wrote-about'),
        );
        await showOnWorkoutPage(tester, wrote);
        expect(wrote, findsOneWidget);
      } else {
        expect(entries, isEmpty);
      }
      expect(
        (await store.workouts.readSessionById('w-late'))!.finished,
        isFalse,
      );
    });
  }

  testWidgets(
    'reordering the selected same-day session never replaces it with the default',
    (tester) async {
      final store = testStore();
      await tester.runAsync(() async {
        await store.workouts.storeOtherWorkout(
          _workout('first', 'Earlier', DateTime(2026, 11, 9, 6)),
        );
        await store.workouts.storeOtherWorkout(
          _workout('later', 'Later', DateTime(2026, 11, 9, 17)),
        );
      });
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      await openTab(tester, 'Train');
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-train-workout-first')),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      );
      const day = LocalDate(2026, 11, 9);
      final byDay = workoutViewModelProvider(const WorkoutKey(day));
      final selected = workoutViewModelProvider(const WorkoutKey(day, 'first'));
      final follow = container.listen(byDay, (_, _) {});
      addTearDown(follow.close);
      await tester.pumpAndSettle();
      WorkoutSession shown() => container.read(selected).requireValue.session!;
      expect(container.read(byDay).requireValue.session!.id, 'later');
      final original = shown();
      expect(original.id, 'first');
      final save = container
          .read(selected.notifier)
          .moveBlock(original, original.exercises.first.id, 1);
      // Check the optimistic frame as well as the store's eventual answer.
      expect(shown().id, 'first');
      expect(shown().exercises.last.id, original.exercises.first.id);
      expect(
        container.read(byDay).requireValue.session!.exercises.first.id,
        'later-squat',
      );
      await tester.pumpAndSettle();
      expect(await save, isTrue);
      expect(shown().id, 'first');
      expect(
        (await store.workouts.readSessionById('first'))!.exercises.first.id,
        'first-plank',
      );
      expect(
        (await store.workouts.readSessionById('later'))!.exercises.first.id,
        'later-squat',
      );
    },
  );

  testWidgets('finishing on a page opened by its id finishes that workout '
      'and not the one the day shows', (tester) async {
    final store = testStore();
    await tester.runAsync(() async {
      await store.workouts.storeOtherWorkout(
        _workout('w-a', 'The earlier one', DateTime(2026, 11, 9, 6)),
      );
      await store.workouts.storeOtherWorkout(
        _workout('w-b', 'The later one', DateTime(2026, 11, 9, 17)),
      );
    });
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    // The day shows w-b, started last; he opens w-a.
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-train-workout-w-a')),
    );
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    // Nothing is entered: he is asked whether to finish anyway, and until he
    // answers nothing is finished.
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    expect(anyway, findsOneWidget);
    expect(
      (await tester.runAsync(
        () => store.workouts.readSessionById('w-a'),
      ))!.finished,
      isFalse,
    );
    await tester.tap(anyway);
    await tester.pumpAndSettle();
    final a = await tester.runAsync(
      () => store.workouts.readSessionById('w-a'),
    );
    final b = await tester.runAsync(
      () => store.workouts.readSessionById('w-b'),
    );
    expect(a!.finished, isTrue);
    expect(b!.finished, isFalse);
  });

  testWidgets('"Finish now" finishes the workout its card shows, also when '
      'another of that day arrives before the card is drawn again', (
    tester,
  ) async {
    final store = testStore();
    await tester.runAsync(
      () => store.workouts.storeOtherWorkout(
        _workout('w-a', 'The earlier one', DateTime(2026, 11, 9, 6)),
      ),
    );
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 10, 7)),
    );
    await openTab(tester, 'Train');
    final finishNow = find.byKey(const ValueKey<String>('fs-train-finish-now'));
    await tester.ensureVisible(finishNow);
    await tester.pumpAndSettle();
    // In progress and started later: from now on it is the one Monday shows.
    // It has a set with reps and no weight, which would have to be fixed.
    await tester.runAsync(() async {
      final later = _workout('w-b', 'The later one', DateTime(2026, 11, 9, 17));
      await store.workouts.storeOtherWorkout(later);
      await store.workouts.setReps(later.exercises.first.sets.first.id, 5);
    });
    await tester.tap(finishNow);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('fs-finish-fix')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
    await tester.pumpAndSettle();

    final both = await tester.runAsync(
      () async => (
        await store.workouts.readSessionById('w-a'),
        await store.workouts.readSessionById('w-b'),
      ),
    );
    expect(both!.$1!.finished, isTrue);
    expect(both.$1!.finishedAtUtc, DateTime(2026, 11, 10, 7).toUtc());
    expect(both.$2!.finished, isFalse);
    expect(lockedSummary, findsOneWidget);
  });

  testWidgets('"Finish now" on a workout with a set to fix finishes nothing, '
      'also when a later one of that day has only empty sets', (tester) async {
    final store = testStore();
    await tester.runAsync(() async {
      final his = _workout('w-a', 'The earlier one', DateTime(2026, 11, 9, 6));
      await store.workouts.storeOtherWorkout(his);
      await store.workouts.setReps(his.exercises.first.sets.first.id, 5);
    });
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 10, 7)),
    );
    await openTab(tester, 'Train');
    final finishNow = find.byKey(const ValueKey<String>('fs-train-finish-now'));
    await tester.ensureVisible(finishNow);
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => store.workouts.storeOtherWorkout(
        _workout('w-b', 'The later one', DateTime(2026, 11, 9, 17)),
      ),
    );
    await tester.tap(finishNow);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('fs-finish-anyway')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
    await tester.pumpAndSettle();
    final both = await tester.runAsync(
      () async => (
        await store.workouts.readSessionById('w-a'),
        await store.workouts.readSessionById('w-b'),
      ),
    );
    expect(both!.$1!.finished, isFalse);
    expect(both.$2!.finished, isFalse);
  });

  testWidgets('while one of two workouts of a day is being discarded, its row '
      'opens nothing and the other still opens; the other is kept', (
    tester,
  ) async {
    final store = testStore();
    await tester.runAsync(() async {
      await store.workouts.storeOtherWorkout(
        _workout('w-a', 'The earlier one', DateTime(2026, 11, 9, 6)),
      );
      await store.workouts.storeOtherWorkout(
        _workout('w-b', 'The later one', DateTime(2026, 11, 9, 17)),
      );
    });
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(DateTime(2026, 11, 10, 7)),
    );
    await openTab(tester, 'Train');
    FsChevronRow row(String id) => tester.widget<FsChevronRow>(
      find.byKey(ValueKey<String>('fs-week-workout-$id'), skipOffstage: false),
    );
    final workouts = store.workouts as TestWorkoutRepository;
    workouts.hold();
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-train-discard')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-discard-confirm')),
    );
    expect(row('w-b').onTap, isNull);
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-week-workout-w-a')),
    );
    expect(
      tester.widget<WorkoutPage>(find.byType(WorkoutPage)).sessionId,
      'w-a',
    );
    expect(find.text('THE EARLIER ONE'), findsOneWidget);

    workouts.release();
    await tester.pumpAndSettle();
    expect(find.text('THE EARLIER ONE'), findsOneWidget);
    final both = await tester.runAsync(
      () async => (
        await store.workouts.readSessionById('w-a'),
        await store.workouts.readSessionById('w-b'),
      ),
    );
    expect(both!.$1, isNotNull);
    expect(both.$2, isNull);
  });

  testWidgets('a page asked for with an id of another day, or with an id '
      'that is not stored, says the workout is not on this phone and never '
      'offers a start', (tester) async {
    final store = await _storeWithTwo(tester);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    final router = GoRouter.of(tester.element(find.byType(TrainPage)));
    final notFound = find.byKey(const ValueKey<String>('fs-workout-not-found'));
    router.go('/train/workout/2026-11-10?session=w-late');
    await tester.pumpAndSettle();
    expect(notFound, findsOneWidget);
    expect(find.text('Full Body A: Back Squat'.toUpperCase()), findsNothing);
    expect(lockedSummary, findsNothing);
    expect(startWorkoutButton, findsNothing);
    router.go('/train/workout/2026-11-09?session=nope');
    await tester.pumpAndSettle();
    expect(notFound, findsOneWidget);
    expect(lockedSummary, findsNothing);
    expect(startWorkoutButton, findsNothing);
  });

  testWidgets('at the largest text on a short screen, "not on this phone" and '
      'a failed load with "Try again" scroll, and nothing is cut off', (
    tester,
  ) async {
    final store = await _storeWithTwo(tester);
    await pumpApp(
      tester,
      store: store,
      clock: TestClock(liftingEvening),
      size: const Size(375, 420),
      textScale: 3.12,
    );
    await openTab(tester, 'Train');
    final router = GoRouter.of(tester.element(find.byType(TrainPage)));

    router.go('/train/workout/2026-11-09?session=nope');
    await tester.pumpAndSettle();
    final notFound = find.byKey(const ValueKey<String>('fs-workout-not-found'));
    await tester.ensureVisible(notFound);
    await tester.pumpAndSettle();
    expect(tester.getRect(notFound).bottom, lessThanOrEqualTo(420));

    (store.workouts as TestWorkoutRepository).failSessionReads = true;
    router.go('/train/workout/2026-11-10');
    await tester.pumpAndSettle();
    final tryAgain = find.byWidgetPredicate(
      (w) => w is FsButton && w.label == 'Try again',
    );
    await tester.ensureVisible(tryAgain);
    await tester.pumpAndSettle();
    expect(tester.getRect(tryAgain).bottom, lessThanOrEqualTo(420));
    (store.workouts as TestWorkoutRepository).failSessionReads = false;
    await tester.tap(tryAgain);
    await tester.pumpAndSettle();
    expect(find.text('This workout could not be loaded.'), findsNothing);
  });

  testWidgets('starting a second workout that day is still refused: the day '
      'opens the one in progress', (tester) async {
    final store = await _storeWithTwo(tester);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    final shown = await tester.runAsync(
      () => store.workouts.readSession(
        'local-test',
        const LocalDate(2026, 11, 9),
      ),
    );
    expect(shown!.id, 'w-late');
    final started = await tester.runAsync(
      () => store.workouts.startSession(
        newSession('w-third', DateTime(2026, 11, 9, 18), owner: 'local-test'),
      ),
    );
    expect(started!.id, 'w-late');
  });

  for (final (name, themeMode) in <(String, ThemeMode)>[
    ('dark', ThemeMode.dark),
    ('light', ThemeMode.light),
  ]) {
    testWidgets('Train on a day with two workouts, $name', (tester) async {
      final store = await _storeWithTwo(tester);
      await pumpApp(
        tester,
        store: store,
        themeMode: themeMode,
        clock: TestClock(liftingEvening),
      );
      await openTab(tester, 'Train');
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/train_two_workouts_$name.png'),
      );
    }, skip: !Platform.isWindows);
  }
}
