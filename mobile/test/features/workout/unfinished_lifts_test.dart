import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart'
    show AskedOfAWeek, exercise, newSession;

final _filter = find.byKey(const ValueKey<String>('fs-lift-unfinished'));
final _go = find.byKey(const ValueKey<String>('fs-go-to-lift'));
final _search = find.byKey(const ValueKey<String>('fs-lift-search'));
Finder _row(String id) => find.byKey(ValueKey<String>('fs-jump-lift-$id'));

Future<void> _seed(WidgetTester tester, AppHarness app) async {
  final weighted =
      exercise('weighted', position: 0, movementId: 'Squat', sets: 1).withSets(
        const [
          SessionSet(
            id: 'weighted-s0',
            position: 0,
            target: '5',
            reps: 5,
            weightLb: 100,
          ),
        ],
      );
  final partial = exercise('partial', position: 1, movementId: 'Bench', sets: 2)
      .withSets(const [
        SessionSet(
          id: 'partial-w0',
          position: 0,
          target: '5',
          reps: 5,
          weightLb: 30,
          kind: SetKind.warmUp,
        ),
        SessionSet(id: 'partial-s0', position: 0, target: '5', reps: 5),
        SessionSet(
          id: 'partial-s1',
          position: 1,
          target: '5',
          reps: 5,
          weightLb: 50,
        ),
        SessionSet(id: 'partial-s2', position: 2, target: '5'),
      ]);
  final timed =
      exercise(
        'timed',
        position: 2,
        movementId: 'Plank',
        measure: SetMeasure.seconds,
        weightMode: WeightMode.none,
        sets: 1,
      ).withSets(const [
        SessionSet(id: 'timed-s0', position: 0, target: '30 sec', reps: 30),
      ]);
  final tick = exercise(
    'tick',
    position: 3,
    movementId: 'Stretch',
    measure: SetMeasure.tick,
    weightMode: WeightMode.none,
    sets: 1,
  );
  final body =
      exercise(
        'body',
        position: 4,
        movementId: 'Pull-up',
        measure: SetMeasure.reps,
        weightMode: WeightMode.optional,
        sets: 1,
      ).withSets(const [
        SessionSet(id: 'body-s0', position: 0, target: '5', reps: 5),
      ]);
  await tester.runAsync(
    () => app.store.workouts.seedSession(
      newSession(
        'filter-session',
        liftingEvening,
        owner: app.ownerId,
        exercises: [weighted, partial, timed, tick, body],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('unfinished list appearance in ${mode.name}', (tester) async {
      final app = await pumpApp(
        tester,
        clock: TestClock(liftingEvening),
        themeMode: mode,
      );
      await _seed(tester, app);
      await openTodaysWorkout(tester);
      await tapVisible(tester, _go);
      await tapVisible(tester, _filter);
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(FsDialog),
        matchesGoldenFile('goldens/unfinished_lifts_${mode.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }

  testWidgets(
    'unfinished filter counts, searches and resets without changing the workout',
    (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await _seed(tester, app);
      await openTodaysWorkout(tester);
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      await tester.pumpAndSettle();
      final before = (await app.savedSession(
        tester,
        const LocalDate(2026, 11, 9),
      ))!;
      final semantics = tester.ensureSemantics();
      await tapVisible(tester, _go);
      expect(find.bySemanticsLabel('Unfinished only'), findsOneWidget);
      semantics.dispose();
      expect(
        tester.widget<FsChevronRow>(_row('partial')).subtitle,
        'Lift 2 of 5 · 2 of 4 sets unlogged',
      );
      expect(
        tester.widget<FsChevronRow>(_row('tick')).subtitle,
        'Lift 4 of 5 · 1 of 1 set unlogged',
      );
      final originalTap = tester.widget<FsChevronRow>(_row('weighted')).onTap!;
      await tapVisible(tester, _filter);
      expect(_row('weighted'), findsNothing);
      expect(_row('timed'), findsNothing);
      expect(_row('body'), findsNothing);
      expect(_row('partial'), findsOneWidget);
      expect(_row('tick'), findsOneWidget);
      originalTap();
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsOneWidget);
      await tester.enterText(_search, '4');
      await tester.pumpAndSettle();
      expect(_row('tick'), findsOneWidget);
      expect(_row('partial'), findsNothing);
      await tester.enterText(_search, '2');
      await tester.pumpAndSettle();
      expect(_row('partial'), findsOneWidget);
      await tapVisible(tester, _filter);
      await tester.enterText(_search, '');
      await tester.pumpAndSettle();
      expect(_row('weighted'), findsOneWidget);
      expect(_row('timed'), findsOneWidget);
      await tapVisible(tester, _filter);
      await tapVisible(tester, find.text('CANCEL'));
      await tapVisible(tester, _go);
      expect(tester.widget<FilterChip>(_filter).selected, isFalse);
      expect(_row('weighted'), findsOneWidget);
      await tapVisible(tester, _filter);
      await tapVisible(tester, _row('partial'));
      expect(find.byType(FsDialog), findsNothing);
      expect(
        find
            .descendant(
              of: find.byKey(
                const ValueKey<String>('fs-workout-row-exercise-partial'),
              ),
              matching: find.text('Bench'),
            )
            .hitTestable(),
        findsOneWidget,
      );
      final after = (await app.savedSession(
        tester,
        const LocalDate(2026, 11, 9),
      ))!;
      expect(after.totals.loggedSets, before.totals.loggedSets);
      expect(after.finished, before.finished);
      expect(
        [
          for (final e in after.exercises)
            (e.restBaseSeconds, e.restEndsAtUtc, e.restPausedSeconds),
        ],
        [
          for (final e in before.exercises)
            (e.restBaseSeconds, e.restEndsAtUtc, e.restPausedSeconds),
        ],
      );
      expect(
        [
          for (final e in after.exercises)
            for (final s in e.sets)
              (s.id, s.reps, s.weightLb, s.ticked, s.kind),
        ],
        [
          for (final e in before.exercises)
            for (final s in e.sets)
              (s.id, s.reps, s.weightLb, s.ticked, s.kind),
        ],
      );
      expect(
        after.exercises.map((e) => e.sets.length).toList(),
        before.exercises.map((e) => e.sets.length).toList(),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'unfinished counts track live sets and stale rows cannot select',
    (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await _seed(tester, app);
      await openTodaysWorkout(tester);
      await tapVisible(tester, _go);
      await tapVisible(tester, _filter);
      final stale = tester.widget<FsChevronRow>(_row('partial')).onTap!;
      await tester.runAsync(() async {
        await app.store.workouts.setWeight('partial-s0', 45);
        await app.store.workouts.setReps('partial-s2', 6);
        await app.store.workouts.setWeight('partial-s2', 55);
      });
      await tester.pumpAndSettle();
      expect(_row('partial'), findsNothing);
      stale();
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsOneWidget);
      await tester.runAsync(
        () => app.store.workouts.setTicked('tick-s0', ticked: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('All lifts are logged.'), findsOneWidget);
      await tester.runAsync(
        () => app.store.workouts.addSet('partial', setId: 'another-set'),
      );
      await tester.pumpAndSettle();
      expect(_row('partial'), findsOneWidget);
      expect(
        tester.widget<FsChevronRow>(_row('partial')).subtitle,
        'Lift 2 of 5 · 1 of 5 sets unlogged',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('filtered search keeps the running rest shortcut', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await _seed(tester, app);
    final end = liftingEvening.toUtc().add(const Duration(minutes: 5));
    await tester.runAsync(
      () => app.store.workouts.setRest(
        'partial',
        baseSeconds: 300,
        endsAtUtc: end,
      ),
    );
    await openTodaysWorkout(tester);
    await tapVisible(tester, _go);
    await tapVisible(tester, _filter);
    await tester.enterText(_search, '2');
    await tester.pumpAndSettle();
    final shortcut = find.byKey(const ValueKey<String>('fs-jump-rest-partial'));
    expect(shortcut, findsOneWidget);
    await tapVisible(tester, shortcut);
    expect(find.byType(FsDialog), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('fs-rest-go-1')).hitTestable(),
      findsOneWidget,
    );
    final saved = (await app.savedSession(
      tester,
      const LocalDate(2026, 11, 9),
    ))!;
    expect(saved.exercises[1].restEndsAtUtc, end);
    expect(tester.takeException(), isNull);
  });

  testWidgets('retained filter action cannot survive leaving the tab', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await _seed(tester, app);
    await openTodaysWorkout(tester);
    await tapVisible(tester, _go);
    final retained = tester.widget<FilterChip>(_filter).onSelected!;
    tester
        .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
        .goBranch(ShellDestinations.all.indexOf(ShellDestinations.today));
    await tester.pumpAndSettle();
    retained(true);
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog, skipOffstage: false), findsNothing);
    tester
        .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
        .goBranch(ShellDestinations.all.indexOf(ShellDestinations.train));
    await tester.pumpAndSettle();
    await tapVisible(tester, _go);
    expect(tester.widget<FilterChip>(_filter).selected, isFalse);
    expect(tester.takeException(), isNull);
  });
}
