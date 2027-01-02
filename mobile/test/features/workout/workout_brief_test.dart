import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_scripture.dart';
import 'package:forged_and_sent/src/design/fs_section_head.dart';
import 'package:forged_and_sent/src/features/workout/data/coach_brief.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/gym_basics_sheet.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';

import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show AskedOfAWeek, newSession;

class _HeldWorkoutFeed extends TestWorkoutRepository {
  _HeldWorkoutFeed(super.days);

  Completer<void>? gate;

  Stream<WorkoutSession?> _hold(Stream<WorkoutSession?> source) =>
      source.asyncMap((session) async {
        await gate?.future;
        return session;
      });

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) =>
      _hold(super.watchSession(ownerId, day));

  @override
  Stream<WorkoutSession?> watchSessionById(String id) =>
      _hold(super.watchSessionById(id));
}

Future<void> _seedNamed(LocalStore store, String title) async {
  final session = newSession(
    'same-session',
    liftingEvening,
    owner: store.ownerId,
  );
  await store.workouts.seedSession(
    NewSession(
      id: session.id,
      ownerId: session.ownerId,
      program: session.program,
      planDay: session.planDay,
      planWeek: session.planWeek,
      title: title,
      sessionType: session.sessionType,
      minutes: session.minutes,
      startedAt: session.startedAt,
      finishEventId: session.finishEventId,
      seen: session.seen,
      exercises: session.exercises,
      superset: session.superset,
    ),
  );
}

const LocalDate _monday = LocalDate(2026, 11, 9);

final _brief = find.byKey(const ValueKey<String>('fs-workout-brief'));
final _start = find.byKey(const ValueKey<String>('fs-start-workout'));
final _sheet = find.byType(GymBasicsSheet);

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is FsButton && widget.label == label,
);

CoachBrief _squatDay() =>
    coachBriefFor(program: 'Forged', day: 1, week: 1, sessionType: 'Core')!;

Future<void> _openBrief(WidgetTester tester) async {
  await showOnWorkoutPage(tester, _brief);
  await tester.tap(_brief);
  await tester.pumpAndSettle();
  expect(_sheet, findsOneWidget);
}

void _expectBriefInOrder(WidgetTester tester) {
  final brief = _squatDay();
  final head = tester.widget<FsSectionHead>(
    find.descendant(of: _sheet, matching: find.byType(FsSectionHead)),
  );
  expect(head.title, 'Workout brief');
  expect(find.text('Coach Gideon'), findsOneWidget);
  expect(find.textContaining('original plan'), findsOneWidget);
  expect(find.textContaining('No one is watching'), findsOneWidget);
  expect(
    tester.widget<FsScripture>(find.byType(FsScripture)).reference,
    'Judges 6:12',
  );
  var previous = double.negativeInfinity;
  for (final line in [brief.mission, ...brief.why, ...brief.focus]) {
    final text = find.descendant(of: _sheet, matching: find.text(line));
    expect(text, findsOneWidget);
    final top = tester.getTopLeft(text).dy;
    expect(top, greaterThan(previous));
    previous = top;
  }
}

String _value(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .controller
    .text;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a traded workout keeps its own brief before and after Amen', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-move-2026-11-09')),
    );
    await tester.pumpAndSettle();
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-move-to-2026-11-11')),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, trainTodayRow);
    final moved = coachBriefFor(
      program: 'Forged',
      day: 3,
      week: 1,
      sessionType: 'Core',
    )!;
    for (final logging in [false, true]) {
      if (logging) await startWorkout(tester);
      await _openBrief(tester);
      expect(find.text(moved.mission), findsOneWidget);
      expect(find.text(_squatDay().mission), findsNothing);
      await tapVisible(tester, _button('Got it'));
    }
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('workout brief appearance in ${mode.name}', (tester) async {
      await pumpApp(tester, themeMode: mode, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await _openBrief(tester);
      await loadHeroPhoto(tester);
      _expectBriefInOrder(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/workout_brief_${mode.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }

  testWidgets('the planned workout has a brief and starts nothing', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);

    await _openBrief(tester);
    _expectBriefInOrder(tester);
    await tapVisible(tester, _button('Got it'));

    expect(_sheet, findsNothing);
    expect(await app.savedSession(tester, _monday), isNull);
    await showOnWorkoutPage(tester, _start);
    expect(tester.widget<FsButton>(_start).onPressed, isNotNull);
  });

  testWidgets('reading the brief while logging keeps what was typed', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await typeNumber(tester, repsField(0, 0), '8');
    await typeNumber(tester, weightField(0, 0), '45');

    await _openBrief(tester);
    _expectBriefInOrder(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(_sheet, findsNothing);
    await showOnWorkoutPage(tester, repsField(0, 0));
    expect(_value(tester, repsField(0, 0)), '8');
    expect(_value(tester, weightField(0, 0)), '45');
    await relaunchApp(tester, app);
    await openTodaysWorkout(tester);
    await showOnWorkoutPage(tester, repsField(0, 0));
    expect(_value(tester, repsField(0, 0)), '8');
    expect(_value(tester, weightField(0, 0)), '45');
  });

  testWidgets('a finished workout has no brief', (tester) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final old = tester.widget<FsButton>(_brief).onPressed!;
    final finish = find.byKey(const ValueKey<String>('fs-finish-workout'));
    await showOnWorkoutPage(tester, finish);
    await tester.tap(finish);
    await tester.pumpAndSettle();
    final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
    if (anyway.evaluate().isNotEmpty) {
      await tester.tap(anyway);
      await tester.pumpAndSettle();
    }

    expect(
      find.byKey(const ValueKey<String>('fs-workout-row-summary')),
      findsOneWidget,
    );
    expect(_brief, findsNothing);
    old();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
  });

  testWidgets('guide ownership keeps content during ordinary dismissal', (
    tester,
  ) async {
    // When all the text fits, the sheet itself owns the drag.
    await pumpApp(
      tester,
      clock: TestClock(liftingEvening),
      size: const Size(430, 1500),
    );
    await openTodaysWorkout(tester);
    await _openBrief(tester);
    await tester.flingFrom(
      tester.getTopLeft(_sheet) + const Offset(22, 7),
      const Offset(0, 850),
      1500,
    );
    await tester.pump();
    expect(find.text(_squatDay().mission), findsOneWidget);
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
  });

  testWidgets('guide ownership excludes a different plan before Amen', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tester.runAsync(() async {
      final plan = (await app.store.workouts.watchPlan(app.ownerId).first)!;
      await app.store.workouts.savePlan(
        app.ownerId,
        plan.copyWith(program: 'Another program'),
      );
    });
    await tester.pumpAndSettle();
    await tapVisible(tester, trainTodayRow);
    await showOnWorkoutPage(tester, _start);
    expect(_start, findsOneWidget);
    expect(_brief, findsNothing);
  });

  for (final beforeLayout in [false, true]) {
    testWidgets(
      'guide ownership ends on nested pop beforeLayout=$beforeLayout',
      (tester) async {
        await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await showOnWorkoutPage(tester, _brief);
        final nested = Navigator.of(tester.element(_brief));
        final open = tester.widget<FsButton>(_brief).onPressed!;
        open();
        if (!beforeLayout) {
          await tester.pumpAndSettle();
          expect(_sheet, findsOneWidget);
        }
        nested.pop();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_sheet, findsNothing);
        expect(find.byType(TrainPage), findsOneWidget);
        open();
        await tester.pumpAndSettle();
        expect(_sheet, findsNothing);
      },
    );
  }

  for (final beforeLayout in [false, true]) {
    testWidgets(
      'store replacement retires ${beforeLayout ? 'unbuilt' : 'open'} brief and keeps loading private',
      (tester) async {
        final original = testStore();
        final days = TestDayRepository();
        final base = testStore(days: days);
        final held = _HeldWorkoutFeed(days);
        final replacement = LocalStore(
          ownerId: original.ownerId,
          days: days,
          journal: base.journal,
          settings: base.settings,
          workouts: held,
          close: base.close,
        );
        await tester.runAsync(() async {
          await _seedNamed(original, 'ORIGINAL STORE WORKOUT');
          await _seedNamed(replacement, 'REPLACEMENT STORE WORKOUT');
        });
        held.gate = Completer<void>();
        addTearDown(() {
          if (!held.gate!.isCompleted) held.gate!.complete();
        });
        await pumpApp(
          tester,
          store: original,
          clock: TestClock(liftingEvening),
        );
        await openTodaysWorkout(tester);
        await showOnWorkoutPage(
          tester,
          find.byKey(const ValueKey<String>('fs-workout-row-title')),
        );
        expect(find.text('ORIGINAL STORE WORKOUT'), findsOneWidget);
        await showOnWorkoutPage(tester, _brief);
        final open = tester.widget<FsButton>(_brief).onPressed!;
        final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(WorkoutPage)),
          listen: false,
        );
        open();
        VoidCallback? close;
        if (!beforeLayout) {
          await tester.pumpAndSettle();
          expect(_sheet, findsOneWidget);
          close = tester.widget<FsButton>(_button('Close')).onPressed!;
        }
        container.updateOverrides([
          localStoreProvider.overrideWithValue(replacement),
          ...scope.overrides.skip(1),
        ]);
        // The old action may be retained before the new page is laid out.
        // Do not dismiss the sheet: store replacement itself must retire it.
        open();
        await tester.pumpAndSettle();
        expect(find.byType(GymBasicsSheet, skipOffstage: false), findsNothing);
        expect(find.text('Loading the workout…'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(WorkoutPage),
            matching: find.text('ORIGINAL STORE WORKOUT', skipOffstage: false),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey<String>('fs-workout-brief'),
            skipOffstage: false,
          ),
          findsNothing,
        );
        open();
        close?.call();
        await tester.pumpAndSettle();
        expect(find.byType(GymBasicsSheet, skipOffstage: false), findsNothing);
        expect(find.text('Loading the workout…'), findsOneWidget);
        expect(tester.takeException(), isNull);
        held.gate!.complete();
        await tester.pumpAndSettle();
        await showOnWorkoutPage(
          tester,
          find.byKey(const ValueKey<String>('fs-workout-row-title')),
        );
        expect(find.text('REPLACEMENT STORE WORKOUT'), findsOneWidget);
        await _openBrief(tester);
        expect(find.text(_squatDay().mission), findsOneWidget);
        await tapVisible(tester, _button('Close'));
        expect(_sheet, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('two taps open one sheet', (tester) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await showOnWorkoutPage(tester, _brief);
    final open = tester.widget<FsButton>(_brief).onPressed!;

    open();
    open();
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    await tapVisible(tester, _button('Close'));
    expect(_sheet, findsNothing);
  });

  testWidgets('an old tap cannot open over the prayer or a started workout', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await showOnWorkoutPage(tester, _brief);
    final planned = tester.widget<FsButton>(_brief).onPressed!;

    await showOnWorkoutPage(tester, _start);
    await tester.tap(_start);
    await tester.pumpAndSettle();
    planned();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await startWorkout(tester);
    planned();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    await _openBrief(tester);
  });

  testWidgets('an old tap cannot open over another tab', (tester) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await showOnWorkoutPage(tester, _brief);
    final open = tester.widget<FsButton>(_brief).onPressed!;

    await openTab(tester, 'Today');
    open();
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [2.0, 3.12]) {
    testWidgets('can be opened and left at text scale $scale', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await pumpApp(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          clock: TestClock(liftingEvening),
        );
        // At the largest scale the Train row is built on the first scroll.
        await openTab(tester, 'Train');
        await tester.scrollUntilVisible(
          trainTodayRow,
          200,
          scrollable: find
              .descendant(
                of: find.byType(TrainPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tapVisible(tester, trainTodayRow);
        await _openBrief(tester);
        expect(tester.getSemantics(_button('Close')).label, 'Close');
        expect(find.bySemanticsLabel('G'), findsNothing);
        await tapVisible(tester, _button('Close'));
        expect(_sheet, findsNothing);

        await _openBrief(tester);
        await tester.ensureVisible(find.text(_squatDay().focus.last));
        await tester.pumpAndSettle();
        await tapVisible(tester, _button('Got it'));
        expect(_sheet, findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }
}
