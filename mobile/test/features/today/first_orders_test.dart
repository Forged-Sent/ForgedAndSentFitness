import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/first_orders.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart'
    show canTrainTodayProvider, storedPlanProvider;

import '../../support/fs_test_support.dart';

final Finder _card = find.byKey(
  const ValueKey<String>('fs-first-orders'),
  skipOffstage: false,
);
final Finder _close = find.byKey(
  const ValueKey<String>('fs-first-orders-close'),
);

Finder _step(FirstOrder order) => find.byKey(
  ValueKey<String>('fs-first-order-${order.name}'),
  skipOffstage: false,
);

bool _checked(WidgetTester tester, FirstOrder order) =>
    tester.widget<FsBoxRow>(_step(order)).checked;

void main() {
  setUpAll(loadAppFonts);

  group('the rule', () {
    List<(FirstOrder, bool)> steps({
      bool gone = false,
      bool devotional = false,
      bool workout = false,
      bool today = true,
    }) => <(FirstOrder, bool)>[
      for (final step in firstStepsFor(
        gone: gone,
        devotionalDone: devotional,
        workoutDone: workout,
        workoutToday: today,
      ))
        (step.order, step.done),
    ];

    test(
      'both steps on a day he could train, each with whether it is done',
      () {
        expect(steps(), <(FirstOrder, bool)>[
          (FirstOrder.devotional, false),
          (FirstOrder.workout, false),
        ]);
        expect(steps(devotional: true), <(FirstOrder, bool)>[
          (FirstOrder.devotional, true),
          (FirstOrder.workout, false),
        ]);
        expect(steps(workout: true), <(FirstOrder, bool)>[
          (FirstOrder.devotional, false),
          (FirstOrder.workout, true),
        ]);
      },
    );

    test('no workout step on a day he could not start one', () {
      expect(steps(today: false), <(FirstOrder, bool)>[
        (FirstOrder.devotional, false),
      ]);
      // Also not as one he has done.
      expect(steps(today: false, workout: true), <(FirstOrder, bool)>[
        (FirstOrder.devotional, false),
      ]);
    });

    test('nothing once they are gone', () {
      expect(steps(gone: true), isEmpty);
    });
  });

  group('on Today (built on choice A of the open record '
      '2026-12-06-today-first-orders)', () {
    /// A new man opens the app at [time].
    Future<AppHarness> newMan(
      WidgetTester tester,
      DateTime time, {
      SettingsRepository? settings,
      Size size = phone,
      double textScale = 1,
    }) => pumpApp(
      tester,
      store: testStore(settings: settings ?? MemorySettingsRepository()),
      clock: TestClock(time),
      size: size,
      textScale: textScale,
    );

    Future<void> record(
      WidgetTester tester,
      AppHarness app,
      String id,
      String item,
      DateTime at,
    ) async {
      await tester.runAsync(
        () => app.store.days.record(
          CompletionEvent.complete(
            id: id,
            ownerId: app.ownerId,
            item: item,
            tappedAt: at,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a new man on a lifting day sees both steps above his boxes, '
        'and each opens its place', (tester) async {
      await newMan(tester, liftingEvening);
      expect(_card, findsOneWidget);
      expect(_checked(tester, FirstOrder.devotional), isFalse);
      expect(_checked(tester, FirstOrder.workout), isFalse);
      expect(
        tester.getBottomLeft(_card).dy,
        lessThan(tester.getTopLeft(find.text('Today’s boxes')).dy),
      );
      // The ring counts his boxes, not these.
      expect(find.text('0/7'), findsOneWidget);

      await tapVisible(tester, _step(FirstOrder.devotional));
      expect(find.byType(DevotionalPage), findsOneWidget);
      await systemBack(tester);
      await tapVisible(tester, _step(FirstOrder.workout));
      expect(find.byType(TrainPage), findsOneWidget);
    });

    testWidgets('looking at the list makes him no plan', (tester) async {
      final app = await newMan(tester, liftingEvening);
      expect(_step(FirstOrder.workout), findsOneWidget);
      final plan = await tester.runAsync(
        () => app.store.workouts.watchPlan(app.ownerId).first,
      );
      expect(plan, isNull);
    });

    testWidgets('a step checks itself when it is done, and the list goes when '
        'both are, for good', (tester) async {
      final app = await newMan(tester, liftingEvening);
      await completeDevotional(tester);
      await scrollTodayToTop(tester);
      expect(_checked(tester, FirstOrder.devotional), isTrue);
      expect(_checked(tester, FirstOrder.workout), isFalse);

      await record(tester, app, 'w', DayItems.workout, liftingEvening);
      expect(_card, findsNothing);

      app.clock.time = liftingEvening.add(const Duration(days: 2));
      await relaunchApp(tester, app);
      expect(_card, findsNothing);
    });

    testWidgets('on a day with no workout the workout step is left out, and '
        'no reason is given', (tester) async {
      // A Sunday with no plan yet: the one Train would give him starts on
      // Monday.
      final app = await newMan(tester, DateTime(2026, 11, 15, 9));
      expect(_step(FirstOrder.devotional), findsOneWidget);
      expect(_step(FirstOrder.workout), findsNothing);
      // The next Sunday, the rest day of the plan he has by then.
      await tester.runAsync(
        () => app.store.workouts.ensurePlan(
          app.ownerId,
          () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 16)),
        ),
      );
      app.clock.time = DateTime(2026, 11, 18, 9);
      await backgroundAndResume(tester);
      expect(_step(FirstOrder.workout), findsOneWidget);
      app.clock.time = DateTime(2026, 11, 22, 9);
      await backgroundAndResume(tester);
      expect(_step(FirstOrder.devotional), findsOneWidget);
      expect(_step(FirstOrder.workout), findsNothing);
    });

    testWidgets('on such a day the devotional alone is the list: once read it '
        'goes, and does not come back on a lifting day', (tester) async {
      final app = await newMan(tester, DateTime(2026, 11, 15, 9));
      await completeDevotional(tester);
      expect(_card, findsNothing);
      app.clock.time = DateTime(2026, 11, 16, 9);
      await backgroundAndResume(tester);
      expect(_card, findsNothing);
    });

    testWidgets('he can close it, and it stays closed after the app is '
        'opened again', (tester) async {
      final app = await newMan(tester, liftingEvening);
      await tapVisible(tester, _close);
      expect(_card, findsNothing);
      await relaunchApp(tester, app);
      expect(_card, findsNothing);
    });

    testWidgets('if closing it cannot be stored, it stays and says so', (
      tester,
    ) async {
      final settings = _FullDisk();
      await newMan(tester, liftingEvening, settings: settings);
      await tapVisible(tester, _close);
      final failed = find.byKey(
        const ValueKey<String>('fs-first-orders-failed'),
      );
      expect(_card, findsOneWidget);
      expect(failed, findsOneWidget);

      settings.full = false;
      await tapVisible(tester, _close);
      expect(_card, findsNothing);
    });

    testWidgets('nor does a man who has a plan and nothing done yet', (
      tester,
    ) async {
      final store = testStore(settings: MemorySettingsRepository());
      await tester.runAsync(
        () => store.workouts.ensurePlan(
          store.ownerId,
          () => WorkoutPlan.startingFor(const LocalDate(2026, 11, 2)),
        ),
      );
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      expect(_card, findsNothing);
    });

    testWidgets('a man who read for weeks before the list existed is not new: '
        'he never sees it, though he has never trained', (tester) async {
      final store = testStore(settings: MemorySettingsRepository());
      await tester.runAsync(
        () => store.days.record(
          CompletionEvent.complete(
            id: 'long-ago',
            ownerId: store.ownerId,
            item: DayItems.devotional,
            tappedAt: DateTime(2026, 10, 4, 9),
          ),
        ),
      );
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      expect(_card, findsNothing);
    });

    testWidgets(
      'a new man still has it the next day, with what he did checked',
      (tester) async {
        final app = await newMan(tester, liftingEvening);
        await completeDevotional(tester);
        app.clock.time = liftingEvening.add(const Duration(days: 2));
        await relaunchApp(tester, app);
        expect(_checked(tester, FirstOrder.devotional), isTrue);
        expect(_checked(tester, FirstOrder.workout), isFalse);
      },
    );

    testWidgets(
      'if it cannot be put away by itself, it stays, all checked, and '
      'goes when Today is read again',
      (tester) async {
        final settings = _FullDisk();
        final app = await newMan(
          tester,
          DateTime(2026, 11, 15, 9),
          settings: settings,
        );
        await completeDevotional(tester);
        expect(_card, findsOneWidget);
        expect(_checked(tester, FirstOrder.devotional), isTrue);

        // Monday, with room on the disk again: a day the workout step would
        // be back for, had he not done the list.
        settings.full = false;
        app.clock.time = DateTime(2026, 11, 16, 9);
        await backgroundAndResume(tester);
        expect(_card, findsNothing);
        expect(
          await tester.runAsync(() => settings.watchFirstOrdersGone().first),
          isTrue,
        );
      },
    );

    testWidgets('Today does not wait for the program to be read: the boxes and '
        'the reading step are there, and the workout step comes after', (
      tester,
    ) async {
      final program = Completer<WorkoutLibrary>();
      await pumpApp(
        tester,
        store: testStore(settings: MemorySettingsRepository()),
        clock: TestClock(liftingEvening),
        program: () => program.future,
      );
      expect(find.byType(FsProgressRing), findsOneWidget);
      expect(_step(FirstOrder.devotional), findsOneWidget);
      expect(_step(FirstOrder.workout), findsNothing);

      program.complete(loadBundledWorkoutLibrary());
      await tester.pumpAndSettle();
      expect(_step(FirstOrder.workout), findsOneWidget);
    });

    testWidgets('while the plan cannot be read the list is not put away', (
      tester,
    ) async {
      final app = await newMan(tester, liftingEvening);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failPlanReads = true;
      ProviderScope.containerOf(tester.element(find.byType(TodayPage)))
        ..invalidate(storedPlanProvider)
        ..invalidate(canTrainTodayProvider);
      await record(tester, app, 'amen', DayItems.devotional, liftingEvening);
      expect(_step(FirstOrder.workout), findsNothing);
      expect(
        await tester.runAsync(
          () => app.store.settings.watchFirstOrdersGone().first,
        ),
        isFalse,
      );

      workouts.failPlanReads = false;
      await relaunchApp(tester, app);
      expect(_step(FirstOrder.workout), findsOneWidget);
    });

    testWidgets('a man who has read and trained before never sees it', (
      tester,
    ) async {
      final store = testStore(settings: MemorySettingsRepository());
      await tester.runAsync(() async {
        for (final item in <String>[DayItems.devotional, DayItems.workout]) {
          await store.days.record(
            CompletionEvent.complete(
              id: item,
              ownerId: store.ownerId,
              item: item,
              tappedAt: DateTime(2026, 11, 4, 9),
            ),
          );
        }
      });
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      expect(_card, findsNothing);
    });

    testWidgets('a screen reader hears what each step and the button do', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await newMan(tester, liftingEvening);
      expect(
        find.bySemanticsLabel(RegExp('Read today’s devotional')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Log your first workout')),
        findsOneWidget,
      );
      await tester.ensureVisible(_close);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_close),
        isSemantics(label: 'Close first orders', isButton: true),
      );
      semantics.dispose();
    });

    testWidgets('it fits the smallest iPhone at its largest text', (
      tester,
    ) async {
      await newMan(
        tester,
        liftingEvening,
        size: const Size(375, 667),
        textScale: 3.12,
      );
      await tester.scrollUntilVisible(_close, 200, scrollable: todayScrollable);
      expect(tester.takeException(), isNull);
      await tapVisible(tester, _close);
      expect(_card, findsNothing);
    });
  });
}

/// Settings on a full disk: the first orders cannot be put away.
class _FullDisk extends MemorySettingsRepository {
  bool full = true;

  @override
  Future<void> markFirstOrdersGone() {
    if (full) throw StateError('The test refused this save.');
    return super.markFirstOrdersGone();
  }
}
