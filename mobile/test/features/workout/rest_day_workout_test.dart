import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_card.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/design/fs_tokens.dart';
import 'package:forged_and_sent/src/features/journal/data/memory_journal_repository.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/data/memory_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';

/// The rest-day workout: record `2026-12-05-rest-day-activity`, choice A,
/// decided by the maintainer on 2026-12-12. On the optional fourth day
/// while it is off he can still start that day's workout, in a quiet way,
/// and finishing it does not check the Workout box, which stays "Rest day".
///
/// The default plan from Monday, November 9: lifting on Monday, Wednesday
/// and Friday, the optional fourth day (Saturday) off, rest on Sunday.

const LocalDate _monday = LocalDate(2026, 11, 9);
const LocalDate _saturday = LocalDate(2026, 11, 14);
const String _optionalTitle = 'Optional: Full Body Volume: Goblet Squat';

/// The small button under the line on Train's first card.
final Finder _optionalButton = find.byKey(
  const ValueKey<String>('fs-train-optional-workout'),
);

/// The line on the workout page of the day, above its small start button.
final Finder _restDayNotice = find.byKey(
  const ValueKey<String>('fs-workout-rest-day'),
);

final Finder _trainStatus = find.byKey(
  const ValueKey<String>('fs-train-status'),
);

String _status(WidgetTester tester) =>
    tester.widget<FsLabelCaps>(_trainStatus).text;

FsChevronRow _weekRow(WidgetTester tester, LocalDate day) => tester
    .widget<FsChevronRow>(find.byKey(ValueKey<String>('fs-week-${day.iso}')));

FsProgressRing _ring(WidgetTester tester) =>
    tester.widget<FsProgressRing>(find.byType(FsProgressRing));

/// Starts the app at [time] on a store that already holds the default plan
/// from Monday, November 9, as it would once he had opened Train that week.
Future<AppHarness> _pumpOn(WidgetTester tester, DateTime time) async {
  final store = testStore();
  await tester.runAsync(
    () => store.workouts.ensurePlan(
      store.ownerId,
      () => WorkoutPlan.startingFor(_monday),
    ),
  );
  return pumpApp(tester, store: store, clock: TestClock(time));
}

/// Taps Finish workout and, if sets are blank, "Finish anyway".
Future<void> _finish(WidgetTester tester) async {
  await showOnWorkoutPage(tester, finishWorkoutButton);
  await tester.tap(finishWorkoutButton);
  await tester.pumpAndSettle();
  final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
  if (anyway.evaluate().isNotEmpty) {
    await tester.tap(anyway);
    await tester.pumpAndSettle();
  }
}

/// Checks that Today's Workout box reads "Rest day", is not checked and
/// is not counted: six boxes, none done.
Future<void> _expectRestDayBox(WidgetTester tester) async {
  await openTab(tester, 'Today');
  await scrollTodayToTop(tester);
  expect(_ring(tester).total, 6);
  expect(_ring(tester).done, 0);
  await showBox(tester, 't_workout');
  final row = tester.widget<FsBoxRow>(box('t_workout'));
  expect(row.subtitle, 'Rest day');
  expect(row.checked, isFalse);
  expect(row.onTap, isNull);
}

/// A store whose plan can be read until the test says it is lost. It
/// counts the single reads of the plan.
class _PlanLost extends MemoryWorkoutRepository {
  _PlanLost(super.days);

  bool lost = false;
  int planReads = 0;

  @override
  Stream<WorkoutPlan?> watchPlan(String ownerId) => lost
      ? Stream<WorkoutPlan?>.error(StateError('The plan cannot be read.'))
      : super.watchPlan(ownerId);

  @override
  Future<WorkoutPlan?> readPlan(String ownerId) {
    planReads++;
    return lost
        ? Future<WorkoutPlan?>.error(StateError('The plan cannot be read.'))
        : super.readPlan(ownerId);
  }

  @override
  Future<WorkoutPlan> ensurePlan(
    String ownerId,
    WorkoutPlan Function() create,
  ) => lost
      ? Future<WorkoutPlan>.error(StateError('The plan cannot be read.'))
      : super.ensurePlan(ownerId, create);
}

void main() {
  setUpAll(loadAppFonts);

  group('Train on the optional fourth day while it is off', () {
    testWidgets('the card still says "Rest day", and a small button under '
        'its line opens the day\'s workout', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpOn(tester, DateTime(2026, 11, 14, 9));
      await openTab(tester, 'Train');

      // The card as it was: "Rest day", its line, no session row.
      expect(_status(tester), 'Rest day');
      expect(
        find.text('Rest day. The optional 4th training day is off.'),
        findsOneWidget,
      );
      expect(trainTodayRow, findsNothing);

      // Under the line, the app's small outlined button, not the big one.
      expect(_optionalButton, findsOneWidget);
      final button = tester.widget<FsButton>(_optionalButton);
      expect(button.variant, FsButtonVariant.mini);
      expect(button.label, 'Do the optional workout');
      expect(
        tester.getSemantics(_optionalButton),
        isSemantics(
          label: 'Do the optional workout',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );

      // Saturday's row in "Your week" is as it was: it opens nothing.
      final row = _weekRow(tester, _saturday);
      expect(row.title, 'Rest day');
      expect(row.subtitle, 'Today · Optional day is off');
      expect(row.onTap, isNull);
      expect(row.dim, isTrue);
      expect(row.mark, FsRowMark.none);

      // The button opens the day's workout page.
      await tester.tap(_optionalButton);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.text('SATURDAY, NOVEMBER 14'), findsOneWidget);
      expect(find.text('WEEK 1 · DAY 6 · 45 MIN'), findsOneWidget);
      expect(find.text(_optionalTitle.toUpperCase()), findsOneWidget);
      expect(_restDayNotice, findsOneWidget);
      expect(
        find.text(
          'Rest day. This workout is optional, and it does not check the '
          'Workout box.',
        ),
        findsOneWidget,
      );
      // Its start is the small button too, with the prayer's words.
      final start = tester.widget<FsButton>(startWorkoutButton);
      expect(start.variant, FsButtonVariant.mini);
      expect(start.label, 'Pray, then train');
      // And the workout's exercises, as on any day before it is started.
      expect(
        find.byKey(const ValueKey<String>('fs-workout-row-planned-0')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the weekly rest day and a training day have no such '
        'button, and a training day\'s start is the big button', (
      tester,
    ) async {
      final app = await _pumpOn(tester, DateTime(2026, 11, 15, 9));
      await openTab(tester, 'Train');
      expect(_status(tester), 'Rest day');
      expect(find.textContaining('Sabbath.'), findsOneWidget);
      expect(_optionalButton, findsNothing);

      app.clock.time = DateTime(2026, 11, 16, 9);
      await backgroundAndResume(tester);
      expect(_status(tester), 'Ready to train');
      expect(_optionalButton, findsNothing);
      expect(trainTodayRow, findsOneWidget);
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      expect(
        tester.widget<FsButton>(startWorkoutButton).variant,
        FsButtonVariant.primary,
      );
      expect(_restDayNotice, findsNothing);
    });
  });

  testWidgets('he starts it the quiet way, through the prayer, and '
      'finishes it: Today\'s Workout box reads "Rest day", unchecked and '
      'not counted, before, during and after, and after a relaunch', (
    tester,
  ) async {
    var app = await _pumpOn(tester, DateTime(2026, 11, 14, 9));

    // Before.
    await _expectRestDayBox(tester);

    // Train, the small button, the small start, the prayer, Amen.
    await openTab(tester, 'Train');
    await tester.tap(_optionalButton);
    await tester.pumpAndSettle();
    await startWorkout(tester);

    final started = (await app.savedSession(tester, _saturday))!;
    expect(started.title, _optionalTitle);
    expect(started.sessionType, 'Optional');
    expect(started.planDay, 6);
    expect(started.finished, isFalse);
    expect(workoutClock, findsOneWidget);
    expect(_restDayNotice, findsNothing);

    // During: Train still says "Rest day", and its card leads back into
    // the workout; the small button has gone.
    await tester.tap(find.text('‹ BACK'));
    await tester.pumpAndSettle();
    expect(_status(tester), 'Rest day');
    expect(_optionalButton, findsNothing);
    var row = tester.widget<FsChevronRow>(trainTodayRow);
    expect(row.title, _optionalTitle);
    expect(row.subtitle, 'Optional · 45 min · In progress · Tap to continue');
    expect(row.mark, FsRowMark.chevron);
    await _expectRestDayBox(tester);

    // He logs a set and finishes.
    await openTab(tester, 'Train');
    await tester.tap(trainTodayRow);
    await tester.pumpAndSettle();
    await typeNumber(tester, repsField(0, 0), '8');
    await typeNumber(tester, weightField(0, 0), '35');
    await _finish(tester);
    expect(lockedSummary, findsOneWidget);
    // The line the device test looks for after its relaunch.
    expect(find.text('8 reps × 35 lb'), findsOneWidget);

    // After: finished, and the box is not checked in the store.
    final finished = (await app.savedSession(tester, _saturday))!;
    expect(finished.finished, isTrue);
    expect(
      (await app.savedDay(tester, _saturday)).isDone(DayItems.workout),
      isFalse,
    );
    expect(await app.savedEvents(tester, _saturday, DayItems.workout), isEmpty);
    expect(await app.savedDoneDays(tester), isEmpty);

    await tester.tap(find.text('‹ BACK'));
    await tester.pumpAndSettle();
    expect(_status(tester), 'Rest day');
    row = tester.widget<FsChevronRow>(trainTodayRow);
    expect(row.subtitle, 'Optional · 45 min · Finished · Tap to view');
    expect(row.mark, FsRowMark.chevron);
    expect(_weekRow(tester, _saturday).mark, FsRowMark.none);
    await _expectRestDayBox(tester);

    // After a kill and relaunch: the same.
    app = await relaunchApp(tester, app);
    await _expectRestDayBox(tester);
    await openTab(tester, 'Train');
    expect(_status(tester), 'Rest day');
    expect(
      tester.widget<FsChevronRow>(trainTodayRow).subtitle,
      'Optional · 45 min · Finished · Tap to view',
    );
    expect(
      (await app.savedDay(tester, _saturday)).isDone(DayItems.workout),
      isFalse,
    );
  });

  testWidgets('the week keeps today a rest day after the optional workout', (
    tester,
  ) async {
    final app = await _pumpOn(tester, DateTime(2026, 11, 14, 9));
    await openTab(tester, 'Train');
    final week = find.byKey(const ValueKey<String>('fs-week-2026-11-14'));
    final handle = tester.ensureSemantics();
    try {
      final restLabel = tester.getSemantics(week).label;
      expect(restLabel, contains('Rest day'));
      await tester.tap(_optionalButton);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await _finish(tester);
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();

      final todayRow = tester.widget<FsChevronRow>(week);
      expect(todayRow.title, 'Rest day');
      expect(todayRow.dim, isTrue);
      expect(todayRow.mark, FsRowMark.none);
      expect(todayRow.onTap, isNull);
      expect(tester.getSemantics(week).label, restLabel);
      expect(
        tester
            .getSemantics(week)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      expect(tester.widget<FsChevronRow>(trainTodayRow).title, _optionalTitle);
      await tapVisible(tester, trainTodayRow);
      expect(lockedSummary, findsOneWidget);

      app.clock.time = DateTime(2026, 11, 15, 9);
      await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      final pastRow = tester.widget<FsChevronRow>(week);
      expect(pastRow.title, _optionalTitle);
      expect(pastRow.mark, FsRowMark.chevron);
      expect(tester.getSemantics(week).label, contains(_optionalTitle));
      await tapVisible(tester, week);
      expect(lockedSummary, findsOneWidget);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('an earlier off day with no saved workout stays closed', (
    tester,
  ) async {
    await _pumpOn(tester, DateTime(2026, 11, 15, 9));
    await openTab(tester, 'Train');
    final row = _weekRow(tester, _saturday);
    expect(row.onTap, isNull);
    expect(row.dim, isTrue);
    expect(row.mark, FsRowMark.none);
  });

  testWidgets('a finished optional workout can be reopened the next day '
      'without checking the rest day box', (tester) async {
    var app = await _pumpOn(tester, DateTime(2026, 11, 14, 9));
    await openTab(tester, 'Train');
    await tester.tap(_optionalButton);
    await tester.pumpAndSettle();
    await startWorkout(tester);
    await _finish(tester);
    expect(lockedSummary, findsOneWidget);

    app.clock.time = DateTime(2026, 11, 15, 9);
    app = await relaunchApp(tester, app);
    await openTab(tester, 'Train');
    final row = _weekRow(tester, _saturday);
    expect(row.title, _optionalTitle);
    expect(row.dim, isFalse);
    expect(row.mark, FsRowMark.chevron);
    final link = find.byKey(ValueKey<String>('fs-week-${_saturday.iso}'));
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(lockedSummary, findsOneWidget);
    expect(await app.savedEvents(tester, _saturday, DayItems.workout), isEmpty);
  });

  testWidgets('at the default size only the fourth day\'s card grows, by '
      'its button and the 8 points above it, then by its row and the 12 '
      'above that; Sunday\'s and a lifting day\'s cards and Today stay as '
      'they were', (tester) async {
    final app = await _pumpOn(tester, DateTime(2026, 11, 14, 9));
    final todayCard = find.ancestor(
      of: _trainStatus,
      matching: find.byType(FsCard),
    );
    final weekCard = find.ancestor(
      of: find.text('Your week'),
      matching: find.byType(FsCard),
    );
    final message = find.byKey(const ValueKey<String>('fs-train-message'));

    /// What stands at the foot of today's card: [last], then the card's
    /// own padding, the independent workout action and then "Your week".
    void expectFoot(Finder last) {
      final card = tester.getRect(todayCard);
      expect(card.bottom - tester.getRect(last).bottom, FsSpacing.card);
      final own = tester.getRect(
        find.byKey(const ValueKey<String>('fs-own-start')),
      );
      expect(own.top - card.bottom, FsSpacing.block);
      expect(tester.getRect(weekCard).top - own.bottom, FsSpacing.block);
    }

    // Today's Workout box, before anything is started.
    await showBox(tester, 't_workout');
    final boxBefore = tester.getRect(box('t_workout'));

    // Saturday, before the start: the line, 8 points, the button.
    await openTab(tester, 'Train');
    expect(
      tester.getRect(_optionalButton).top - tester.getRect(message).bottom,
      8,
    );
    expectFoot(_optionalButton);

    // After the start: the line, 12 points, the row back into it.
    await tester.tap(_optionalButton);
    await tester.pumpAndSettle();
    await startWorkout(tester);
    await tester.tap(find.text('‹ BACK'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(trainTodayRow).top - tester.getRect(message).bottom,
      12,
    );
    expectFoot(trainTodayRow);

    // Finished: the same.
    await tester.tap(trainTodayRow);
    await tester.pumpAndSettle();
    await _finish(tester);
    await tester.tap(find.text('‹ BACK'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(trainTodayRow).top - tester.getRect(message).bottom,
      12,
    );
    expectFoot(trainTodayRow);

    // Today's Workout box stands where it stood.
    await openTab(tester, 'Today');
    await scrollTodayToTop(tester);
    await showBox(tester, 't_workout');
    expect(tester.getRect(box('t_workout')), boxBefore);

    // Sunday: nothing under the line.
    app.clock.time = DateTime(2026, 11, 15, 9);
    await backgroundAndResume(tester);
    await openTab(tester, 'Train');
    expect(_optionalButton, findsNothing);
    expectFoot(message);

    // A lifting day: nothing under the row of the day's session.
    app.clock.time = DateTime(2026, 11, 16, 9);
    await backgroundAndResume(tester);
    await openTab(tester, 'Train');
    expect(message, findsNothing);
    expectFoot(trainTodayRow);
  });

  testWidgets('midnight passes while the day\'s page is open: Amen starts '
      'nothing and the page says it is a new day', (tester) async {
    final clock = TestClock(DateTime(2026, 11, 14, 23, 59));
    final store = testStore();
    await tester.runAsync(
      () => store.workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(_monday),
      ),
    );
    final app = await pumpApp(tester, store: store, clock: clock);
    await openTab(tester, 'Train');
    await tester.tap(_optionalButton);
    await tester.pumpAndSettle();
    await tester.tap(startWorkoutButton);
    await tester.pumpAndSettle();

    clock.time = DateTime(2026, 11, 15, 0, 1);
    await tester.tap(prayerAmenButton);
    await tester.pumpAndSettle();

    expect(find.text(workoutNewDayNotice), findsOneWidget);
    expect(startWorkoutButton, findsNothing);
    expect(await app.savedSession(tester, _saturday), isNull);
    expect(
      await app.savedSession(tester, const LocalDate(2026, 11, 15)),
      isNull,
    );
  });

  test('finishing reads the plan for the box: on the day that is off it '
      'checks nothing, and while the plan cannot be read it finishes '
      'nothing', () async {
    final days = MemoryDayRepository();
    final workouts = _PlanLost(days);
    final store = LocalStore(
      ownerId: 'local-test',
      days: days,
      journal: MemoryJournalRepository(),
      settings: MemorySettingsRepository(),
      workouts: workouts,
      close: () async {},
    );
    await workouts.ensurePlan(
      store.ownerId,
      () => WorkoutPlan.startingFor(_monday),
    );
    var issued = 0;
    ProviderContainer open() {
      final container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(DateTime(2026, 11, 14, 9))),
          eventIdProvider.overrideWithValue(() => eid('id${++issued}')),
          workoutLibraryProvider.overrideWith(
            (ref) async => loadBundledWorkoutLibrary(),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    final provider = workoutViewModelProvider(const WorkoutKey(_saturday));
    final first = open();
    first.listen(provider, (_, _) {});
    final before = await first.read(provider.future);
    expect(before.planDay!.kind, PlanDayKind.off);
    expect(before.canStart, isTrue);
    expect(before.planned, hasLength(8));
    expect(
      await first.read(provider.notifier).start(before.seen!),
      StartOutcome.started,
    );

    // The plan cannot be read: whether the day is a rest day cannot be
    // told, so nothing is finished and no box is touched.
    workouts.lost = true;
    final second = open();
    second.listen(provider, (_, _) {});
    final live = await second.read(provider.future);
    expect(live.live, isTrue);
    expect(await second.read(provider.notifier).finish(), isFalse);
    expect(
      (await workouts.readSession(store.ownerId, _saturday))!.finished,
      isFalse,
    );
    expect(
      await days.eventsFor(store.ownerId, _saturday, DayItems.workout),
      isEmpty,
    );

    // It can be read again: the workout is finished, and the box of the
    // day, a rest day, is not checked.
    workouts.lost = false;
    final third = open();
    third.listen(provider, (_, _) {});
    await third.read(provider.future);
    expect(await third.read(provider.notifier).finish(), isTrue);
    expect(
      (await workouts.readSession(store.ownerId, _saturday))!.finished,
      isTrue,
    );
    expect(
      (await days.watchDay(store.ownerId, _saturday).first).isDone(
        DayItems.workout,
      ),
      isFalse,
    );
    expect(
      await days.eventsFor(store.ownerId, _saturday, DayItems.workout),
      isEmpty,
    );
  });

  group('a finish reads nothing but the workout\'s own copy, unless that '
      'copy is the fourth day\'s workout', () {
    late MemoryDayRepository days;
    late _PlanLost workouts;
    late LocalStore store;
    late TestClock clock;
    var issued = 0;

    setUp(() async {
      days = MemoryDayRepository();
      workouts = _PlanLost(days);
      store = LocalStore(
        ownerId: 'local-test',
        days: days,
        journal: MemoryJournalRepository(),
        settings: MemorySettingsRepository(),
        workouts: workouts,
        close: () async {},
      );
      await workouts.ensurePlan(
        store.ownerId,
        () => WorkoutPlan.startingFor(_monday),
      );
      clock = TestClock(liftingEvening);
    });

    ProviderContainer open({required bool programReadable}) {
      final container = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(clock),
          eventIdProvider.overrideWithValue(() => eid('id${++issued}')),
          workoutLibraryProvider.overrideWith(
            (ref) async => programReadable
                ? loadBundledWorkoutLibrary()
                : throw StateError('The program cannot be read.'),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    /// Starts the workout of [day] while everything can be read.
    Future<void> startOn(LocalDate day) async {
      final provider = workoutViewModelProvider(WorkoutKey(day));
      final container = open(programReadable: true);
      container.listen(provider, (_, _) {});
      final before = await container.read(provider.future);
      expect(
        await container.read(provider.notifier).start(before.seen!),
        StartOutcome.started,
      );
    }

    Future<bool> finishOn(LocalDate day, {required bool programReadable}) {
      final provider = workoutViewModelProvider(WorkoutKey(day));
      final container = open(programReadable: programReadable);
      container.listen(provider, (_, _) {});
      return container
          .read(provider.future)
          .then((_) => container.read(provider.notifier).finish());
    }

    test('a lifting day\'s workout finishes and checks its box with the '
        'plan and the program unreadable, and the plan is not read', () async {
      await startOn(_monday);

      workouts.lost = true;
      workouts.planReads = 0;
      expect(await finishOn(_monday, programReadable: false), isTrue);

      expect(
        (await workouts.readSession(store.ownerId, _monday))!.finished,
        isTrue,
      );
      expect(
        (await days.watchDay(store.ownerId, _monday).first).isDone(
          DayItems.workout,
        ),
        isTrue,
      );
      expect(workouts.planReads, 0);
    });

    test('with the fourth day turned on, its workout is a training day\'s: '
        'finishing it checks the box, with one completion', () async {
      final plan = (await workouts.readPlan(store.ownerId))!;
      await workouts.savePlan(store.ownerId, plan.copyWith(fourthDay: true));
      clock.time = DateTime(2026, 11, 14, 9);
      await startOn(_saturday);
      final started = (await workouts.readSession(store.ownerId, _saturday))!;
      expect(started.sessionType, 'Optional');

      expect(await finishOn(_saturday, programReadable: true), isTrue);

      expect(
        (await workouts.readSession(store.ownerId, _saturday))!.finished,
        isTrue,
      );
      expect(
        (await days.watchDay(store.ownerId, _saturday).first).isDone(
          DayItems.workout,
        ),
        isTrue,
      );
      final events = await days.eventsFor(
        store.ownerId,
        _saturday,
        DayItems.workout,
      );
      expect(events, hasLength(1));
      expect(events.single.id, started.finishEventId);
      expect(events.single.done, isTrue);
    });

    test('the fourth day\'s workout finishes, and checks no box, with the '
        'program unreadable: only the plan is read for it', () async {
      clock.time = DateTime(2026, 11, 14, 9);
      await startOn(_saturday);

      workouts.planReads = 0;
      expect(await finishOn(_saturday, programReadable: false), isTrue);

      expect(
        (await workouts.readSession(store.ownerId, _saturday))!.finished,
        isTrue,
      );
      expect(
        await days.eventsFor(store.ownerId, _saturday, DayItems.workout),
        isEmpty,
      );
      expect(workouts.planReads, 1);
    });
  });

  for (final (name, size, scale) in <(String, Size, double)>[
    ('at 1.3 times the text size', phone, 1.3),
    ('at 2.0 times the text size', phone, 2.0),
    ('on a small phone at 1.3 times the text size', const Size(320, 568), 1.3),
  ]) {
    testWidgets('nothing on Train or the day\'s page overflows $name', (
      tester,
    ) async {
      final store = testStore();
      await tester.runAsync(
        () => store.workouts.ensurePlan(
          store.ownerId,
          () => WorkoutPlan.startingFor(_monday),
        ),
      );
      await pumpApp(
        tester,
        store: store,
        size: size,
        textScale: scale,
        clock: TestClock(DateTime(2026, 11, 14, 9)),
      );
      await openTab(tester, 'Train');
      await tester.ensureVisible(_optionalButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(_optionalButton);
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, startWorkoutButton);
      expect(tester.takeException(), isNull);
    });
  }
}
