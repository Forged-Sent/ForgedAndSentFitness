import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/memory_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/seed_alternates.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_alternates.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/swap_dialog.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart'
    show backToThePlan, notOffered, plannedLiftOf, storedPlanProvider;

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart'
    show AskedOfAWeek, exercise, newSession, nothingSeen;

const LocalDate _monday = LocalDate(2026, 11, 9);

/// "Alt", beside "Add set" on the exercise at [place].
Finder _alt(int place) => find.byKey(ValueKey<String>('fs-swap-$place'));

Finder _option(int group, int lift) =>
    find.byKey(ValueKey<String>('fs-swap-option-$group-$lift'));

/// Every lift the open list offers.
List<FsButton> _options(WidgetTester tester) => tester
    .widgetList<FsButton>(
      find.byWidgetPredicate(
        (Widget w) =>
            w is FsButton &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('fs-swap-option-'),
        skipOffstage: false,
      ),
    )
    .toList();

final Finder _keep = find.byKey(const ValueKey<String>('fs-swap-keep'));

Future<void> _tapOnPage(WidgetTester tester, Finder finder) async {
  await showOnWorkoutPage(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the first lift's list and picks its first alternate, the goblet
/// squat.
Future<void> _swapSquat(WidgetTester tester) async {
  await _tapOnPage(tester, _alt(0));
  await tester.ensureVisible(_option(0, 0));
  await tester.tap(_option(0, 0));
  await tester.pumpAndSettle();
}

final Finder _saveFailed = find.byKey(
  const ValueKey<String>('fs-workout-save-failed'),
);

/// Under the lift he has, after the one he picked was not put there.
Finder _notMade(int place) =>
    find.byKey(ValueKey<String>('fs-swap-not-made-$place'));
Finder _keepLift(int place) =>
    find.byKey(ValueKey<String>('fs-swap-keep-lift-$place'));

const Key _finishWithKey = ValueKey<String>('fs-finish-with-lift');
const Key _finishBackKey = ValueKey<String>('fs-finish-back');

/// Finishes the workout, though it has blank sets.
Future<void> _finishAnyway(WidgetTester tester) async {
  await _tapOnPage(tester, finishWorkoutButton);
  await tester.tap(find.byKey(_finishAnywayKey));
  await tester.pumpAndSettle();
  expect(lockedSummary, findsOneWidget);
}

const Key _finishAnywayKey = ValueKey<String>('fs-finish-anyway');

Future<SessionExercise> _first(WidgetTester tester, AppHarness app) async =>
    (await app.savedSession(tester, _monday))!.exercises.first;

void main() {
  setUpAll(loadAppFonts);

  Future<AppHarness> started(WidgetTester tester) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    return app;
  }

  group('swap a lift for this session (choice A of the decision '
      '2026-12-06-workout-swaps)', () {
    testWidgets('"Alt" opens the seed\'s alternates under their reason, with '
        'the seed\'s own line, and asks nothing about his body', (
      tester,
    ) async {
      await started(tester);
      await _tapOnPage(tester, _alt(0));

      expect(find.text('NO BARBELL'), findsOneWidget);
      expect(find.textContaining(swapDisclaimer), findsOneWidget);
      expect(find.textContaining(swapNotCheckedNotice), findsOneWidget);
      for (final body in <String>[
        'KNEE',
        'HIP',
        'LOW BACK',
        'SHOULDER',
        'ELBOW OR WRIST',
        'ANY DISCOMFORT',
      ]) {
        expect(find.text(body, skipOffstage: false), findsNothing);
      }
      // A lift he has not swapped needs no way back to the plan.
      expect(find.text(backToThePlan.toUpperCase()), findsNothing);
    });

    testWidgets('picking one puts it in the lift\'s place and stores it; the '
        'other lifts stay, and it is still there after closing the app', (
      tester,
    ) async {
      final app = await started(tester);
      final before = (await app.savedSession(tester, _monday))!;
      final name = tester.widget<Text>(find.text('Barbell Back Squat')).data!;
      expect(name, 'Barbell Back Squat');

      await _swapSquat(tester);

      final after = (await app.savedSession(tester, _monday))!;
      expect(after.exercises.first.movementId, 'Goblet Squat');
      expect(
        after.exercises.skip(1).map((e) => e.movementId),
        before.exercises.skip(1).map((e) => e.movementId),
      );
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(find.text(after.exercises.first.name), findsOneWidget);
      expect(find.text('Barbell Back Squat'), findsNothing);

      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(find.text(after.exercises.first.name), findsOneWidget);
    });

    testWidgets('"Keep it as it is" and Android back change nothing', (
      tester,
    ) async {
      final app = await started(tester);
      await _tapOnPage(tester, _alt(0));
      await tester.ensureVisible(_keep);
      await tester.tap(_keep);
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsNothing);
      expect((await _first(tester, app)).movementId, 'Back Squat');

      await _tapOnPage(tester, _alt(0));
      await systemBack(tester);
      expect(find.byType(FsDialog), findsNothing);
      expect((await _first(tester, app)).movementId, 'Back Squat');
    });

    testWidgets('once he enters anything in a set "Alt" is gone, and it is '
        'back when the set is empty again', (tester) async {
      await started(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      expect(_alt(0), findsNothing);
      await typeNumber(tester, repsField(0, 0), '');
      await showOnWorkoutPage(tester, _alt(0));
      expect(_alt(0), findsOneWidget);
    });

    testWidgets('what he typed that did not save keeps the lift too', (
      tester,
    ) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 0), '5');
      expect(_alt(0), findsNothing);
    });

    testWidgets('"last time" is then the new lift\'s own, found by its '
        'movement', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await tester.runAsync(() async {
        final workouts = app.store.workouts;
        await workouts.seedSession(
          newSession(
            'earlier',
            DateTime(2026, 11, 4, 18),
            owner: app.ownerId,
            exercises: <SessionExercise>[
              exercise('e-goblet', position: 0, movementId: 'Goblet Squat'),
              exercise('e-squat', position: 1, movementId: 'Back Squat'),
            ],
          ),
        );
        await workouts.setReps('e-goblet-s0', 12);
        await workouts.setWeight('e-goblet-s0', 50);
        await workouts.setReps('e-squat-s0', 5);
        await workouts.setWeight('e-squat-s0', 135);
      });
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final last = find.byKey(const ValueKey<String>('fs-last-0-0'));
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(tester.widget<Text>(last).data, '135×5');

      await _swapSquat(tester);
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(tester.widget<Text>(last).data, '50×12');
    });

    testWidgets('"last time" says it where the movement had another name that '
        'day: a barbell\'s weight is not one for dumbbells', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await tester.runAsync(() async {
        await app.store.workouts.seedSession(
          newSession(
            'earlier',
            DateTime(2026, 11, 2, 18),
            owner: app.ownerId,
            exercises: <SessionExercise>[
              exercise(
                'e-squat',
                position: 0,
                movementId: 'Back Squat',
                name: 'Dumbbell Squat',
              ),
            ],
          ),
        );
        await app.store.workouts.setReps('e-squat-s0', 12);
        await app.store.workouts.setWeight('e-squat-s0', 40);
      });
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(
        find.text(
          '40 lb × 12 reps on your last working set, as Dumbbell Squat',
        ),
        findsOneWidget,
      );
    });

    testWidgets('he can put the plan\'s lift back', (tester) async {
      final app = await started(tester);
      await _swapSquat(tester);

      await _tapOnPage(tester, _alt(0));
      expect(find.text(backToThePlan.toUpperCase()), findsOneWidget);
      await tester.tap(_option(0, 0));
      await tester.pumpAndSettle();

      final back = await _first(tester, app);
      expect(back.movementId, 'Back Squat');
      expect(back.name, 'Barbell Back Squat');
    });

    testWidgets('after two swaps and closing the app each is offered its own '
        'lift of the plan, never the other\'s', (tester) async {
      final app = await started(tester);
      final planned = (await app.savedSession(tester, _monday))!.exercises;
      final names = <String>[planned[0].name, planned[1].name];
      for (final place in <int>[0, 1]) {
        await _tapOnPage(tester, _alt(place));
        await tester.ensureVisible(_option(0, 0));
        await tester.tap(_option(0, 0));
        await tester.pumpAndSettle();
      }
      final swapped = (await app.savedSession(tester, _monday))!.exercises;
      expect(swapped[0].movementId, isNot(planned[0].movementId));
      expect(swapped[1].movementId, isNot(planned[1].movementId));

      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);
      for (final place in <int>[1, 0]) {
        await _tapOnPage(tester, _alt(place));
        expect(find.text(backToThePlan.toUpperCase()), findsOneWidget);
        expect(
          tester.widget<FsButton>(_option(0, 0)).label,
          names[place],
          reason: 'the plan\'s own lift at place $place',
        );
        await tester.ensureVisible(_option(0, 0));
        await tester.tap(_option(0, 0));
        await tester.pumpAndSettle();
      }
      final back = (await app.savedSession(tester, _monday))!.exercises;
      expect(
        back.map((e) => (e.movementId, e.name, e.prescription)),
        planned.map((e) => (e.movementId, e.name, e.prescription)),
      );
    });

    testWidgets(
      'two swaps with the same prescription keep their originals after reorder and restart',
      (tester) async {
        var app = await started(tester);
        final plan = (await app.savedSession(tester, _monday))!.exercises;
        expect(plan[1].prescription, plan[2].prescription);
        for (final (place, option) in [(1, 1), (2, 0)]) {
          await _tapOnPage(tester, _alt(place));
          await tester.ensureVisible(_option(0, option));
          await tester.tap(_option(0, option));
          await tester.pumpAndSettle();
        }
        await _tapOnPage(
          tester,
          find.byKey(const ValueKey<String>('fs-reorder-exercises')),
        );
        final next = find.byKey(const ValueKey<String>('fs-order-1'));
        await showOnWorkoutPage(tester, next);
        await tester.timedDrag(
          find.byKey(const ValueKey<String>('fs-order-handle-0')),
          Offset(0, tester.getSize(next).height * 0.75),
          const Duration(milliseconds: 600),
        );
        await tester.pumpAndSettle();
        await _tapOnPage(
          tester,
          find.byKey(const ValueKey<String>('fs-reorder-done')),
        );
        app = await relaunchApp(tester, app);
        await openTodaysWorkout(tester);
        final saved = (await app.savedSession(tester, _monday))!;
        expect(saved.exercises.first.movementId, 'Push-Up');
        expect(saved.exercises[2].movementId, 'Dumbbell Row');
        for (final (place, original) in [(0, 1), (2, 2)]) {
          await _tapOnPage(tester, _alt(place));
          expect(find.text(backToThePlan.toUpperCase()), findsOneWidget);
          expect(
            tester.widget<FsButton>(_option(0, 0)).label,
            plan[original].name,
          );
          await tester.ensureVisible(_option(0, 0));
          await tester.tap(_option(0, 0));
          await tester.pumpAndSettle();
        }
        final back = (await app.savedSession(tester, _monday))!.exercises;
        expect(back.first.movementId, 'Dumbbell Bench Press');
        expect(back[2].movementId, 'Barbell Row');
      },
    );

    testWidgets(
      'a swap in flight follows the exercise through a reorder and relaunch',
      (tester) async {
        var app = await started(tester);
        final workouts = app.store.workouts as TestWorkoutRepository;
        final original = await _first(tester, app);
        workouts.hold();
        try {
          await _swapSquat(tester);
          await _tapOnPage(
            tester,
            find.byKey(const ValueKey<String>('fs-reorder-exercises')),
          );
          // Reordering waits for the picker’s saved result.
          expect(
            find.byKey(const ValueKey<String>('fs-order-1')),
            findsNothing,
          );
        } finally {
          workouts.release();
        }
        await tester.pumpAndSettle();
        final next = find.byKey(const ValueKey<String>('fs-order-1'));
        await showOnWorkoutPage(tester, next);
        await tester.timedDrag(
          find.byKey(const ValueKey<String>('fs-order-handle-0')),
          Offset(0, tester.getSize(next).height * 0.75),
          const Duration(milliseconds: 600),
        );
        await tester.pumpAndSettle();
        await _tapOnPage(
          tester,
          find.byKey(const ValueKey<String>('fs-reorder-done')),
        );
        app = await relaunchApp(tester, app);
        await openTodaysWorkout(tester);
        final saved = (await app.savedSession(tester, _monday))!;
        expect(saved.exercises.first.name, 'Dumbbell Bench Press');
        expect(saved.exercises[1].id, original.id);
        expect(saved.exercises[1].movementId, 'Goblet Squat');
        expect(saved.superset, <int>[5, 6]);
      },
    );

    testWidgets('until the page shows the lift he picked, the old one\'s '
        'boxes take nothing', (tester) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await _swapSquat(tester);
      // Still the old lift, with its swap waiting behind a slow disk.
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(find.text('Barbell Back Squat'), findsOneWidget);
      await tester.tap(repsField(0, 0), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(_alt(0), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsNothing);
      // Another lift is not held up, and has its own list meanwhile.
      await _tapOnPage(tester, _alt(1));
      expect(find.byType(FsDialog), findsOneWidget);
      await tester.ensureVisible(_keep);
      await tester.tap(_keep);
      await tester.pumpAndSettle();
      await typeNumber(tester, repsField(1, 0), '8');

      workouts.release();
      await tester.pumpAndSettle();
      await typeNumber(tester, repsField(0, 0), '10');
      final first = await _first(tester, app);
      expect(first.movementId, 'Goblet Squat');
      expect(first.sets.first.reps, 10);
      final other = (await app.savedSession(tester, _monday))!.exercises[1];
      expect(other.sets.first.reps, 8);
    });

    testWidgets('the same on a page he opened again: a swap on its way closes '
        'the old lift\'s boxes there too, so nothing is typed into rows that '
        'are about to go', (tester) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await _swapSquat(tester);
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();

      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(find.text('Barbell Back Squat'), findsOneWidget);
      await tester.tap(repsField(0, 0), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      await typeNumber(tester, repsField(1, 0), '8');

      workouts.release();
      await tester.pumpAndSettle();
      expect((await _first(tester, app)).movementId, 'Goblet Squat');
      await typeNumber(tester, repsField(0, 0), '10');
      expect((await _first(tester, app)).sets.first.reps, 10);
    });

    testWidgets('a swap he picked is made though he leaves the page at once', (
      tester,
    ) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(1, 0), '8');
      await _swapSquat(tester);
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      workouts.release();
      await tester.pumpAndSettle();
      expect((await _first(tester, app)).movementId, 'Goblet Squat');
    });

    testWidgets('what he typed before he left, failing after he picked a lift '
        'on the page he opened again, keeps the lift, and the page says so', (
      tester,
    ) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, weightField(0, 0), '135');
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      await _swapSquat(tester);
      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();

      expect((await _first(tester, app)).movementId, 'Back Squat');
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsOneWidget);
      await typeNumber(tester, weightField(0, 0), '135');
      expect((await _first(tester, app)).sets.first.weightLb, 135);
      // The number is stored; the lift he picked still is not.
      expect(_saveFailed, findsNothing);
      await showOnWorkoutPage(tester, _notMade(0));
      expect(_notMade(0), findsOneWidget);
    });

    for (final entered in <bool>[true, false]) {
      testWidgets(
        entered
            ? 'he typed, picked a lift, left and came back, and only then the '
                  'typing fails: the lift stays, and the page he is on says so'
            : 'a swap that fails after he left: the page he opens next says so',
        (tester) async {
          final app = await started(tester);
          final workouts = app.store.workouts as TestWorkoutRepository;
          workouts.hold();
          if (entered) await typeNumber(tester, weightField(0, 0), '135');
          await _swapSquat(tester);
          await tester.tap(find.text('‹ BACK'));
          await tester.pumpAndSettle();
          if (entered) {
            await tester.tap(trainTodayRow);
            await tester.pumpAndSettle();
          }
          workouts.failNextWrite = true;
          workouts.release();
          await tester.pumpAndSettle();
          if (!entered) {
            await tester.tap(trainTodayRow);
            await tester.pumpAndSettle();
          }

          expect((await _first(tester, app)).movementId, 'Back Squat');
          expect(_saveFailed, entered ? findsOneWidget : findsNothing);
          await showOnWorkoutPage(tester, _notMade(0));
          expect(_notMade(0), findsOneWidget);
        },
      );
    }

    testWidgets('a swap that did not save: Finish asks about it, "Go back" '
        'finishes nothing, and once it is stored nothing is asked', (
      tester,
    ) async {
      final app = await started(tester);
      await typeNumber(tester, repsField(1, 0), '8');
      await typeNumber(tester, weightField(1, 0), '50');
      (app.store.workouts as TestWorkoutRepository).failNextWrite = true;
      await _swapSquat(tester);
      await _tapOnPage(tester, finishWorkoutButton);
      expect(find.byKey(_finishAnywayKey), findsNothing);
      expect(
        find.textContaining(
          'You picked Dumbbell Goblet Squat in place of Barbell Back Squat',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(_finishBackKey));
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);

      await _swapSquat(tester);
      await _finishAnyway(tester);
      expect((await _first(tester, app)).movementId, 'Goblet Squat');
    });

    testWidgets('what he typed fails, the swap is not made for it, and he '
        'clears that box: Finish still asks, and never locks the old lift '
        'without a word', (tester) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, weightField(0, 0), '135');
      workouts.failNextWrite = true;
      await _swapSquat(tester);
      workouts.release();
      await tester.pumpAndSettle();
      await typeNumber(tester, weightField(0, 0), '1');
      await typeNumber(tester, weightField(0, 0), '');
      expect((await _first(tester, app)).canSwap, isTrue);

      await _tapOnPage(tester, finishWorkoutButton);
      expect(find.byKey(_finishAnywayKey), findsNothing);
      expect(find.byKey(_finishWithKey), findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      // He says so himself, and only then is it the old lift.
      await tester.tap(find.byKey(_finishWithKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_finishAnywayKey));
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      expect((await _first(tester, app)).movementId, 'Back Squat');
    });

    for (final reopened in <bool>[false, true]) {
      testWidgets('a whole set stored just before the swap keeps the lift: '
          'Finish asks${reopened ? ', also on a page opened again' : ''}', (
        tester,
      ) async {
        final app = await started(tester);
        final workouts = app.store.workouts as TestWorkoutRepository;
        workouts.hold();
        await typeNumber(tester, repsField(0, 0), '5');
        await typeNumber(tester, weightField(0, 0), '135');
        await _swapSquat(tester);
        workouts.release();
        await tester.pumpAndSettle();
        expect((await _first(tester, app)).movementId, 'Back Squat');
        if (reopened) {
          await tester.tap(find.text('‹ BACK'));
          await tester.pumpAndSettle();
          await tester.tap(trainTodayRow);
          await tester.pumpAndSettle();
        }

        await _tapOnPage(tester, finishWorkoutButton);
        expect(find.byKey(_finishWithKey), findsOneWidget);
        await tester.tap(find.byKey(_finishBackKey));
        await tester.pumpAndSettle();
        expect((await app.savedSession(tester, _monday))!.finished, isFalse);

        // Or he keeps the lift where he stands, and is not asked again.
        await _tapOnPage(tester, _keepLift(0));
        expect(_notMade(0), findsNothing);
        await _finishAnyway(tester);
        final first = await _first(tester, app);
        expect(first.movementId, 'Back Squat');
        expect(first.sets.first.weightLb, 135);
      });
    }

    testWidgets('blank warm-ups do not change the finished work set heading', (
      tester,
    ) async {
      final app = await started(tester);
      await _tapOnPage(
        tester,
        find.byKey(const ValueKey<String>('fs-warm-up-0')),
      );
      await typeNumber(tester, repsField(0, 1), '8');
      await typeNumber(tester, weightField(0, 1), '135');
      expect((await _first(tester, app)).warmUpSets.single.isBlank, isTrue);
      await _finishAnyway(tester);
      expect(find.text('WORK SETS'), findsOneWidget);
      expect(find.text('WARM-UP AND WORK SETS'), findsNothing);
      expect(find.text('W1'), findsNothing);
    });

    testWidgets('warm-ups above the lift keep their labels on Finish', (
      tester,
    ) async {
      final app = await started(tester);
      await _tapOnPage(
        tester,
        find.byKey(const ValueKey<String>('fs-warm-up-0')),
      );
      await typeNumber(tester, repsField(0, 0), '8');
      await typeNumber(tester, weightField(0, 0), '45');
      expect((await _first(tester, app)).warmUpSets.single.reps, 8);
      expect((await _first(tester, app)).workingSets.first.reps, isNull);
      await _finishAnyway(tester);
      expect(find.text('W1'), findsOneWidget);
      expect(find.text('WARM-UP AND WORK SETS'), findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.totals.volumeLb, 360);
    });

    testWidgets('a row added while the list is being read, with an entry that '
        'does not save, keeps the lift and the row', (tester) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final rows = (await _first(tester, app)).sets.length;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      );
      // The plan is slow to be read, so the list is slow to open.
      final plan = Completer<void>();
      workouts.planGate = plan;
      container.invalidate(storedPlanProvider);
      await tester.pump();
      await showOnWorkoutPage(tester, _alt(0));
      await tester.tap(_alt(0));
      await tester.pump();
      expect(find.byType(FsDialog), findsNothing);

      await _tapOnPage(
        tester,
        find.byKey(const ValueKey<String>('fs-add-set-0')),
      );
      expect((await _first(tester, app)).sets, hasLength(rows + 1));
      workouts.failNextWrite = true;
      await typeNumber(tester, weightField(0, rows), '95');
      plan.complete();
      await tester.pumpAndSettle();
      await tester.ensureVisible(_option(0, 0));
      await tester.tap(_option(0, 0));
      await tester.pumpAndSettle();

      final first = await _first(tester, app);
      expect(first.movementId, 'Back Squat');
      expect(first.sets, hasLength(rows + 1));
      await showOnWorkoutPage(tester, _notMade(0));
      expect(_notMade(0), findsOneWidget);
    });

    testWidgets('a swap the store refuses opens the rows again', (
      tester,
    ) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      // Stored before the swap has its turn, so the store keeps the lift.
      await typeNumber(tester, repsField(0, 0), '5');
      await _swapSquat(tester);
      workouts.release();
      await tester.pumpAndSettle();
      expect((await _first(tester, app)).movementId, 'Back Squat');
      // He picked another lift and did not get it: the page says so there.
      await showOnWorkoutPage(tester, _notMade(0));
      expect(
        find.text(
          'Dumbbell Goblet Squat did not save. '
          'This is still Barbell Back Squat.',
        ),
        findsOneWidget,
      );
      await typeNumber(tester, weightField(0, 0), '135');
      expect((await _first(tester, app)).sets.first.weightLb, 135);
      await _tapOnPage(tester, _keepLift(0));
      await _finishAnyway(tester);
      expect((await _first(tester, app)).movementId, 'Back Squat');
      expect((await _first(tester, app)).sets.first.reps, 5);
    });

    testWidgets('what he typed a moment before that then does not save keeps '
        'the lift, and Finish is not stuck', (tester) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, weightField(0, 0), '135');
      workouts.failNextWrite = true;
      // "Alt" is still offered: the store has not answered yet.
      await _swapSquat(tester);
      workouts.release();
      await tester.pumpAndSettle();

      final first = await _first(tester, app);
      expect(first.movementId, 'Back Squat');
      // The box shows what is stored, the page says that it did not save,
      // and he can enter it again.
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('fs-workout-save-failed')),
        findsOneWidget,
      );
      await typeNumber(tester, weightField(0, 0), '140');
      expect((await _first(tester, app)).sets.first.weightLb, 140);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsNothing);
      await typeNumber(tester, repsField(0, 0), '5');
      await _tapOnPage(tester, _keepLift(0));
      await _finishAnyway(tester);
      final finished = await _first(tester, app);
      expect(finished.movementId, 'Back Squat');
      expect(finished.sets.first.weightLb, 140);
    });

    testWidgets('a swap that failed and is made after he left and came back '
        'holds nothing up', (tester) async {
      final app = await started(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failNextWrite = true;
      await _swapSquat(tester);
      // He picks it again, with the line that it failed out of his sight.
      workouts.hold();
      await _swapSquat(tester);
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      workouts.release();
      await tester.pumpAndSettle();

      expect((await _first(tester, app)).movementId, 'Goblet Squat');
      expect(_notMade(0), findsNothing);
      await _finishAnyway(tester);
      expect((await _first(tester, app)).movementId, 'Goblet Squat');
    });

    test(
      'a second swap cannot make two possible originals indistinguishable',
      () async {
        final library = loadBundledWorkoutLibrary();
        final day = library.days.firstWhere((d) => d.day == 90);
        final workouts = MemoryWorkoutRepository(MemoryDayRepository());
        final session = await workouts.seedSession(
          NewSession(
            id: 'd90',
            ownerId: 'local-test',
            program: WorkoutLibrary.program,
            planDay: day.day,
            planWeek: day.week,
            title: day.title,
            sessionType: day.sessionType,
            minutes: day.minutes,
            startedAt: liftingEvening,
            seen: nothingSeen,
            finishEventId: eid('d90-finish'),
            exercises: [
              for (final (i, e) in day.exercises.indexed)
                exercise(
                  'e$i',
                  position: i,
                  movementId: e.movementId == 'Pull-Up'
                      ? 'Inverted Row'
                      : e.movementId,
                  prescription: e.prescription,
                ),
            ],
          ),
        );
        final row = session.exercises.firstWhere(
          (e) => e.movementId == 'Barbell Row',
        );
        final other = session.exercises.firstWhere(
          (e) => e.movementId == 'Inverted Row',
        );
        expect(plannedLiftOf(library, session, other), 'Pull-Up');
        final blocked = notOffered(library, session, row);
        expect(blocked, contains('Dumbbell Row'));
        expect(blocked, isNot(contains('Chest-Supported Row')));
      },
    );

    test(
      'on day 57 Triceps Kickback has Dips among its alternates: with the '
      'plan\'s Dips swapped out, Dips is still kept for its own place',
      () async {
        final library = loadBundledWorkoutLibrary();
        final planned = library.days.firstWhere((w) => w.day == 57).exercises;
        expect(
          planned.map((e) => e.movementId),
          containsAll(<String>['Dips', 'Triceps Kickback']),
        );
        final workouts = MemoryWorkoutRepository(MemoryDayRepository());
        final session = await workouts.seedSession(
          NewSession(
            id: 'd57',
            ownerId: 'local-test',
            program: WorkoutLibrary.program,
            planDay: 57,
            planWeek: 9,
            title: 'Day 57',
            sessionType: 'Core',
            minutes: 45,
            startedAt: liftingEvening,
            seen: nothingSeen,
            finishEventId: eid('d57-finish'),
            exercises: <SessionExercise>[
              for (final (i, e) in planned.indexed)
                exercise(
                  'e$i',
                  position: i,
                  movementId: e.movementId == 'Dips' ? 'Push-Up' : e.movementId,
                  prescription: e.prescription,
                ),
            ],
          ),
        );
        Iterable<String> offered(Set<String> without) => <String>[
          for (final group in alternatesFor(
            library,
            'Triceps Kickback',
            WorkoutPlan.defaultEquipment,
            without: without,
          ))
            for (final lift in group.lifts) lift.movementId,
        ];
        expect(offered(session.movementIds.toSet()), contains('Dips'));
        expect(offered(notOffered(library, session)), isNot(contains('Dips')));
      },
    );

    testWidgets('the list on the page leaves out a lift of the day he swapped '
        'out: day 57, Dips out, then the list for Triceps Kickback', (
      tester,
    ) async {
      final library = loadBundledWorkoutLibrary();
      final day = library.days.firstWhere((w) => w.day == 57);
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await tester.runAsync(
        () => app.store.workouts.seedSession(
          NewSession(
            id: 'd57',
            ownerId: app.ownerId,
            program: WorkoutLibrary.program,
            planDay: 57,
            planWeek: 9,
            title: 'Day 57',
            sessionType: 'Core',
            minutes: 45,
            startedAt: liftingEvening,
            seen: nothingSeen,
            finishEventId: eid('d57-finish'),
            exercises: <SessionExercise>[
              for (final (i, e)
                  in day.exercises
                      .where(
                        (e) =>
                            e.movementId == 'Dips' ||
                            e.movementId == 'Triceps Kickback',
                      )
                      .indexed)
                exercise(
                  'e$i',
                  position: i,
                  movementId: e.movementId,
                  name: library.nameFor(
                    e.movementId,
                    WorkoutPlan.defaultEquipment,
                  ),
                  weightMode: library.weightModeOf(
                    e.movementId,
                    WorkoutPlan.defaultEquipment,
                  ),
                  prescription: e.prescription,
                ),
            ],
          ),
        ),
      );
      await openTodaysWorkout(tester);
      Future<List<String>> offeredFor(String lift) async {
        final session = (await app.savedSession(tester, _monday))!;
        final place = session.exercises.indexWhere((e) => e.movementId == lift);
        await _tapOnPage(tester, _alt(place));
        return <String>[
          for (final b in tester.widgetList<FsButton>(
            find.byWidgetPredicate(
              (Widget w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'fs-swap-option-',
                  ),
              skipOffstage: false,
            ),
          ))
            b.label,
        ];
      }

      // Dips out, for the first lift its own list has.
      expect(await offeredFor('Dips'), isNotEmpty);
      await tester.ensureVisible(_option(0, 0));
      await tester.tap(_option(0, 0));
      await tester.pumpAndSettle();
      final now = (await app.savedSession(tester, _monday))!;
      expect(now.movementIds, isNot(contains('Dips')));

      // The seed has Dips in the kickback's list; the page leaves it out,
      // and the rest of that list is there.
      final offered = await offeredFor('Triceps Kickback');
      expect(offered, isNotEmpty);
      expect(offered.where((name) => name.contains('Dip')), isEmpty);
    });

    testWidgets('a swap that could not be stored opens the boxes again', (
      tester,
    ) async {
      final app = await started(tester);
      (app.store.workouts as TestWorkoutRepository).failNextWrite = true;
      await _swapSquat(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      final first = await _first(tester, app);
      expect(first.movementId, 'Back Squat');
      expect(first.sets.first.reps, 5);
      await typeNumber(tester, weightField(0, 0), '135');

      // Whatever he enters or empties, the pick is his to answer.
      await typeNumber(tester, repsField(0, 0), '');
      await typeNumber(tester, weightField(0, 0), '');
      expect((await _first(tester, app)).canSwap, isTrue);
      await showOnWorkoutPage(tester, _notMade(0));
      expect(_notMade(0), findsOneWidget);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(_finishWithKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_finishAnywayKey));
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      final finished = await _first(tester, app);
      expect(finished.movementId, 'Back Squat');
      expect(finished.sets.first.reps, 5);
      expect(finished.sets.first.weightLb, 135);
    });

    testWidgets('a changed equipment setup cannot change a started workout', (
      tester,
    ) async {
      final app = await started(tester);
      final before = await _first(tester, app);
      final store = app.store.workouts;
      final plan = (await store.readPlan(app.ownerId))!;
      await store.savePlan(
        app.ownerId,
        plan.copyWith(equipment: 'Bodyweight Only'),
      );
      await tester.pumpAndSettle();
      await _tapOnPage(tester, _alt(0));
      expect(
        find.byKey(const ValueKey<String>('fs-swap-unavailable')),
        findsOneWidget,
      );
      await tester.tap(_keep);
      await tester.pumpAndSettle();
      final after = await _first(tester, app);
      expect((after.name, after.weightMode), (before.name, before.weightMode));
      expect(repsField(0, 0), findsOneWidget);
    });

    testWidgets('if the plan cannot be read the list says so, and nothing '
        'else goes wrong', (tester) async {
      final app = await started(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      );
      (app.store.workouts as TestWorkoutRepository).failPlanReads = true;
      container.invalidate(storedPlanProvider);
      await tester.pumpAndSettle();
      await _tapOnPage(tester, _alt(0));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('fs-swap-unavailable')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(_keep);
      await tester.pumpAndSettle();
      expect((await _first(tester, app)).movementId, 'Back Squat');
    });

    testWidgets('the plan is not changed: next week it brings its own lift', (
      tester,
    ) async {
      final app = await started(tester);
      await _swapSquat(tester);

      app.clock.time = liftingEvening.add(const Duration(days: 7));
      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);
      expect(find.text('Barbell Back Squat'), findsOneWidget);
      await startWorkout(tester);
      final next = (await app.savedSession(
        tester,
        const LocalDate(2026, 11, 16),
      ))!;
      expect(next.exercises.first.movementId, 'Back Squat');
      // This week's workout still holds what he did.
      expect((await _first(tester, app)).movementId, 'Goblet Squat');
    });

    testWidgets('if the swap cannot be stored, the page says so and the lift '
        'stays', (tester) async {
      final app = await started(tester);
      (app.store.workouts as TestWorkoutRepository).failNextWrite = true;
      await _swapSquat(tester);
      await showOnWorkoutPage(tester, _notMade(0));
      expect(_notMade(0), findsOneWidget);
      expect((await _first(tester, app)).movementId, 'Back Squat');
    });

    testWidgets('no "Alt" before the workout is started, or once it is '
        'finished', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      expect(find.text('ALT', skipOffstage: false), findsNothing);
      await startWorkout(tester);
      await tester.runAsync(() async {
        final session = await app.store.workouts.readSession(
          app.ownerId,
          _monday,
        );
        await app.store.workouts.finishSession(session!.id, liftingEvening);
      });
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      expect(_alt(0), findsNothing);
    });

    testWidgets('"Alt" stands to the right of "Add set", which is where it '
        'was, and nothing under them moves when it goes', (tester) async {
      await started(tester);
      await showOnWorkoutPage(tester, _alt(0));
      final add = tester.getRect(addSetButton(0));
      final alt = tester.getRect(_alt(0));
      expect(alt.top, add.top);
      expect(alt.left, greaterThan(add.right));
      final rest = find.byKey(const ValueKey<String>('fs-rest-go-0'));
      double below() =>
          tester.getRect(rest).top - tester.getRect(addSetButton(0)).top;
      final apart = below();
      await typeNumber(tester, repsField(0, 0), '5');
      await showOnWorkoutPage(tester, addSetButton(0));
      expect(_alt(0), findsNothing);
      expect(below(), apart);
    });

    testWidgets('a screen reader hears which lift each button is for', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await started(tester);
      await showOnWorkoutPage(tester, _alt(0));
      expect(
        find.bySemanticsLabel('Alternates for Barbell Back Squat'),
        findsOneWidget,
      );
      await tester.tap(_alt(0));
      await tester.pumpAndSettle();
      final options = _options(tester);
      expect(options.length, greaterThan(3));
      for (final option in options) {
        final node = find.byWidget(option);
        await tester.ensureVisible(node);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(node),
          isSemantics(
            label: 'Do ${option.label} in place of Barbell Back Squat',
            hasTapAction: true,
          ),
        );
      }
      semantics.dispose();
    });

    testWidgets('on the smallest iPhone at its largest text the list scrolls '
        'to every button and nothing overflows', (tester) async {
      final app = await pumpApp(
        tester,
        clock: TestClock(liftingEvening),
        size: const Size(375, 667),
        textScale: 3.12,
      );
      await openTodaysWorkout(tester);
      await tester.scrollUntilVisible(
        startWorkoutButton,
        100,
        scrollable: workoutScrollable,
      );
      await startWorkout(tester);
      await tester.scrollUntilVisible(
        _alt(0),
        100,
        scrollable: workoutScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(_alt(0));
      await tester.pumpAndSettle();
      await tester.ensureVisible(_keep);
      await tester.pumpAndSettle();
      expect(tester.getRect(_keep).bottom, lessThanOrEqualTo(667));
      expect(_keep.hitTestable(), findsOneWidget);
      for (final option in _options(tester)) {
        await tester.ensureVisible(find.byWidget(option));
        await tester.pumpAndSettle();
        expect(find.byWidget(option).hitTestable(), findsOneWidget);
      }
      await tester.ensureVisible(_option(0, 1));
      await tester.pumpAndSettle();
      await tester.tap(_option(0, 1));
      await tester.pumpAndSettle();
      expect((await _first(tester, app)).movementId, 'Sumo Squat');
      expect(tester.takeException(), isNull);
    });
  });
}
