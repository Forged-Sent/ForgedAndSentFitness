import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart' show todayDateProvider;
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/first_orders.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/week_order.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart'
    show canTrainTodayProvider, storedPlanProvider;

import '../../support/event_ids.dart';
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

class _SummaryStore extends TestWorkoutRepository {
  _SummaryStore(super.days, {this.summary, this.ready});

  final WorkoutSummary? summary;
  final Completer<void>? ready;

  @override
  Stream<List<WorkoutSummary>> watchSummariesBefore(
    String ownerId,
    LocalDate day,
  ) async* {
    await ready?.future;
    yield [if (summary case final finished?) finished];
  }
}

enum _TrainingRead { plan, weekOrder, session }

class _TrainingReadStore extends TestWorkoutRepository {
  _TrainingReadStore(super.days, this.source);

  final _TrainingRead source;
  final owners = <String>[];
  bool fail = true;

  Stream<T> _read<T>(
    _TrainingRead reading,
    String ownerId,
    Stream<T> Function() read,
  ) {
    if (source != reading) return read();
    owners.add(ownerId);
    return fail
        ? Stream<T>.error(StateError('Temporary read failure'))
        : read();
  }

  @override
  Stream<WorkoutPlan?> watchPlan(String ownerId) =>
      _read(_TrainingRead.plan, ownerId, () => super.watchPlan(ownerId));

  @override
  Stream<WeekOrder?> watchWeekOrder(String ownerId, LocalDate monday) => _read(
    _TrainingRead.weekOrder,
    ownerId,
    () => super.watchWeekOrder(ownerId, monday),
  );

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) => _read(
    _TrainingRead.session,
    ownerId,
    () => super.watchSession(ownerId, day),
  );
}

({LocalStore store, _TrainingReadStore workouts}) _withTrainingRead(
  String owner,
  _TrainingRead source,
) {
  final base = testStore(
    settings: MemorySettingsRepository(firstOrdersGone: false),
  );
  final workouts = _TrainingReadStore(base.days, source);
  return (
    store: LocalStore(
      ownerId: owner,
      days: base.days,
      journal: base.journal,
      settings: base.settings,
      workouts: workouts,
      close: base.close,
    ),
    workouts: workouts,
  );
}

LocalStore _withSummaries(
  String owner, {
  WorkoutSummary? summary,
  Completer<void>? ready,
}) {
  final base = testStore(
    settings: MemorySettingsRepository(firstOrdersGone: false),
  );
  return LocalStore(
    ownerId: owner,
    days: base.days,
    journal: base.journal,
    settings: base.settings,
    workouts: _SummaryStore(base.days, summary: summary, ready: ready),
    close: base.close,
  );
}

void main() {
  setUpAll(loadAppFonts);

  for (final source in _TrainingRead.values) {
    testWidgets(
      'an open First orders retries a failed ${source.name} read on return',
      (tester) async {
        final (:store, :workouts) = _withTrainingRead('local-test', source);
        await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
        expect(_checked(tester, FirstOrder.devotional), isFalse);
        expect(_step(FirstOrder.workout), findsNothing);
        expect(workouts.owners, isNotEmpty);

        final failedReads = workouts.owners.length;
        await tester.pump();
        await tester.pump();
        expect(workouts.owners, hasLength(failedReads));

        await openTab(tester, 'Walk');
        workouts.fail = false;
        await openTab(tester, 'Today');
        expect(_checked(tester, FirstOrder.workout), isFalse);
        expect(workouts.owners.length, greaterThan(failedReads));
        expect(workouts.owners.toSet(), {store.ownerId});
        expect(
          await tester.runAsync(
            () => store.settings.watchFirstOrdersGone().first,
          ),
          isFalse,
        );

        // He still has no plan. Its default training day is a settled answer.
        final recoveredReads = workouts.owners.length;
        await openTab(tester, 'Walk');
        await openTab(tester, 'Today');
        expect(workouts.owners, hasLength(recoveredReads));
        expect(_checked(tester, FirstOrder.workout), isFalse);
      },
    );
  }

  testWidgets('a failed training read does not follow a store switch', (
    tester,
  ) async {
    final first = _withTrainingRead('store-a', _TrainingRead.plan);
    final second = _withTrainingRead('store-b', _TrainingRead.plan);
    second.workouts.fail = false;
    final clock = TestClock(liftingEvening);
    await pumpApp(tester, store: first.store, clock: clock);
    expect(_step(FirstOrder.workout), findsNothing);
    await openTab(tester, 'Walk');

    await pumpApp(tester, store: second.store, clock: clock);
    final firstReads = first.workouts.owners.length;
    await openTab(tester, 'Today');

    expect(_checked(tester, FirstOrder.workout), isFalse);
    expect(first.workouts.owners, hasLength(firstReads));
    expect(first.workouts.owners.toSet(), {first.store.ownerId});
    expect(second.workouts.owners, [second.store.ownerId]);
  });

  for (final sameOwner in [false, true]) {
    testWidgets(
      'retained workout history cannot close First Orders (same owner: $sameOwner)',
      (tester) async {
        final day = LocalDate.of(liftingEvening);
        final first = _withSummaries(
          'store-a',
          summary: WorkoutSummary(
            id: 'synthetic-session',
            ownerId: 'store-a',
            day: day,
            title: 'Synthetic session',
            startedAtUtc: liftingEvening.toUtc(),
            startUtcOffset: liftingEvening.timeZoneOffset,
            finishedAtUtc: liftingEvening.toUtc(),
            finishUtcOffset: liftingEvening.timeZoneOffset,
          ),
        );
        await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
        expect(_checked(tester, FirstOrder.workout), isTrue);

        final ready = Completer<void>();
        final second = _withSummaries(
          sameOwner ? 'store-a' : 'store-b',
          ready: ready,
        );
        await second.days.record(
          CompletionEvent.complete(
            id: eid('summary-B'),
            ownerId: second.ownerId,
            item: DayItems.devotional,
            tappedAt: liftingEvening,
          ),
        );
        try {
          await pumpApp(
            tester,
            store: second,
            clock: TestClock(liftingEvening),
          );
          expect(
            await tester.runAsync(
              () => second.settings.watchFirstOrdersGone().first,
            ),
            isFalse,
          );
          expect(_checked(tester, FirstOrder.devotional), isTrue);
          expect(_step(FirstOrder.workout), findsNothing);

          ready.complete();
          await tester.pumpAndSettle();
          expect(_checked(tester, FirstOrder.workout), isFalse);
          expect(
            await tester.runAsync(
              () => second.settings.watchFirstOrdersGone().first,
            ),
            isFalse,
          );
        } finally {
          if (!ready.isCompleted) ready.complete();
        }
      },
    );
  }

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

  group('on Today (choice A of the decision '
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
            id: eid(id),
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

    testWidgets('a new man who opens Train before the app has worked out that '
        'he is new keeps the list, though Train has made him a plan', (
      tester,
    ) async {
      final settings = _SlowMark()..gate = Completer<void>();
      final app = await newMan(tester, liftingEvening, settings: settings);
      expect(_card, findsNothing);
      await openTab(tester, 'Train');
      expect(
        await tester.runAsync(
          () => app.store.workouts.watchPlan(app.ownerId).first,
        ),
        isNotNull,
      );
      settings.gate!.complete();
      await tester.pumpAndSettle();
      await openTab(tester, 'Today');
      expect(_checked(tester, FirstOrder.devotional), isFalse);
      expect(_checked(tester, FirstOrder.workout), isFalse);
    });

    testWidgets('over midnight into a lifting day, while it is not known yet '
        'whether he can train, the list is not put away', (tester) async {
      final library = loadBundledWorkoutLibrary();
      final monday = Completer<WorkoutLibrary>();
      var reads = 0;
      final store = testStore(settings: MemorySettingsRepository());
      final clock = TestClock(DateTime(2026, 11, 15, 9));
      await pumpApp(
        tester,
        store: store,
        clock: clock,
        program: () => reads++ == 0 ? Future.value(library) : monday.future,
      );
      expect(_step(FirstOrder.devotional), findsOneWidget);
      expect(_step(FirstOrder.workout), findsNothing);

      // Monday, with the program still being read again: Sunday's answer,
      // no workout, must not stand for it when he says Amen.
      clock.time = DateTime(2026, 11, 16, 9);
      ProviderScope.containerOf(tester.element(find.byType(TodayPage)))
        ..invalidate(workoutLibraryProvider)
        ..read(todayDateProvider.notifier).refresh();
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => store.days.record(
          CompletionEvent.complete(
            id: eid('monday'),
            ownerId: store.ownerId,
            item: DayItems.devotional,
            tappedAt: clock.time,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(
          () => store.settings.watchFirstOrdersGone().first,
        ),
        isFalse,
      );

      monday.complete(library);
      await tester.pumpAndSettle();
      expect(_checked(tester, FirstOrder.devotional), isTrue);
      expect(_checked(tester, FirstOrder.workout), isFalse);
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
      // The mark itself, not only that both steps read as done.
      expect(
        await tester.runAsync(
          () => app.store.settings.watchFirstOrdersGone().first,
        ),
        isTrue,
      );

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
      // The heading, the one step and "Close", and not a word more.
      expect(
        tester
            .widgetList<Text>(
              find.descendant(
                of: _card,
                matching: find.byType(Text, skipOffstage: false),
                skipOffstage: false,
              ),
            )
            .map((Text text) => text.data!.toLowerCase()),
        <String>[
          'first orders',
          'stand firm',
          'read today’s devotional',
          'tap to open today’s reading',
          '›',
          'close',
        ],
      );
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
      await relaunchApp(tester, app);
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
            id: eid('long-ago'),
            ownerId: store.ownerId,
            item: DayItems.devotional,
            tappedAt: DateTime(2026, 10, 4, 9),
          ),
        ),
      );
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      expect(_card, findsNothing);
    });

    testWidgets('a new man still has it on his next lifting day: today\'s '
        'devotional is to do again, as its box is, and a workout he finished '
        'stays checked', (tester) async {
      final app = await newMan(tester, liftingEvening);
      await completeDevotional(tester);
      app.clock.time = liftingEvening.add(const Duration(days: 2));
      final again = await relaunchApp(tester, app);
      expect(_checked(tester, FirstOrder.devotional), isFalse);
      expect(_checked(tester, FirstOrder.workout), isFalse);

      await record(tester, again, 'w', DayItems.workout, app.clock.time);
      expect(_checked(tester, FirstOrder.devotional), isFalse);
      expect(_checked(tester, FirstOrder.workout), isTrue);

      await record(
        tester,
        again,
        'second-amen',
        DayItems.devotional,
        app.clock.time,
      );
      expect(_card, findsNothing);
    });

    testWidgets('a man who read on a lifting day and has not trained keeps the '
        'list on his rest day until he has read that day\'s', (tester) async {
      final app = await newMan(tester, liftingEvening);
      await completeDevotional(tester);
      app.clock.time = DateTime(2026, 11, 15, 9);
      await relaunchApp(tester, app);
      expect(_step(FirstOrder.workout), findsNothing);
      expect(_checked(tester, FirstOrder.devotional), isFalse);
      expect(
        await tester.runAsync(
          () => app.store.settings.watchFirstOrdersGone().first,
        ),
        isFalse,
      );
    });

    testWidgets('once every step is done it goes, also on a full phone, and no '
        'open step comes back while the phone stays full', (tester) async {
      final settings = _FullDisk();
      final app = await newMan(
        tester,
        DateTime(2026, 11, 15, 9),
        settings: settings,
      );
      await completeDevotional(tester);
      expect(_card, findsNothing);
      expect(
        await tester.runAsync(() => settings.watchFirstOrdersGone().first),
        isFalse,
      );

      // Monday, a day with a workout step for a man who has the list.
      app.clock.time = DateTime(2026, 11, 16, 9);
      await backgroundAndResume(tester);
      expect(_card, findsNothing);
      // Nor after the app was stopped.
      final again = await relaunchApp(tester, app);
      expect(_card, findsNothing);

      settings.full = false;
      again.clock.time = DateTime(2026, 11, 17, 9);
      await backgroundAndResume(tester);
      expect(_card, findsNothing);
      expect(
        await tester.runAsync(() => settings.watchFirstOrdersGone().first),
        isTrue,
      );
    });

    group('the app stopped after his last step was stored and before the list '
        'was put away:', () {
      /// The list is his, [events] are stored, and he opens the app at [time].
      Future<AppHarness> openedAfter(
        WidgetTester tester,
        List<CompletionEvent> events,
        DateTime time,
      ) async {
        final store = testStore(
          settings: MemorySettingsRepository(firstOrdersGone: false),
        );
        await tester.runAsync(() async {
          for (final event in events) {
            await store.days.record(event);
          }
        });
        return pumpApp(tester, store: store, clock: TestClock(time));
      }

      CompletionEvent done(String item, DateTime at, {LocalDate? day}) =>
          CompletionEvent(
            id: eid('${item[0]}-${at.day}-${at.hour}'),
            ownerId: 'local-test',
            day: day ?? LocalDate.of(at),
            item: item,
            done: true,
            tappedAtUtc: at.toUtc(),
            utcOffset: at.timeZoneOffset,
          );

      Future<bool?> gone(WidgetTester tester, AppHarness app) =>
          tester.runAsync<bool?>(
            () => app.store.settings.watchFirstOrdersGone().first,
          );

      final monday = DateTime(2026, 11, 16, 9);
      final wednesday = DateTime(2026, 11, 18, 9);

      testWidgets('both steps done on a lifting day, it does not come back on '
          'the next', (tester) async {
        final app = await openedAfter(tester, <CompletionEvent>[
          done(DayItems.devotional, monday),
          done(DayItems.workout, monday.add(const Duration(hours: 9))),
        ], wednesday);
        expect(_card, findsNothing);
        expect(await gone(tester, app), isTrue);
      });

      testWidgets('the reading done on a day with no workout, it does not come '
          'back on a lifting day', (tester) async {
        final app = await openedAfter(tester, <CompletionEvent>[
          done(DayItems.devotional, DateTime(2026, 11, 15, 9)),
        ], monday);
        expect(_card, findsNothing);
        expect(await gone(tester, app), isTrue);
      });

      testWidgets('but a workout begun that day and finished on a later one '
          'was not done on that day: the list still stands', (tester) async {
        final app = await openedAfter(tester, <CompletionEvent>[
          done(DayItems.devotional, monday),
          done(DayItems.workout, wednesday, day: LocalDate.of(monday)),
        ], wednesday.add(const Duration(hours: 1)));
        expect(_checked(tester, FirstOrder.devotional), isFalse);
        expect(_checked(tester, FirstOrder.workout), isTrue);
        expect(await gone(tester, app), isFalse);
      });
    });

    testWidgets('if the first read of the mark fails, he has the list when he '
        'is back on Today, though Train has made him a plan since', (
      tester,
    ) async {
      final settings = _Unreadable();
      final app = await newMan(tester, liftingEvening, settings: settings);
      expect(_card, findsNothing);
      await openTab(tester, 'Train');
      expect(
        await tester.runAsync(
          () => app.store.workouts.watchPlan(app.ownerId).first,
        ),
        isNotNull,
      );
      settings.unreadable = false;
      await openTab(tester, 'Today');
      expect(_checked(tester, FirstOrder.devotional), isFalse);
      expect(_checked(tester, FirstOrder.workout), isFalse);
      expect(
        await tester.runAsync(() => settings.watchFirstOrdersGone().first),
        isFalse,
      );
    });

    testWidgets('if it cannot be kept that he is new, he has the list all the '
        'same, and it is kept when he is back on Today', (tester) async {
      final settings = _FullDisk()..openToo = true;
      await newMan(tester, liftingEvening, settings: settings);
      expect(_step(FirstOrder.workout), findsOneWidget);
      settings.full = false;
      await openTab(tester, 'Train');
      await openTab(tester, 'Today');
      expect(_step(FirstOrder.workout), findsOneWidget);
      expect(
        await tester.runAsync(() => settings.watchFirstOrdersGone().first),
        isFalse,
      );
    });

    for (final (who, start, has) in <(String, LocalDate?, bool)>[
      ('a new man', null, true),
      ('a man with a plan from before', const LocalDate(2026, 11, 2), false),
    ]) {
      testWidgets('if his plan cannot be read at first, $who '
          '${has ? 'has' : 'does not have'} the list once it can', (
        tester,
      ) async {
        final store = testStore(settings: MemorySettingsRepository());
        final workouts = store.workouts as TestWorkoutRepository;
        if (start != null) {
          await tester.runAsync(
            () => workouts.ensurePlan(
              store.ownerId,
              () => WorkoutPlan.startingFor(start),
            ),
          );
        }
        workouts.failPlanReads = true;
        await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
        expect(_card, findsNothing);
        workouts.failPlanReads = false;
        await openTab(tester, 'Train');
        await openTab(tester, 'Today');
        expect(_card, has ? findsOneWidget : findsNothing);
      });
    }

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
              id: eid(item),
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
      await semanticsTap(tester, _step(FirstOrder.devotional));
      expect(find.byType(DevotionalPage), findsOneWidget);
      await systemBack(tester);
      await semanticsTap(tester, _step(FirstOrder.workout));
      expect(find.byType(TrainPage), findsOneWidget);
      await openTab(tester, 'Today');
      await tester.ensureVisible(_close);
      await tester.pumpAndSettle();
      await semanticsTap(tester, _close);
      expect(_card, findsNothing);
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

/// Settings whose mark of the first orders is read only once [gate] opens.
class _SlowMark extends MemorySettingsRepository {
  Completer<void>? gate;

  @override
  Stream<bool?> watchFirstOrdersGone() => Stream<void>.fromFuture(
    gate?.future ?? Future<void>.value(),
  ).asyncExpand((_) => super.watchFirstOrdersGone());
}

/// Settings on a full disk: the first orders cannot be put away.
class _FullDisk extends MemorySettingsRepository {
  bool full = true;

  /// Whether that he has them cannot be kept either.
  bool openToo = false;

  @override
  Future<void> markFirstOrdersOpen() {
    if (full && openToo) throw StateError('The test refused this save.');
    return super.markFirstOrdersOpen();
  }

  @override
  Future<void> markFirstOrdersGone() {
    if (full) throw StateError('The test refused this save.');
    return super.markFirstOrdersGone();
  }
}

/// Settings whose mark of the first orders cannot be read, while
/// [unreadable].
class _Unreadable extends MemorySettingsRepository {
  bool unreadable = true;

  @override
  Stream<bool?> watchFirstOrdersGone() => unreadable
      ? Stream<bool?>.error(StateError('The test refused this read.'))
      : super.watchFirstOrdersGone();
}
