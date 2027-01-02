import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/workout/domain/exercise_choice.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/add_exercise_sheet.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart'
    show
        ExerciseAdd,
        ExerciseRemoval,
        WorkoutKey,
        exercisesLeavingProvider,
        workoutPlanProvider,
        workoutViewModelProvider,
        workoutWritesProvider;

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart'
    show AskedOfAWeek, exercise, newSession;

/// Adding an exercise to the workout he is doing, and removing one he added
/// (choice B of the accepted record
/// `2026-12-06-workout-add-exercise-and-own-workouts`).

const LocalDate _monday = LocalDate(2026, 11, 9);

Finder _key(String key) => find.byKey(ValueKey<String>(key));

final Finder _open = _key('fs-add-exercise');
final Finder _sheet = _key('fs-add-exercise-sheet');
final Finder _form = _key('fs-add-exercise-form');
final Finder _search = _key('fs-add-exercise-search');
final Finder _setsBox = _key('fs-add-exercise-sets');
final Finder _repsBox = _key('fs-add-exercise-reps');
final Finder _restBox = _key('fs-add-exercise-rest');
final Finder _add = _key('fs-add-exercise-add');
final Finder _notice = _key('fs-add-exercise-notice');
final Finder _saveFailed = _key('fs-workout-save-failed');
Finder _choice(String movementId) => _key('fs-choice-$movementId');
Finder _removeExercise(int index) => _key('fs-remove-exercise-$index');

class _FailingPlanRepository extends TestWorkoutRepository {
  _FailingPlanRepository(super.days);

  @override
  Future<WorkoutPlan> ensurePlan(
    String ownerId,
    WorkoutPlan Function() create,
  ) async {
    if (failPlanReads) throw StateError('The test refused this plan read.');
    return super.ensurePlan(ownerId, create);
  }
}

class _HeldOwnStart extends TestWorkoutRepository {
  _HeldOwnStart(super.days);

  Completer<void>? nextPlanRead;
  @override
  Future<WorkoutPlan?> readPlan(String ownerId) async {
    final pending = nextPlanRead;
    nextPlanRead = null;
    if (pending != null) await pending.future;
    return super.readPlan(ownerId);
  }

  Completer<void>? gate;
  bool fail = false;
  int attempts = 0;

  @override
  Future<WorkoutSession> startSession(NewSession session) async {
    if (session.sessionType == ownWorkoutType) {
      attempts++;
      await gate?.future;
      if (fail) throw StateError('Synthetic start failure');
    }
    return super.startSession(session);
  }
}

LocalStore _heldStartStore(_HeldOwnStart workouts, TestDayRepository days) {
  final base = testStore(days: days);
  return LocalStore(
    ownerId: base.ownerId,
    days: days,
    journal: base.journal,
    settings: base.settings,
    workouts: workouts,
    close: base.close,
  );
}

LocalStore _storeWithFailingPlan() {
  final days = TestDayRepository();
  final store = testStore(days: days);
  return LocalStore(
    ownerId: store.ownerId,
    days: days,
    journal: store.journal,
    settings: store.settings,
    workouts: _FailingPlanRepository(days),
    close: store.close,
  );
}

Future<WorkoutSession> _seedOwn(
  LocalStore store,
  String id,
  String name,
  DateTime at, {
  String? owner,
}) => store.workouts.startSession(
  NewSession.own(
    id: id,
    ownerId: owner ?? store.ownerId,
    name: name,
    startedAt: at,
    finishEventId: eid('$id-finish'),
  ),
);

Future<void> _openSheet(WidgetTester tester) async {
  await showOnWorkoutPage(tester, _open);
  await tester.tap(_open);
  await tester.pumpAndSettle();
}

/// Searches for [query] and picks [movementId].
Future<void> _pick(WidgetTester tester, String query, String movementId) async {
  await tester.enterText(_search, query);
  await tester.pumpAndSettle();
  // The list builds only the rows near the screen.
  await tester.scrollUntilVisible(
    _choice(movementId),
    150,
    scrollable: find
        .descendant(of: _sheet, matching: find.byType(Scrollable))
        .first,
  );
  await tapVisible(tester, _choice(movementId));
}

Future<void> _type(WidgetTester tester, Finder box, String text) async {
  await tester.ensureVisible(box);
  await tester.pumpAndSettle();
  await tester.enterText(box, text);
  await tester.pumpAndSettle();
}

Future<List<SessionExercise>> _stored(
  AppHarness app,
  WidgetTester tester,
) async => (await app.savedSession(tester, _monday))!.exercises;

/// A Monday's workout under way, with Barbell Curl added to it. Returns
/// the place of the added exercise.
Future<(AppHarness, int)> _withCurl(
  WidgetTester tester, {
  ThemeMode themeMode = ThemeMode.dark,
}) async {
  final app = await pumpApp(
    tester,
    themeMode: themeMode,
    clock: TestClock(liftingEvening),
  );
  await openTodaysWorkout(tester);
  await startWorkout(tester);
  await _openSheet(tester);
  await _pick(tester, 'barbell curl', 'Barbell Curl');
  await tapVisible(tester, _add);
  return (app, (await _stored(app, tester)).length - 1);
}

void main() {
  setUpAll(loadAppFonts);
  final library = loadBundledWorkoutLibrary();

  Future<void> draftOnToday(WidgetTester tester) async {
    await openTab(tester, 'Today');
    await tapVisible(tester, heroButton(FsHeroActionKind.journal));
    await typeInto(tester, entryBox, 'A private unsaved draft');
  }

  void expectDraft(WidgetTester tester) {
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(
      tester.widget<TextField>(entryBox).controller!.text,
      'A private unsaved draft',
    );
  }

  for (final detour in ['journal', 'return', 'dialog']) {
    testWidgets('a pending exercise picker retires on a $detour detour', (
      tester,
    ) async {
      final days = TestDayRepository();
      final workouts = _HeldOwnStart(days);
      final store = _heldStartStore(workouts, days);
      final session = (await tester.runAsync(
        () => _seedOwn(store, 'garage', 'Garage session', liftingEvening),
      ))!;
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      await openTab(tester, 'Train');
      await tapVisible(tester, _key('fs-own-${session.id}'));
      final gate = Completer<void>();
      final retry = Completer<void>();
      workouts.nextPlanRead = gate;
      try {
        await _openSheet(tester);
        expect(workouts.nextPlanRead, isNull);
        expect(_sheet, findsNothing);
        if (detour == 'journal') {
          await draftOnToday(tester);
        } else if (detour == 'return') {
          await openTab(tester, 'Today');
          await openTab(tester, 'Train');
          // A retry can start while the first read is still pending.
          workouts.nextPlanRead = retry;
          await _openSheet(tester);
          expect(workouts.nextPlanRead, isNull);
        } else {
          unawaited(
            showDialog<void>(
              context: tester.element(_open),
              builder: (_) => const AlertDialog(title: Text('Covering dialog')),
            ),
          );
          await tester.pumpAndSettle();
          await systemBack(tester);
          await tester.pumpAndSettle();
        }
        gate.complete();
        await tester.pumpAndSettle();
        expect(_sheet, findsNothing);
        if (detour == 'journal') {
          expectDraft(tester);
        } else {
          if (detour == 'return') {
            expect(tester.widget<FsButton>(_open).onPressed, isNull);
            retry.complete();
            await tester.pumpAndSettle();
          } else {
            await _openSheet(tester);
          }
          expect(_sheet, findsOneWidget);
        }
      } finally {
        if (!retry.isCompleted) retry.complete();
        if (!gate.isCompleted) gate.complete();
      }
    });
  }

  testWidgets('a slow library cannot open prayer after a tab detour', (
    tester,
  ) async {
    final gate = Completer<WorkoutLibrary>();
    addTearDown(() {
      if (!gate.isCompleted) gate.complete(library);
    });
    final store = testStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
          workoutLibraryProvider.overrideWith((ref) => gate.future),
        ],
        child: const ForgedSentApp(mode: 'preview'),
      ),
    );
    await tester.pumpAndSettle();
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await openTab(tester, 'Today');
    await openTab(tester, 'Train');
    await draftOnToday(tester);
    gate.complete(library);
    await tester.pumpAndSettle();
    expect(prayerAmenButton, findsNothing);
    expectDraft(tester);
  });

  testWidgets('replacing the store scrubs the covered name dialog', (
    tester,
  ) async {
    final first = testStore();
    await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Private draft name');
    final namingContext = tester.element(_key('fs-own-name'));
    unawaited(
      showDialog<void>(
        context: namingContext,
        useRootNavigator: true,
        builder: (_) => const AlertDialog(title: Text('Covering dialog')),
      ),
    );
    await tester.pumpAndSettle();
    await pumpApp(tester, store: testStore(), clock: TestClock(liftingEvening));
    expect(find.text('Covering dialog'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('fs-own-name'), skipOffstage: false),
      findsNothing,
    );
    Navigator.of(
      tester.element(find.text('Covering dialog')),
      rootNavigator: true,
    ).pop();
    await tester.pumpAndSettle();
    expect(_key('fs-own-name'), findsNothing);
  });

  testWidgets('a transient root dialog retires a waiting library request', (
    tester,
  ) async {
    final gate = Completer<WorkoutLibrary>();
    addTearDown(() {
      if (!gate.isCompleted) gate.complete(library);
    });
    final store = testStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
          workoutLibraryProvider.overrideWith((ref) => gate.future),
        ],
        child: const ForgedSentApp(mode: 'preview'),
      ),
    );
    await tester.pumpAndSettle();
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    final trainContext = tester.element(_key('fs-own-start'));
    unawaited(
      showDialog<void>(
        context: trainContext,
        useRootNavigator: true,
        builder: (_) => const AlertDialog(title: Text('Covering dialog')),
      ),
    );
    await tester.pumpAndSettle();
    Navigator.of(
      tester.element(find.text('Covering dialog')),
      rootNavigator: true,
    ).pop();
    await tester.pumpAndSettle();
    gate.complete(library);
    await tester.pumpAndSettle();
    expect(prayerAmenButton, findsNothing);
    expect(
      await tester.runAsync(
        () => store.workouts.watchSessionsOn(store.ownerId, _monday).first,
      ),
      isEmpty,
    );
  });

  testWidgets('a transient root dialog retires navigation after a held save', (
    tester,
  ) async {
    final days = TestDayRepository();
    final workouts = _HeldOwnStart(days)..gate = Completer<void>();
    addTearDown(() {
      if (workouts.gate?.isCompleted == false) workouts.gate!.complete();
    });
    final store = _heldStartStore(workouts, days);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, prayerAmenButton);
    final trainContext = tester.element(_key('fs-own-start'));
    unawaited(
      showDialog<void>(
        context: trainContext,
        useRootNavigator: true,
        builder: (_) => const AlertDialog(title: Text('Covering dialog')),
      ),
    );
    await tester.pumpAndSettle();
    Navigator.of(
      tester.element(find.text('Covering dialog')),
      rootNavigator: true,
    ).pop();
    await tester.pumpAndSettle();
    workouts.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutPage), findsNothing);
    final sessions = await tester.runAsync(
      () => store.workouts.watchSessionsOn(store.ownerId, _monday).first,
    );
    expect(sessions!.where((s) => s.isOwn), hasLength(1));
    await tapVisible(tester, _key('fs-own-${sessions.first.id}'));
    expect(find.text('GARAGE SESSION'), findsOneWidget);
  });

  testWidgets('a saved own workout cannot navigate over a journal draft', (
    tester,
  ) async {
    final days = TestDayRepository();
    final workouts = _HeldOwnStart(days)..gate = Completer<void>();
    addTearDown(() {
      if (workouts.gate?.isCompleted == false) workouts.gate!.complete();
    });
    final store = _heldStartStore(workouts, days);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, prayerAmenButton);
    expect(workouts.attempts, 1);
    await openTab(tester, 'Today');
    await openTab(tester, 'Train');
    expect(tester.widget<FsButton>(_key('fs-own-start')).onPressed, isNull);
    await draftOnToday(tester);
    workouts.gate!.complete();
    await tester.pumpAndSettle();
    expectDraft(tester);
    final sessions = await tester.runAsync(
      () => store.workouts.watchSessionsOn(store.ownerId, _monday).first,
    );
    expect(sessions!.where((s) => s.isOwn), hasLength(1));
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-${sessions.first.id}'));
    expect(find.text('GARAGE SESSION'), findsOneWidget);
  });

  testWidgets('returning to Train does not revive an earlier library request', (
    tester,
  ) async {
    final gate = Completer<WorkoutLibrary>();
    addTearDown(() {
      if (!gate.isCompleted) gate.complete(library);
    });
    final store = testStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
          workoutLibraryProvider.overrideWith((ref) => gate.future),
        ],
        child: const ForgedSentApp(mode: 'preview'),
      ),
    );
    await tester.pumpAndSettle();
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await openTab(tester, 'Today');
    await openTab(tester, 'Train');
    gate.complete(library);
    await tester.pumpAndSettle();
    expect(prayerAmenButton, findsNothing);
    expect(tester.widget<FsButton>(_key('fs-own-start')).onPressed, isNotNull);
    expect(
      await tester.runAsync(
        () => store.workouts.watchSessionsOn(store.ownerId, _monday).first,
      ),
      isEmpty,
    );
  });

  testWidgets('a canceled library wait can be retried before it finishes', (
    tester,
  ) async {
    final gate = Completer<WorkoutLibrary>();
    addTearDown(() {
      if (!gate.isCompleted) gate.complete(library);
    });
    final store = testStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(TestClock(liftingEvening)),
          workoutLibraryProvider.overrideWith((ref) => gate.future),
        ],
        child: const ForgedSentApp(mode: 'preview'),
      ),
    );
    await tester.pumpAndSettle();
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'First request');
    await tapVisible(tester, _key('fs-own-next'));
    await openTab(tester, 'Today');
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Second request');
    await tapVisible(tester, _key('fs-own-next'));
    gate.complete(library);
    await tester.pumpAndSettle();
    expect(prayerAmenButton, findsOneWidget);
    await tapVisible(tester, prayerAmenButton);
    expect(find.text('SECOND REQUEST'), findsOneWidget);
    final sessions = await tester.runAsync(
      () => store.workouts.watchSessionsOn(store.ownerId, _monday).first,
    );
    expect(sessions!.where((s) => s.isOwn), hasLength(1));
    expect(sessions.single.title, 'Second request');
  });

  testWidgets('a late failed start keeps the draft and permits retry', (
    tester,
  ) async {
    final days = TestDayRepository();
    final workouts = _HeldOwnStart(days)
      ..gate = Completer<void>()
      ..fail = true;
    addTearDown(() {
      if (workouts.gate?.isCompleted == false) workouts.gate!.complete();
    });
    final store = _heldStartStore(workouts, days);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, prayerAmenButton);
    await draftOnToday(tester);
    workouts.gate!.complete();
    await tester.pumpAndSettle();
    expectDraft(tester);
    expect(
      find.text(
        'Could not open the workout. Check your workouts before trying again.',
      ),
      findsNothing,
    );
    workouts.fail = false;
    workouts.gate = null;
    await openTab(tester, 'Train');
    expect(
      find.text(
        'Could not open the workout. Check your workouts before trying again.',
      ),
      findsOneWidget,
    );
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, prayerAmenButton);
    expect(find.text('GARAGE SESSION'), findsOneWidget);
    expect(workouts.attempts, 2);
  });

  testWidgets('a late start failure stays with the store that requested it', (
    tester,
  ) async {
    final days = TestDayRepository();
    final workouts = _HeldOwnStart(days)
      ..gate = Completer<void>()
      ..fail = true;
    final store = _heldStartStore(workouts, days);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Private workout');
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, prayerAmenButton);
    expect(workouts.attempts, 1);
    try {
      await pumpApp(
        tester,
        store: testStore(),
        clock: TestClock(liftingEvening),
      );
    } finally {
      workouts.gate!.complete();
    }
    await tester.pumpAndSettle();
    expect(_key('fs-own-start'), findsOneWidget);
    expect(
      find.text(
        'Could not open the workout. Check your workouts before trying again.',
      ),
      findsNothing,
    );
  });

  testWidgets('a start that fails on Train says so and can be retried', (
    tester,
  ) async {
    final days = TestDayRepository();
    final workouts = _HeldOwnStart(days)..fail = true;
    final store = _heldStartStore(workouts, days);
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, prayerAmenButton);
    expect(
      find.text(
        'Could not open the workout. Check your workouts before trying again.',
      ),
      findsOneWidget,
    );
    workouts.fail = false;
    await tapVisible(tester, _key('fs-own-start'));
    await _type(tester, _key('fs-own-name'), 'Garage session');
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, prayerAmenButton);
    expect(find.text('GARAGE SESSION'), findsOneWidget);
    expect(workouts.attempts, 2);
  });

  List<ExerciseChoice> choicesFor(
    String equipment, {
    Set<String> inWorkout = const <String>{},
  }) => exerciseChoices(
    <ListedMovement>[
      for (final m in library.movements)
        (
          id: m.id,
          name: library.nameFor(m.id, equipment),
          pattern: m.pattern,
          muscles: m.muscles,
          weightMode: library.weightModeOf(m.id, equipment),
        ),
    ],
    inProgram: movementsOf(library.days),
    inWorkout: inWorkout,
  );

  testWidgets('on a rest day Not now creates no custom workout', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      clock: TestClock(DateTime(2026, 11, 15, 12)),
    );
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await tester.enterText(_key('fs-own-name'), 'Private rest day');
    await tester.pumpAndSettle();
    await tapVisible(tester, _key('fs-own-next'));
    await tapVisible(tester, _key('fs-prayer-not-now'));
    final stored = await tester.runAsync(
      () => app.store.workouts
          .watchSessionsOn(app.ownerId, const LocalDate(2026, 11, 15))
          .first,
    );
    expect(stored, isEmpty);
  });

  Future<AppHarness> namedWorkout(
    WidgetTester tester, {
    LocalStore? store,
    Size? size,
    double textScale = 1,
  }) async {
    final app = await pumpApp(
      tester,
      clock: TestClock(liftingEvening),
      store: store,
      size: size ?? phone,
      textScale: textScale,
    );
    await openTab(tester, 'Train');
    await tapVisible(tester, _key('fs-own-start'));
    await tester.enterText(_key('fs-own-name'), 'Garage session');
    await tester.pumpAndSettle();
    await tapVisible(tester, _key('fs-own-next'));
    expect(prayerAmenButton, findsOneWidget);
    expect(await app.savedSession(tester, _monday), isNull);
    await tapVisible(tester, prayerAmenButton);
    expect(find.text('GARAGE SESSION'), findsOneWidget);
    return app;
  }

  testWidgets('a typed exercise keeps its mode and sets only for the same ID', (
    tester,
  ) async {
    final app = await namedWorkout(tester);
    await _openSheet(tester);
    final typed = _key('fs-add-typed');
    final back = _key('fs-add-exercise-back');
    final toggle = _key('fs-typed-load');
    String sets() => tester
        .widget<EditableText>(
          find.descendant(of: _setsBox, matching: find.byType(EditableText)),
        )
        .controller
        .text;

    await _type(tester, _search, 'Suitcase march');
    await tapVisible(tester, typed);
    await tapVisible(tester, toggle);
    await _type(tester, _setsBox, '5');
    await tapVisible(tester, back);
    await _type(tester, _search, 'Suitcase March');
    await tapVisible(tester, typed);
    expect(tester.widget<FsButton>(toggle).label, 'Use a load');
    expect(sets(), '5');
    await tapVisible(tester, back);
    await _type(tester, _search, 'Heel slide');
    await tapVisible(tester, typed);
    expect(tester.widget<FsButton>(toggle).label, 'Use bodyweight');
    expect(sets(), '3');
    await tapVisible(tester, toggle);
    await tapVisible(tester, back);
    await tapVisible(tester, typed);
    await tapVisible(tester, _add);
    final sessions = await tester.runAsync(
      () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
    );
    expect(sessions!.single.exercises.single.weightMode, WeightMode.optional);
  });

  for (final shared in [false, true]) {
    testWidgets(
      'store replacement scrubs a covered exercise picker and refuses its '
      'callback with ${shared ? "different owners in a shared repository" : "the same owner and session ID"}',
      (tester) async {
        final app = await namedWorkout(tester);
        final first = app.store;
        final replacement = shared
            ? LocalStore(
                ownerId: 'next-owner',
                days: first.days,
                journal: first.journal,
                settings: first.settings,
                workouts: first.workouts,
                close: first.close,
              )
            : testStore();
        final oldSession = (await tester.runAsync(
          () => first.workouts.watchSessionsOn(first.ownerId, _monday).first,
        ))!.single;
        final nextSession = (await tester.runAsync(
          () => _seedOwn(
            replacement,
            shared ? 'another' : oldSession.id,
            'Another workout',
            liftingEvening,
          ),
        ))!;
        await _openSheet(tester);
        await _type(tester, _search, 'Private exercise draft');
        await tapVisible(tester, _key('fs-add-typed'));
        final submit = tester
            .widget<AddExerciseSheet>(find.byType(AddExerciseSheet))
            .onAdd;
        final choice = ExerciseChoice(
          movementId: 'own:private exercise draft',
          name: 'Private exercise draft',
          detail: 'Private exercise',
          weightMode: WeightMode.optional,
          inWorkout: false,
        );
        unawaited(
          showDialog<void>(
            context: tester.element(_form),
            builder: (_) => const AlertDialog(title: Text('Covering dialog')),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          await submit(choice: choice, sets: 3, reps: 10, restSeconds: 90),
          ExerciseAdd.refused,
        );
        await pumpApp(
          tester,
          store: replacement,
          clock: TestClock(liftingEvening),
        );
        expect(find.text('Covering dialog'), findsOneWidget);
        expect(
          find.byType(AddExerciseSheet, skipOffstage: false),
          findsNothing,
        );
        expect(
          find.textContaining('PRIVATE EXERCISE DRAFT', skipOffstage: false),
          findsNothing,
        );
        expect(
          await submit(choice: choice, sets: 3, reps: 10, restSeconds: 90),
          ExerciseAdd.refused,
        );
        await systemBack(tester);
        expect(_sheet, findsNothing);
        expect(
          (await first.workouts.readSessionById(oldSession.id))!.exercises,
          isEmpty,
        );
        expect(
          (await replacement.workouts.readSessionById(
            nextSession.id,
          ))!.exercises,
          isEmpty,
        );
        if (shared) {
          final container = ProviderScope.containerOf(
            tester.element(find.byType(WorkoutPage)),
          );
          final model = container.read(
            workoutViewModelProvider(
              WorkoutKey(_monday, oldSession.id),
            ).notifier,
          );
          expect(
            await model.addExercise(
              oldSession,
              store: replacement,
              choice: choice,
              sets: 3,
              reps: 10,
              restSeconds: 90,
            ),
            ExerciseAdd.refused,
          );
        }
      },
    );
  }

  testWidgets(
    'an exercise queued before a same-owner store change is refused',
    (tester) async {
      final app = await namedWorkout(tester);
      await _openSheet(tester);
      await _type(tester, _search, 'Queued exercise');
      await tapVisible(tester, _key('fs-add-typed'));
      final container = ProviderScope.containerOf(tester.element(_form));
      final gate = Completer<void>();
      final waiting = container
          .read(workoutWritesProvider)
          .add(_monday, () => gate.future);
      try {
        await tapVisible(tester, _add);
        await pumpApp(
          tester,
          store: testStore(),
          clock: TestClock(liftingEvening),
        );
        expect(
          find.byType(AddExerciseSheet, skipOffstage: false),
          findsNothing,
        );
      } finally {
        gate.complete();
      }
      await waiting;
      await tester.pumpAndSettle();
      final sessions = await tester.runAsync(
        () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
      );
      expect(sessions!.single.exercises, isEmpty);
    },
  );

  testWidgets('a same-owner store clears the previous workout selected by ID', (
    tester,
  ) async {
    final first = testStore();
    await tester.runAsync(
      () => first.workouts.seedSession(
        newSession(
          'private',
          liftingEvening,
          owner: first.ownerId,
          exercises: [
            exercise('private-lift', position: 0, movementId: 'Private lift'),
          ],
        ),
      ),
    );
    await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    expect(find.textContaining('Private lift'), findsWidgets);
    final replacement = _storeWithFailingPlan();
    (replacement.workouts as _FailingPlanRepository).failPlanReads = true;
    await pumpApp(tester, store: replacement, clock: TestClock(liftingEvening));
    expect(
      find.textContaining('Private lift', skipOffstage: false),
      findsNothing,
    );
    expect(find.text('This workout is not on this phone.'), findsOneWidget);
  });

  testWidgets('a replacement plan failure clears a workout started by day', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await _openSheet(tester);
    expect(_search, findsOneWidget);
    final replacement = _storeWithFailingPlan();
    (replacement.workouts as _FailingPlanRepository).failPlanReads = true;
    await pumpApp(tester, store: replacement, clock: TestClock(liftingEvening));
    expect(_search, findsNothing);
    expect(find.text('This workout could not be loaded.'), findsOneWidget);
  });

  for (final partial in [false, true]) {
    testWidgets('store replacement scrubs private names from the covered '
        '${partial ? "Fix it" : "Finish anyway"} dialog', (tester) async {
      final app = await namedWorkout(tester);
      await _openSheet(tester);
      await _type(tester, _search, 'Private suitcase march');
      await tapVisible(tester, _key('fs-add-typed'));
      await tapVisible(tester, _add);
      if (partial) await typeNumber(tester, repsField(0, 0), '8');
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tapVisible(tester, finishWorkoutButton);
      final button = _key(partial ? 'fs-finish-fix' : 'fs-finish-anyway');
      expect(button, findsOneWidget);
      final privateIssue = find.textContaining(
        RegExp('• .*Private suitcase march', caseSensitive: false),
        skipOffstage: false,
      );
      expect(privateIssue, findsWidgets);
      unawaited(
        showDialog<void>(
          context: tester.element(button),
          builder: (_) => const AlertDialog(title: Text('Covering dialog')),
        ),
      );
      await tester.pumpAndSettle();
      await pumpApp(
        tester,
        store: testStore(),
        clock: TestClock(liftingEvening),
      );
      expect(find.text('Covering dialog'), findsOneWidget);
      expect(privateIssue, findsNothing);
      await systemBack(tester);
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      final saved = await tester.runAsync(
        () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
      );
      expect(saved!.single.finished, isFalse);
    });
  }

  testWidgets('a journal prompt does not copy a personal workout name', (
    tester,
  ) async {
    final app = await namedWorkout(tester);
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tapVisible(tester, finishWorkoutButton);
    await tapVisible(tester, _key('fs-finish-anyway'));
    final write = _key('fs-workout-write-about');
    await showOnWorkoutPage(tester, write);
    await tapVisible(tester, write);

    const prompt = 'Workout, Mon, Nov 9: My own workout';
    expect(find.text(prompt), findsOneWidget);
    expect(find.textContaining('Garage session'), findsNothing);
    await typeInto(tester, entryBox, 'Kept a steady pace.');
    await tapVisible(tester, entrySave);
    final entry = (await app.savedJournal(tester)).single;
    expect(entry.prompt, prompt);
    expect(entry.text, 'Kept a steady pace.');
    final saved = await tester.runAsync(
      () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
    );
    expect(saved!.single.title, 'Garage session');
  });

  testWidgets('an empty personal workout stays open until he confirms Finish', (
    tester,
  ) async {
    final app = await namedWorkout(tester);
    Future<WorkoutSession> stored() async => (await tester.runAsync(
      () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
    ))!.single;
    Future<void> ask() async {
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tapVisible(tester, finishWorkoutButton);
      expect(find.text('FINISH AN EMPTY WORKOUT?'), findsOneWidget);
    }

    await ask();
    await tapVisible(tester, _key('fs-finish-back'));
    expect((await stored()).finished, isFalse);
    expect(_open, findsOneWidget);
    await ask();
    await tapVisible(tester, _key('fs-finish-anyway'));
    expect(lockedSummary, findsOneWidget);
    final saved = await stored();
    expect(saved.finished, isTrue);
    expect(saved.exercises, isEmpty);
    expect(saved.sendState, isNull);
    expect(await app.savedSession(tester, _monday), isNull);
  });

  testWidgets(
    'a named workout accepts a private lift and leaves the plan available',
    (tester) async {
      final app = await namedWorkout(tester);
      await _openSheet(tester);
      await tester.enterText(_search, 'Suitcase march');
      await tester.pumpAndSettle();
      await tapVisible(tester, _key('fs-add-typed'));
      await tapVisible(tester, _add);
      await typeNumber(tester, repsField(0, 0), '8');
      await typeNumber(tester, weightField(0, 0), '12');
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tapVisible(tester, finishWorkoutButton);
      await tapVisible(tester, _key('fs-finish-anyway'));
      expect(lockedSummary, findsOneWidget);
      final stored = await tester.runAsync(
        () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
      );
      expect(stored!.single.isOwn, isTrue);
      expect(stored.single.sendState, isNull);
      expect(stored.single.exercises.single.movementId, 'own:suitcase march');
      expect(stored.single.totals.volumeLb, 96);
      expect(await app.savedSession(tester, _monday), isNull);
      await systemBack(tester);
      await tester.pumpAndSettle();
      await tapVisible(tester, trainTodayRow);
      await startWorkout(tester);
      expect((await app.savedSession(tester, _monday))!.isOwn, isFalse);
    },
  );

  testWidgets('discarding an unfinished named workout needs confirmation', (
    tester,
  ) async {
    final app = await namedWorkout(tester);
    await systemBack(tester);
    await tester.pumpAndSettle();
    final stored = await tester.runAsync(
      () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
    );
    final discard = _key('fs-own-discard-${stored!.single.id}');
    await tapVisible(tester, discard);
    await tapVisible(tester, _key('fs-discard-keep'));
    expect(discard, findsOneWidget);
    await tapVisible(tester, discard);
    await tapVisible(tester, _key('fs-discard-confirm'));
    expect(discard, findsNothing);
    expect(find.text('Garage session'), findsNothing);
  });

  for (final outsideWeek in [false, true]) {
    testWidgets(
      'each open personal workout can be discarded ${outsideWeek ? 'outside this week' : 'after midnight on the same starting day'}',
      (tester) async {
        final today = outsideWeek
            ? DateTime(2026, 11, 16)
            : DateTime(2026, 11, 10);
        final lastStart = outsideWeek
            ? DateTime(2026, 11, 15, 23)
            : liftingEvening;
        final store = testStore();
        final workouts = store.workouts;
        final owner = store.ownerId;
        final plan = WorkoutPlan.startingFor(_monday);
        final (first, second, finished, other) = (await tester.runAsync(
          () async {
            await workouts.savePlan(owner, plan);
            await workouts.seedSession(
              newSession('planned', liftingEvening, owner: owner),
            );
            final first = await _seedOwn(
              store,
              'first',
              'First personal',
              liftingEvening.subtract(const Duration(hours: 1)),
            );
            final second = await _seedOwn(
              store,
              'second',
              'Second personal',
              lastStart,
            );
            final finished = await _seedOwn(
              store,
              'finished',
              'Finished personal',
              today,
            );
            await workouts.finishSession(
              finished.id,
              today.add(const Duration(minutes: 10)),
            );
            final other = await _seedOwn(
              store,
              'other',
              'Other owner personal',
              lastStart,
              owner: 'another-owner',
            );
            return (first, second, finished, other);
          },
        ))!;
        await pumpApp(
          tester,
          store: store,
          clock: TestClock(today.add(const Duration(hours: 8))),
        );
        await openTab(tester, 'Train');

        expect(_key('fs-own-discard-${first.id}'), findsOneWidget);
        expect(find.text('First personal'), findsOneWidget);
        expect(find.text('Second personal'), findsOneWidget);
        expect(find.text('Finished personal'), findsOneWidget);
        expect(find.text('Other owner personal'), findsNothing);
        expect(_key('fs-own-discard-${finished.id}'), findsNothing);
        expect(_key('fs-week-workout-${finished.id}'), findsNothing);
        await tapVisible(tester, _key('fs-own-${first.id}'));
        expect(find.text('FIRST PERSONAL'), findsOneWidget);
        await systemBack(tester);
        await tester.pumpAndSettle();
        final discard = _key('fs-own-discard-${first.id}');
        await tapVisible(tester, discard);
        expect(
          find.textContaining('First personal, started on'),
          findsOneWidget,
        );
        await tapVisible(tester, _key('fs-discard-keep'));
        expect(discard, findsOneWidget);
        await tapVisible(tester, discard);
        await tapVisible(tester, _key('fs-discard-confirm'));
        expect(find.text('First personal'), findsNothing);
        expect(find.text('Second personal'), findsOneWidget);
        await tester.runAsync(() async {
          expect(await workouts.readSessionById(first.id), isNull);
          expect(
            (await workouts.readSessionById(second.id))!.finished,
            isFalse,
          );
          expect(
            (await workouts.readSessionById(finished.id))!.finished,
            isTrue,
          );
          expect(
            (await workouts.readSessionById(other.id))!.ownerId,
            other.ownerId,
          );
          expect(
            (await workouts.readSessionById('planned'))!.finished,
            isFalse,
          );
          expect(await workouts.readPlan(owner), plan);
        });
      },
    );
  }

  testWidgets(
    'a personal workout finished while the discard dialog is open stays saved',
    (tester) async {
      final store = testStore();
      final (first, second) = (await tester.runAsync(() async {
        final first = await _seedOwn(
          store,
          'first',
          'First personal',
          liftingEvening,
        );
        final second = await _seedOwn(
          store,
          'second',
          'Second personal',
          liftingEvening.add(const Duration(hours: 1)),
        );
        return (first, second);
      }))!;
      final now = liftingEvening.add(const Duration(days: 1));
      await pumpApp(tester, store: store, clock: TestClock(now));
      await openTab(tester, 'Train');
      await tapVisible(tester, _key('fs-own-discard-${first.id}'));
      await tester.runAsync(() => store.workouts.finishSession(first.id, now));
      await tester.pumpAndSettle();
      await tapVisible(tester, _key('fs-discard-confirm'));
      expect(
        find.text('This workout was finished first, so it was kept.'),
        findsOneWidget,
      );
      expect(_key('fs-own-discard-${first.id}'), findsNothing);
      await tester.runAsync(() async {
        expect(
          (await store.workouts.readSessionById(first.id))!.finished,
          isTrue,
        );
        expect(
          (await store.workouts.readSessionById(second.id))!.finished,
          isFalse,
        );
      });
    },
  );

  testWidgets(
    'Train keeps personal workouts accessible when the plan read fails on cold start',
    (tester) async {
      final store = _storeWithFailingPlan();
      final workouts = store.workouts as _FailingPlanRepository;
      final plan = WorkoutPlan.startingFor(_monday);
      final (previous, today) = (await tester.runAsync(() async {
        await workouts.savePlan(store.ownerId, plan);
        final previous = await _seedOwn(
          store,
          'previous',
          'Yesterday personal',
          liftingEvening.subtract(const Duration(days: 1)),
        );
        final today = await _seedOwn(
          store,
          'today',
          'Today personal',
          liftingEvening,
        );
        return (previous, today);
      }))!;
      workouts.failPlanReads = true;
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      await openTab(tester, 'Train');
      final planError = find.text('Your plan could not be loaded.');
      final retry = find.byWidgetPredicate(
        (widget) => widget is FsButton && widget.label == 'Try again',
      );
      expect(planError, findsOneWidget);
      expect(trainTodayRow, findsNothing);
      expect(_key('fs-own-${previous.id}'), findsOneWidget);
      await tapVisible(tester, _key('fs-own-${today.id}'));
      expect(find.text('TODAY PERSONAL'), findsOneWidget);
      await systemBack(tester);
      await tester.pumpAndSettle();
      await tapVisible(tester, retry);
      expect(planError, findsOneWidget);
      expect(_key('fs-own-${today.id}'), findsOneWidget);

      await tapVisible(tester, _key('fs-own-start'));
      await _type(tester, _key('fs-own-name'), 'New personal');
      await tapVisible(tester, _key('fs-own-next'));
      await tapVisible(tester, prayerAmenButton);
      expect(find.text('NEW PERSONAL'), findsOneWidget);
      await systemBack(tester);
      await tester.pumpAndSettle();

      workouts.failPlanReads = false;
      await tapVisible(tester, retry);
      expect(planError, findsNothing);
      expect(trainTodayRow, findsOneWidget);
      expect(find.text('Today personal'), findsOneWidget);
      expect(find.text('Yesterday personal'), findsOneWidget);
      expect(find.text('New personal'), findsOneWidget);
      expect(
        await tester.runAsync(() => workouts.readPlan(store.ownerId)),
        plan,
      );
    },
  );

  testWidgets(
    'workout and exercise names explain the same limit for combined emoji',
    (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      // One visible emoji made up of four Unicode code points.
      const emoji = '\u{1F469}\u{1F3FD}\u200D\u{1F4BB}';
      final over = 'a' * 77 + emoji;
      final fits = 'a' * 76 + emoji;
      final error = find.text(
        'Use at most 80 characters. Some symbols count more than once.',
      );
      final nameField = _key('fs-own-name');
      await openTab(tester, 'Train');
      await tapVisible(tester, _key('fs-own-start'));
      await _type(tester, nameField, over);
      expect(error, findsOneWidget);
      expect(tester.widget<FsButton>(_key('fs-own-next')).onPressed, isNull);
      final pasted = 'a' * 85 + emoji;
      await _type(tester, nameField, pasted);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        pasted,
      );
      await _type(tester, nameField, fits);
      expect(error, findsNothing);
      await tapVisible(tester, _key('fs-own-next'));
      await tapVisible(tester, prayerAmenButton);
      await _openSheet(tester);
      await _type(tester, _search, over);
      expect(error, findsOneWidget);
      expect(_key('fs-add-typed'), findsNothing);
      await _type(tester, _search, pasted);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        pasted,
      );
      expect(_key('fs-add-typed'), findsNothing);
      await _type(tester, _search, fits);
      expect(error, findsNothing);
      await tapVisible(tester, _key('fs-add-typed'));
      await tapVisible(tester, _add);
      final stored = await tester.runAsync(
        () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
      );
      expect(stored!.single.title, fits);
      expect(stored.single.exercises.single.name, fits);
    },
  );

  testWidgets('a plan read error still allows a typed private lift', (
    tester,
  ) async {
    final app = await namedWorkout(tester, store: _storeWithFailingPlan());
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WorkoutPage)),
    );
    final workouts = app.store.workouts as _FailingPlanRepository;
    final planBefore = await tester.runAsync(
      () => workouts.readPlan(app.ownerId),
    );
    expect(planBefore, isNotNull);
    workouts.failPlanReads = true;
    container.invalidate(workoutPlanProvider);
    await _openSheet(tester);
    expect(_sheet, findsOneWidget);
    expect(
      find.text('The library list is unavailable. You can still type a name.'),
      findsOneWidget,
    );
    await _type(tester, _search, 'Sled push');
    await tapVisible(tester, _key('fs-add-typed'));
    await tapVisible(tester, _add);
    final stored = await tester.runAsync(
      () => workouts.watchSessionsOn(app.ownerId, _monday).first,
    );
    expect(stored!.single.isOwn, isTrue);
    expect(stored.single.exercises.single.movementId, 'own:sled push');
    workouts.failPlanReads = false;
    expect(
      await tester.runAsync(() => workouts.readPlan(app.ownerId)),
      planBefore,
    );
  });

  testWidgets('a plan read error still blocks the planned exercise picker', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      clock: TestClock(liftingEvening),
      store: _storeWithFailingPlan(),
    );
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WorkoutPage)),
    );
    (app.store.workouts as _FailingPlanRepository).failPlanReads = true;
    final plan = container.listen(workoutPlanProvider, (_, _) {});
    addTearDown(plan.close);
    container.invalidate(workoutPlanProvider);
    await tester.pumpAndSettle();
    expect(container.read(workoutPlanProvider).hasError, isTrue);
    await _openSheet(tester);
    expect(_sheet, findsNothing);
    final error = find.text(
      'The exercise list could not be loaded. Try again.',
    );
    final dismiss = _key('fs-dismiss-exercise-list-error');
    await showOnWorkoutPage(tester, error);
    expect(error, findsOneWidget);
    expect(_saveFailed, findsNothing);
    await tapVisible(tester, dismiss);
    expect(error, findsNothing);
    expect(_saveFailed, findsNothing);
    await _openSheet(tester);
    expect(error, findsOneWidget);
    // A new tap must recover without any external refresh of the failed plan.
    (app.store.workouts as _FailingPlanRepository).failPlanReads = false;
    expect(container.read(workoutPlanProvider).hasError, isTrue);
    await _openSheet(tester);
    expect(_sheet, findsOneWidget);
    expect(error, findsNothing);
  });

  test(
    'a superset still labels its plan lifts on disk after moving an added lift',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'fs-added-superset-',
      );
      addTearDown(() => folder.delete(recursive: true));
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      try {
        await first.workouts.seedSession(
          newSession('pair', liftingEvening, owner: owner, superset: [0, 1]),
        );
        expect(
          await first.workouts.addExercise(
            'pair',
            exercise('curl', position: 2, movementId: 'Barbell Curl'),
            ownerId: owner,
          ),
          isTrue,
        );
        expect(
          await first.workouts.reorderExercises('pair', [
            'curl',
            'pair-squat',
            'pair-plank',
          ]),
          isTrue,
        );
      } finally {
        await first.close();
      }
      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      final session = (await reopened.workouts.readSession(owner, _monday))!;
      expect(session.exercises.map((exercise) => exercise.id), [
        'curl',
        'pair-squat',
        'pair-plank',
      ]);
      expect(session.supersetLabels, [null, 'A1', 'A2']);
    },
  );

  group('the list', () {
    testWidgets(
      'exact library name precedes the private option at phone size',
      (tester) async {
        final app = await namedWorkout(tester, size: const Size(390, 844));
        await _openSheet(tester);
        await _type(tester, _search, 'Goblet Squat');
        final library = _choice('Goblet Squat');
        final custom = _key('fs-add-typed');
        expect(
          tester.getTopLeft(library).dy,
          lessThan(tester.getTopLeft(custom).dy),
        );
        expect(
          tester.widget<FsChevronRow>(custom).subtitle,
          contains('Private exercise'),
        );
        await tapVisible(tester, library);
        await tapVisible(tester, _add);
        final sessions = await tester.runAsync(
          () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
        );
        expect(sessions!.single.exercises.single.movementId, 'Goblet Squat');
        expect(sessions.single.sendState, isNull);
      },
    );

    testWidgets('display name Wall Sit precedes the canonical movement match', (
      tester,
    ) async {
      final picked = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: FsTheme.dark,
          home: AddExerciseSheet(
            choices: choicesFor('Bodyweight Only'),
            privateIds: const {},
            onAdd:
                ({
                  required choice,
                  required sets,
                  required reps,
                  required restSeconds,
                }) async {
                  picked.add(choice.movementId);
                  return ExerciseAdd.refused;
                },
          ),
        ),
      );
      await _type(tester, _search, 'Wall Sit');
      final display = _choice('Leg Press');
      final canonical = _choice('Wall Sit');
      expect(tester.widget<FsChevronRow>(display).title, 'Wall Sit');
      expect(
        tester.widget<FsChevronRow>(canonical).title,
        'Bodyweight Wall Sit',
      );
      expect(
        tester.getTopLeft(display).dy,
        lessThan(tester.getTopLeft(canonical).dy),
      );
      await tapVisible(tester, display);
      await tapVisible(tester, _add);
      await tapVisible(tester, _key('fs-add-exercise-back'));
      await tapVisible(tester, canonical);
      await tapVisible(tester, _add);
      expect(picked, ['Leg Press', 'Wall Sit']);
    });

    testWidgets('keyboard Search skips an unavailable private duplicate', (
      tester,
    ) async {
      await namedWorkout(tester);
      await _openSheet(tester);
      await _type(tester, _search, 'pullup');
      await tapVisible(tester, _key('fs-add-typed'));
      await tapVisible(tester, _add);
      await _openSheet(tester);
      await _type(tester, _search, 'pullup');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final private = _key('fs-add-typed');
      expect(tester.widget<FsChevronRow>(private).onTap, isNull);
      expect(
        tester.widget<FsChevronRow>(private).subtitle,
        contains('Already in this workout'),
      );
      final library = _choice('Pull-Up');
      final title = find.descendant(
        of: library,
        matching: find.text('Pull-Up'),
      );
      expect(title.hitTestable(), findsOneWidget);
      expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
      expect(_form, findsNothing);
    });

    testWidgets('keyboard Search exposes results without choosing a lift', (
      tester,
    ) async {
      final app = await namedWorkout(tester);
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      await tester.pumpAndSettle();
      await _openSheet(tester);
      await tapVisible(tester, _search);
      await _type(tester, _search, 'Goblet Squat');
      final scrollable = find
          .descendant(
            of: _key('fs-add-exercise-list'),
            matching: find.byType(Scrollable),
          )
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      final before = position.pixels;
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(before));
      expect(_choice('Goblet Squat').hitTestable(), findsOneWidget);
      expect(_form, findsNothing);
      final title = find.descendant(
        of: _choice('Goblet Squat'),
        matching: find.text('Dumbbell Goblet Squat'),
      );
      expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
      final sessions = await tester.runAsync(
        () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
      );
      expect(sessions!.single.exercises, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final privateTitle = find.descendant(
        of: _key('fs-add-typed'),
        matching: find.text('Goblet Squat'),
      );
      expect(Focus.of(tester.element(privateTitle)).hasPrimaryFocus, isTrue);
      expect(_form, findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_form, findsOneWidget);
    });

    testWidgets('keyboard can clear a search without picking a lift', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final before = (await _stored(app, tester)).length;
      await _openSheet(tester);
      await _type(tester, _search, 'GobletSquat');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_search).controller!.text, isEmpty);
      expect(find.byTooltip('Clear exercise search'), findsNothing);
      expect(_form, findsNothing);
      expect(await _stored(app, tester), hasLength(before));
    });

    test(
      'partial words, symbols and separate labels keep their boundaries',
      () {
        final press = ExerciseChoice(
          movementId: 'press',
          name: 'Side Press',
          aliases: ['Over-Head Raise', 'Shoulders', '#2 + 3'],
          detail: '',
          weightMode: WeightMode.required,
          inWorkout: false,
        );
        final rows = [press];
        expect(press.matchesNameExactly('  SIDE   PRESS '), isTrue);
        expect(press.matchesNameExactly('sidepress'), isFalse);
        expect(press.matchesNameExactly('Shoulders'), isFalse);

        for (final query in [
          ' ',
          'head shoulders',
          'sidepress #2',
          'overhe',
          'oVer‑HeAd +',
        ]) {
          expect(ExerciseChoice.matching(rows, query), [press], reason: query);
        }
        for (final query in [
          'raiseShoulders',
          'pressover',
          '---',
          '#3',
          '2+4',
        ]) {
          expect(ExerciseChoice.matching(rows, query), isEmpty, reason: query);
        }
      },
    );

    testWidgets(
      'a personal lift keeps its exact name when a library row also matches',
      (tester) async {
        final app = await namedWorkout(tester);
        await _openSheet(tester);
        await _type(tester, _search, 'Barbell‑Curl');
        expect(_choice('Barbell Curl'), findsOneWidget);
        await tapVisible(tester, _key('fs-add-typed'));
        await tapVisible(tester, _add);
        final sessions = await tester.runAsync(
          () => app.store.workouts.watchSessionsOn(app.ownerId, _monday).first,
        );
        final added = sessions!.single.exercises.single;
        expect(added.name, 'Barbell‑Curl');
        expect(added.movementId, 'own:barbell‑curl');
        expect(sessions.single.sendState, isNull);
        expect(await app.savedSession(tester, _monday), isNull);
      },
    );

    test('spelling variants find the same library movement', () {
      final choices = choicesFor('Full Gym', inWorkout: {'Pull-Up'});
      ExerciseChoice lift(String id) =>
          choices.singleWhere((c) => c.movementId == id);
      final pull = lift('Pull-Up');
      for (final query in [
        'pullup',
        'Pull-Up',
        'up PULL',
        'Pull‑up',
        'pull up',
      ]) {
        expect(pull.matches(query), isTrue, reason: query);
      }
      expect(pull.inWorkout, isTrue);
      expect(lift("Child's Pose").matches('childs pose'), isTrue);
      expect(lift("Child's Pose").matches('Child’s'), isTrue);
      expect(lift("Child's Pose").matches("child's"), isTrue);
      final curl = lift('Barbell Curl');
      expect(curl.matches('arms barbellcurl'), isTrue);
      expect(curl.matches('barbell-curl'), isTrue);
      expect(curl.matches('barbellcurl squat'), isFalse);
      expect(curl.matches('curlbarbell'), isFalse);
      expect(curl.matches('curl#'), isFalse);
      expect(curl.matches('-'), isFalse);
      expect(pull.matches('-'), isTrue);
      expect(pull.matches('pullup +'), isFalse);
      expect(pull.matches('pullup 2'), isFalse);
    });

    testWidgets(
      'clear a failed search then add the library lift by compact name',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        final before = (await _stored(app, tester)).length;
        await _openSheet(tester);
        final clear = find.byTooltip('Clear exercise search');
        expect(clear, findsNothing);
        await _type(tester, _search, 'unknown lift');
        await tapVisible(tester, clear);
        expect(tester.widget<TextField>(_search).controller!.text, isEmpty);
        expect(clear, findsNothing);
        expect(await _stored(app, tester), hasLength(before));
        await _pick(tester, 'barbellcurl', 'Barbell Curl');
        await tapVisible(tester, _add);
        final added = (await _stored(app, tester)).last;
        expect(added.movementId, 'Barbell Curl');
        expect(added.name, library.nameFor('Barbell Curl', 'Full Gym'));
        expect(added.prescription, '3 x 10 (rest 90 sec)');
        await _openSheet(tester);
        expect(tester.widget<TextField>(_search).controller!.text, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    const setups = <String>[
      'Full Gym',
      'Home Gym (Barbell + Dumbbells)',
      'Dumbbells Only',
      'Bodyweight Only',
    ];

    test('for every equipment setup: each name once, sorted, no Rest Day, '
        'and every movement of the library is behind one of them', () {
      for (final setup in setups) {
        final choices = choicesFor(setup);
        final names = <String>[for (final c in choices) c.name];
        expect(names.toSet(), hasLength(names.length), reason: setup);
        expect(
          names,
          <String>[...names]
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
        );
        expect(names, isNot(contains('Rest Day')));
        for (final m in library.movements) {
          if (m.id == 'Rest Day') continue;
          expect(names, contains(library.nameFor(m.id, setup)));
          expect(
            choices.where((c) => c.matches(m.id)),
            isNotEmpty,
            reason: 'a search for ${m.id} finds it with $setup',
          );
        }
      }
    });

    test('movements that share a name are one exercise, added as the one '
        'his program uses', () {
      final goblet = choicesFor(
        'Dumbbells Only',
      ).singleWhere((c) => c.name == 'Dumbbell Goblet Squat');
      expect(goblet.movementId, 'Back Squat');
      expect(goblet.matches('back squat'), isTrue);
      expect(goblet.matches('goblet'), isTrue);
      expect(
        choicesFor(
          'Dumbbells Only',
          inWorkout: <String>{'Goblet Squat'},
        ).singleWhere((c) => c.name == 'Dumbbell Goblet Squat').inWorkout,
        isTrue,
      );
    });

    test('a search looks for every word, in the name, the kind and the '
        'muscles, whatever the letters\' size', () {
      final curl = choicesFor(
        'Full Gym',
      ).singleWhere((c) => c.movementId == 'Barbell Curl');
      expect(curl.matches(''), isTrue);
      expect(curl.matches('CURL  barbell'), isTrue);
      expect(curl.matches('arms curl'), isTrue);
      expect(curl.matches('barbell squat'), isFalse);
    });
  });

  test('what he picks is written as the program writes it, and read back '
      'as he picked it', () {
    for (final (sets, reps, rest) in <(int, int, int)>[
      (1, 1, 15),
      (3, 10, 90),
      (12, 999, 600),
    ]) {
      final text = addedPrescription(sets: sets, reps: reps, restSeconds: rest);
      expect(parseSets(text)!.targets, List<String>.filled(sets, '$reps'));
      expect(parseSets(text)!.measure, SetMeasure.reps);
      expect(restBaseFor(text), rest);
      expect(isSupersetFirst(text), isFalse);
    }
  });

  group('adding an exercise', () {
    testWidgets('from the search to the workout: it stands last, marked '
        '"Added by you", stored with what he picked', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      expect(_open, findsNothing, reason: 'not before the workout starts');
      await startWorkout(tester);
      final before = (await _stored(app, tester)).length;

      await _openSheet(tester);
      expect(_sheet, findsOneWidget);
      expect(find.text(addedExerciseNotCheckedNotice), findsOneWidget);
      await _pick(tester, 'barbell curl', 'Barbell Curl');
      expect(_form, findsOneWidget);
      expect(find.text(addedExerciseNotCheckedNotice), findsOneWidget);
      await _type(tester, _setsBox, '4');
      await _type(tester, _repsBox, '12');
      await _type(tester, _restBox, '60');
      await tapVisible(tester, _add);

      expect(_sheet, findsNothing);
      final exercises = await _stored(app, tester);
      expect(exercises, hasLength(before + 1));
      final curl = exercises.last;
      expect(curl.added, isTrue);
      expect(curl.movementId, 'Barbell Curl');
      expect(curl.name, library.nameFor('Barbell Curl', 'Full Gym'));
      expect(curl.weightMode, WeightMode.required);
      expect(curl.prescription, '4 x 12 (rest 60 sec)');
      expect(curl.sets, hasLength(4));
      expect(curl.restBaseSeconds, 60);

      await showOnWorkoutPage(tester, _key('fs-added-by-you-$before'));
      expect(find.text('ADDED BY YOU'), findsOneWidget);
      expect(find.text('4 x 12 (rest 60 sec)'), findsOneWidget);
      // It is logged like any other.
      await typeNumber(tester, repsField(before, 0), '12');
      await typeNumber(tester, weightField(before, 0), '60');
      final logged = (await _stored(app, tester)).last;
      expect(logged.isLogged(logged.sets.first), isTrue);
      expect(_saveFailed, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an exercise already in the workout says so and cannot be '
        'picked', (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openSheet(tester);
      await tester.enterText(_search, 'back squat');
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: _choice('Back Squat'),
          matching: find.text('In this workout already'),
        ),
        findsOneWidget,
      );
      await tester.tap(_choice('Back Squat'));
      await tester.pumpAndSettle();
      expect(_form, findsNothing);
    });

    testWidgets('a search that finds nothing says so, and Close leaves the '
        'workout as it was', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final before = (await _stored(app, tester)).length;
      await _openSheet(tester);
      await tester.enterText(_search, 'zzz');
      await tester.pumpAndSettle();
      expect(_key('fs-add-exercise-none'), findsOneWidget);

      await tester.tap(_key('fs-add-exercise-close'));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(await _stored(app, tester), hasLength(before));
      // Finish and Add exercise work again.
      expect(tester.widget<FsButton>(_open).onPressed, isNotNull);
    });

    testWidgets('Android back goes from the boxes to the list, with the '
        'search as he left it, and from the list to the workout', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openSheet(tester);
      await _pick(tester, 'curl', 'Barbell Curl');

      await systemBack(tester);
      expect(_form, findsNothing);
      expect(_sheet, findsOneWidget);
      // Where he was in the list, and what he searched for above it.
      expect(_choice('Barbell Curl'), findsOneWidget);
      await tester.ensureVisible(_choice('Barbell Curl'));
      tester
          .state<ScrollableState>(
            find
                .descendant(of: _sheet, matching: find.byType(Scrollable))
                .first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_search).controller!.text, 'curl');

      await systemBack(tester);
      expect(_sheet, findsNothing);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(workoutClock, findsOneWidget);
    });

    testWidgets('a number missing or out of range is said under its box, '
        'and nothing is added until it is right', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final before = (await _stored(app, tester)).length;
      await _openSheet(tester);
      await _pick(tester, 'barbell curl', 'Barbell Curl');
      await _type(tester, _setsBox, '13');
      await _type(tester, _repsBox, '');
      await _type(tester, _restBox, '10');
      expect(_key('fs-add-exercise-sets-problem'), findsNothing);

      await tapVisible(tester, _add);
      expect(find.text('Enter 1 to 12 sets.'), findsOneWidget);
      expect(find.text('Enter at least 1 rep.'), findsOneWidget);
      expect(find.text('Enter 15 to 600 seconds.'), findsOneWidget);
      expect(await _stored(app, tester), hasLength(before));

      await _type(tester, _setsBox, '12');
      await _type(tester, _repsBox, '1');
      await _type(tester, _restBox, '600');
      expect(find.textContaining('Enter '), findsNothing);
      await tapVisible(tester, _add);
      expect(_sheet, findsNothing);
      expect((await _stored(app, tester)).last.sets, hasLength(12));
    });

    testWidgets('a save that fails keeps the sheet open with what he '
        'picked; trying again adds it once', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final before = (await _stored(app, tester)).length;
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openSheet(tester);
      await _pick(tester, 'barbell curl', 'Barbell Curl');
      await _type(tester, _repsBox, '8');

      workouts.failNextWrite = true;
      await tapVisible(tester, _add);
      expect(_sheet, findsOneWidget);
      expect(
        find.descendant(
          of: _form,
          matching: find.text(addExerciseFailedNotice),
        ),
        findsOneWidget,
      );
      expect(await _stored(app, tester), hasLength(before));

      await tapVisible(tester, _add);
      expect(_sheet, findsNothing);
      final exercises = await _stored(app, tester);
      expect(exercises, hasLength(before + 1));
      expect(exercises.last.prescription, '3 x 8 (rest 90 sec)');
      expect(_saveFailed, findsNothing);
    });

    testWidgets('while it is being stored the sheet stays, takes no second '
        'tap, and Android back does nothing', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final before = (await _stored(app, tester)).length;
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openSheet(tester);
      await _pick(tester, 'barbell curl', 'Barbell Curl');

      workouts.hold();
      await tapVisible(tester, _add);
      expect(tester.widget<FsButton>(_add).onPressed, isNull);
      await systemBack(tester);
      expect(_form, findsOneWidget);

      workouts.release();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(await _stored(app, tester), hasLength(before + 1));
    });

    testWidgets(
      'a save that completes under another dialog closes only the picker',
      (tester) async {
        final app = await namedWorkout(tester);
        await _openSheet(tester);
        await _type(tester, _search, 'Suitcase march');
        await tapVisible(tester, _key('fs-add-typed'));
        final workouts = app.store.workouts as TestWorkoutRepository;
        workouts.hold();
        try {
          await tapVisible(tester, _add);
          unawaited(
            showDialog<void>(
              context: tester.element(_form),
              builder: (_) => const AlertDialog(title: Text('Covering dialog')),
            ),
          );
          await tester.pumpAndSettle();
        } finally {
          workouts.release();
        }
        await tester.pumpAndSettle();
        expect(find.text('Covering dialog'), findsOneWidget);
        expect(
          find.byType(AddExerciseSheet, skipOffstage: false),
          findsNothing,
        );
        final sessions = await tester.runAsync(
          () => workouts.watchSessionsOn(app.ownerId, _monday).first,
        );
        expect(
          sessions!.single.exercises.single.movementId,
          'own:suitcase march',
        );
      },
    );

    testWidgets('the workout finished elsewhere while the sheet was open: '
        'the sheet says it was not added', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final session = (await app.savedSession(tester, _monday))!;
      await _openSheet(tester);
      await _pick(tester, 'barbell curl', 'Barbell Curl');
      await tester.runAsync(
        () => app.store.workouts.finishSession(session.id, liftingEvening),
      );
      await tester.pumpAndSettle();

      await tapVisible(tester, _add);
      expect(
        find.descendant(
          of: _notice,
          matching: find.text(addExerciseRefusedNotice),
          matchRoot: true,
        ),
        findsOneWidget,
      );
      expect(await _stored(app, tester), hasLength(session.exercises.length));
    });

    testWidgets('"last time" of the exercise he added is there at once', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      final workouts = app.store.workouts;
      await tester.runAsync(() async {
        await workouts.seedSession(
          newSession(
            'prior',
            DateTime(2026, 11, 2, 18),
            owner: app.store.ownerId,
            exercises: <SessionExercise>[
              exercise(
                'old-curl',
                position: 0,
                movementId: 'Barbell Curl',
                prescription: '3 x 10 (rest 90 sec)',
              ),
            ],
          ),
        );
        await workouts.setReps('old-curl-s0', 9);
        await workouts.setWeight('old-curl-s0', 55);
        await workouts.finishSession('prior', DateTime(2026, 11, 2, 19));
      });
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openSheet(tester);
      await _pick(tester, 'barbell curl', 'Barbell Curl');
      await tapVisible(tester, _add);

      final index = (await _stored(app, tester)).length - 1;
      await showOnWorkoutPage(tester, _key('fs-last-$index-0'));
      expect(find.text('55×9'), findsOneWidget);
      expect(
        find.text('55 lb × 9 reps on your last working set'),
        findsOneWidget,
      );
    });
  });

  group('removing an exercise he added', () {
    Future<LocalStore> matchingStore(WidgetTester tester) async {
      final store = testStore();
      await tester.runAsync(() async {
        await store.workouts.seedSession(
          newSession('pair', liftingEvening, owner: store.ownerId),
        );
        expect(
          await store.workouts.addExercise(
            'pair',
            exercise('curl', position: 2, movementId: 'Barbell Curl'),
            ownerId: store.ownerId,
          ),
          isTrue,
        );
      });
      return store;
    }

    Future<VoidCallback> openRemoval(
      WidgetTester tester,
      LocalStore store,
    ) async {
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, _removeExercise(2));
      return tester.widget<FsButton>(_removeExercise(2)).onPressed!;
    }

    testWidgets('the model refuses a Remove exercise for a different store, '
        'workout or movement before starting a write', (tester) async {
      final store = await matchingStore(tester);
      final other = await matchingStore(tester);
      await openRemoval(tester, store);
      final container = ProviderScope.containerOf(
        tester.element(_removeExercise(2)),
        listen: false,
      );
      final model = container.read(
        workoutViewModelProvider(const WorkoutKey(_monday)).notifier,
      );
      final row = (await store.workouts.readSessionById(
        'pair',
      ))!.exercises.last;
      final swapped = exercise(
        'curl',
        position: 2,
        movementId: 'Row',
        added: true,
      );
      for (final (source, id, target) in [
        (other, 'pair', row),
        (store, 'different', row),
        (store, 'pair', swapped),
      ]) {
        var asked = false;
        expect(
          await model.removeExercise(
            target,
            store: source,
            sessionId: id,
            nothingUnsaved: () async {
              asked = true;
              return true;
            },
          ),
          ExerciseRemoval.kept,
        );
        expect(asked, isFalse);
      }
      expect(container.read(exercisesLeavingProvider), isEmpty);
      for (final source in [store, other]) {
        expect((source.workouts as TestWorkoutRepository).exerciseRemovals, 0);
      }
    });

    for (final queued in [false, true]) {
      testWidgets('a retained Remove exercise cannot delete across matching '
          'stores (queued: $queued)', (tester) async {
        final first = await matchingStore(tester);
        final next = await matchingStore(tester);
        final remove = await openRemoval(tester, first);
        final container = ProviderScope.containerOf(
          tester.element(_removeExercise(2)),
          listen: false,
        );
        final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
        final writes = container.read(workoutWritesProvider);
        final gate = Completer<void>();
        if (queued) {
          unawaited(writes.add(_monday, () => gate.future));
          remove();
          await tester.pump();
        }
        container.updateOverrides([
          localStoreProvider.overrideWithValue(next),
          ...scope.overrides.skip(1),
        ]);
        // Before the old rows are disposed the two stores, even their set
        // IDs, look identical. No action belongs to the replacement.
        if (!queued) remove();
        await tester.pumpAndSettle();
        gate.complete();
        await tester.pumpAndSettle();
        await writes.settled(_monday);
        for (final store in [first, next]) {
          expect((store.workouts as TestWorkoutRepository).exerciseRemovals, 0);
          final session = await store.workouts.readSessionById('pair');
          expect(session!.exercises.last.id, 'curl');
        }
        await showOnWorkoutPage(tester, _removeExercise(2));
        await tester.tap(_removeExercise(2));
        await tester.pumpAndSettle();
        expect(
          (await next.workouts.readSessionById('pair'))!.exercises,
          hasLength(2),
        );
        expect(
          (await first.workouts.readSessionById('pair'))!.exercises,
          hasLength(3),
        );
      });
    }

    testWidgets('a retained Remove exercise failure cannot unlock a matching '
        'removal in a replacement store', (tester) async {
      final first = await matchingStore(tester);
      final next = await matchingStore(tester);
      final original = first.workouts as TestWorkoutRepository;
      final replacement = next.workouts as TestWorkoutRepository;
      final remove = await openRemoval(tester, first);
      original.hold();
      remove();
      await tester.pumpAndSettle();
      expect(original.exerciseRemovals, 1);
      await pumpApp(tester, store: next, clock: TestClock(liftingEvening));
      await showOnWorkoutPage(tester, _removeExercise(2));
      final container = ProviderScope.containerOf(
        tester.element(_removeExercise(2)),
        listen: false,
      );
      replacement.hold();
      await tester.tap(_removeExercise(2));
      await tester.pumpAndSettle();
      expect(replacement.exerciseRemovals, 1);
      expect(container.read(exercisesLeavingProvider), contains('curl'));
      original.failNextWrite = true;
      original.release();
      await tester.pumpAndSettle();
      expect(container.read(exercisesLeavingProvider), contains('curl'));
      expect(_saveFailed, findsNothing);
      replacement.release();
      await tester.pumpAndSettle();
      expect(
        (await replacement.readSessionById('pair'))!.exercises,
        hasLength(2),
      );
      expect((await original.readSessionById('pair'))!.exercises, hasLength(3));
    });

    for (final detour in [
      'disposed page',
      'different tab',
      'covering dialog',
    ]) {
      testWidgets('a retained Remove exercise ignores a $detour', (
        tester,
      ) async {
        final store = await matchingStore(tester);
        final remove = await openRemoval(tester, store);
        switch (detour) {
          case 'disposed page':
            await systemBack(tester);
            expect(find.byType(WorkoutPage, skipOffstage: false), findsNothing);
          case 'different tab':
            await openTab(tester, 'Today');
          case 'covering dialog':
            unawaited(
              showDialog<void>(
                context: tester.element(_removeExercise(2)),
                builder: (_) =>
                    const AlertDialog(title: Text('Covering dialog')),
              ),
            );
            await tester.pumpAndSettle();
        }
        remove();
        await tester.pumpAndSettle();
        expect((store.workouts as TestWorkoutRepository).exerciseRemovals, 0);
        expect(
          (await store.workouts.readSessionById('pair'))!.exercises.last.id,
          'curl',
        );
      });
    }

    testWidgets('"Remove exercise" takes it out of the workout; an exercise '
        'of the plan has none', (tester) async {
      final (app, index) = await _withCurl(tester);
      await showOnWorkoutPage(tester, _removeExercise(index));
      expect(
        find.bySemanticsLabel(RegExp(r'^Remove .*Curl, which is empty$')),
        findsOneWidget,
      );
      // The list builds only what is near the screen, so each exercise of
      // the plan is brought there before it is looked at.
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      for (var i = 0; i < index; i++) {
        await showOnWorkoutPage(tester, _key('fs-add-set-$i'));
        expect(_removeExercise(i), findsNothing);
        expect(_key('fs-added-by-you-$i'), findsNothing);
      }
      await showOnWorkoutPage(tester, _removeExercise(index));

      await tester.tap(_removeExercise(index));
      await tester.pumpAndSettle();
      expect(await _stored(app, tester), hasLength(index));
      expect(find.text('ADDED BY YOU'), findsNothing);
      expect(_saveFailed, findsNothing);

      // He can add it again.
      await _openSheet(tester);
      await _pick(tester, 'barbell curl', 'Barbell Curl');
      await tapVisible(tester, _add);
      expect(await _stored(app, tester), hasLength(index + 1));
    });

    testWidgets('it is gone once anything is entered, and back once he '
        'clears it; the mark stays', (tester) async {
      final (_, index) = await _withCurl(tester);
      await typeNumber(tester, repsField(index, 1), '10');
      await showOnWorkoutPage(tester, _key('fs-added-by-you-$index'));
      expect(_removeExercise(index), findsNothing);

      await typeNumber(tester, repsField(index, 1), '');
      await showOnWorkoutPage(tester, _key('fs-added-by-you-$index'));
      expect(_removeExercise(index), findsOneWidget);
    });

    testWidgets('tapped while what he just typed in it is still on its way '
        'to the store, it removes nothing', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(index, 0), '10');
      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pump();
      workouts.release();
      await tester.pumpAndSettle();

      final exercises = await _stored(app, tester);
      expect(exercises, hasLength(index + 1));
      expect(exercises.last.sets.first.reps, 10);
      expect(_removeExercise(index), findsNothing);
    });

    testWidgets('what he typed in it did not save: it is not removed, and '
        'the page still says so', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(index, 0), '10');
      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pump();
      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();

      expect(await _stored(app, tester), hasLength(index + 1));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsOneWidget);
    });

    testWidgets('a removal that fails says so and leaves the exercise; the '
        'next one removes it and clears the line', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await showOnWorkoutPage(tester, _removeExercise(index));
      workouts.failNextWrite = true;
      await tester.tap(_removeExercise(index));
      await tester.pumpAndSettle();
      expect(await _stored(app, tester), hasLength(index + 1));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsOneWidget);

      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pumpAndSettle();
      expect(await _stored(app, tester), hasLength(index));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsNothing);
    });

    testWidgets('a finished workout offers neither', (tester) async {
      final (_, _) = await _withCurl(tester);
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      await tester.tap(_key('fs-finish-anyway'));
      await tester.pumpAndSettle();
      expect(_key('fs-workout-locked'), findsOneWidget);
      expect(_open, findsNothing);
      expect(find.text('ADDED BY YOU'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('which is empty'), skipOffstage: false),
        findsNothing,
      );
    });

    testWidgets('from the tap until it is gone it takes nothing: no typing, '
        'no rest timer, no screen reader', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await showOnWorkoutPage(tester, _removeExercise(index));
      workouts.hold();
      await tester.tap(_removeExercise(index));
      await tester.pump();

      await tester.tap(repsField(index, 0), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      final start = _key('fs-rest-go-$index');
      expect(start, findsOneWidget);
      final restChangesBefore = workouts.restChanges;
      await tester.tap(start, warnIfMissed: false);
      await tester.pump();
      expect(find.semantics.byLabel(RegExp('Curl')), findsNothing);

      workouts.release();
      await tester.pumpAndSettle();
      // Nor was a start left waiting behind the removal.
      expect(workouts.restChanges, restChangesBefore);
      expect(await _stored(app, tester), hasLength(index));
      expect(_saveFailed, findsNothing);
    });

    testWidgets('he types in a later exercise while it is being removed: his '
        'keyboard stays and so does what he typed', (tester) async {
      final (app, index) = await _withCurl(tester);
      await _openSheet(tester);
      await _pick(tester, 'goblet', 'Goblet Squat');
      await tapVisible(tester, _add);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '5');
      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pump();
      await typeNumber(tester, repsField(index + 1, 0), '1');
      tester.testTextInput.enterText('12');
      await tester.pump();

      workouts.release();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(tester.testTextInput.isVisible, isTrue, reason: 'frame $i');
        expect(
          tester
              .widget<EditableText>(
                find.byWidgetPredicate(
                  (Widget w) => w is EditableText && w.focusNode.hasFocus,
                ),
              )
              .controller
              .text,
          '12',
          reason: 'frame $i',
        );
      }
      await tester.pumpAndSettle();
      final exercises = await _stored(app, tester);
      expect(exercises, hasLength(index + 1));
      expect(exercises.last.movementId, 'Goblet Squat');
      expect(exercises.last.sets.first.reps, 12);
    });

    testWidgets('he leaves while it waits behind another change: it is '
        'removed all the same, and the page he comes back to keeps it closed '
        'until then', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '5');
      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pump();

      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pump();
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsNothing);
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, repsField(index, 0));
      await tester.tap(repsField(index, 0), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);

      workouts.release();
      await tester.pumpAndSettle();
      final exercises = await _stored(app, tester);
      expect(exercises, hasLength(index));
      expect(exercises.first.sets.first.reps, 5);
    });

    testWidgets('he leaves while what he typed in it is on its way, and it '
        'fails: the exercise is kept', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(index, 0), '10');
      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pump();
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pump();
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();

      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      expect(await _stored(app, tester), hasLength(index + 1));
      // It is open again.
      await openTodaysWorkout(tester);
      await typeNumber(tester, repsField(index, 0), '10');
      expect((await _stored(app, tester)).last.sets.first.reps, 10);
    });

    testWidgets('what he typed in it fails once he is back on the page: he '
        'is told at once, and Remove exercise is not offered', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(index, 0), '10');
      await systemBack(tester);
      await openTodaysWorkout(tester);
      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      // He is told as soon as it has failed, before he does anything.
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsOneWidget);

      // The exercise holds something that is not stored: it cannot be
      // removed, as on the page it was typed on.
      await showOnWorkoutPage(tester, repsField(index, 0));
      expect(_removeExercise(index), findsNothing);
      expect(await _stored(app, tester), hasLength(index + 1));
    });

    testWidgets('a set he added: he types in it, leaves, comes back and '
        'removes it before that is stored, and it fails: the set is kept, '
        'and he is told', (tester) async {
      final (app, index) = await _withCurl(tester);
      await showOnWorkoutPage(tester, _key('fs-add-set-$index'));
      await tester.tap(_key('fs-add-set-$index'));
      await tester.pumpAndSettle();
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(index, 3), '10');
      await systemBack(tester);
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, removeSetButton(index, 3));
      await tester.tap(removeSetButton(index, 3));
      await tester.pump();

      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      expect((await _stored(app, tester)).last.sets, hasLength(4));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsOneWidget);
      await typeNumber(tester, repsField(index, 3), '10');
      expect((await _stored(app, tester)).last.sets.last.reps, 10);
    });

    testWidgets('a set he is removing takes nothing on a page he opens '
        'meanwhile either', (tester) async {
      final (app, index) = await _withCurl(tester);
      await showOnWorkoutPage(tester, _key('fs-add-set-$index'));
      await tester.tap(_key('fs-add-set-$index'));
      await tester.pumpAndSettle();
      final workouts = app.store.workouts as TestWorkoutRepository;
      await showOnWorkoutPage(tester, removeSetButton(index, 3));
      workouts.hold();
      await tester.tap(removeSetButton(index, 3));
      await tester.pump();
      await systemBack(tester);
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, repsField(index, 3));
      await tester.tap(repsField(index, 3), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      workouts.release();
      await tester.pumpAndSettle();
      expect((await _stored(app, tester)).last.sets, hasLength(3));
    });

    testWidgets('he taps Remove on a set while an earlier change is still on '
        'its way, and leaves: the row is closed on the page he opens '
        'meanwhile, and it is removed when its turn comes', (tester) async {
      final (app, index) = await _withCurl(tester);
      await showOnWorkoutPage(tester, _key('fs-add-set-$index'));
      await tester.tap(_key('fs-add-set-$index'));
      await tester.pumpAndSettle();
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      // Another row's change, slow to be stored: the removal waits behind
      // it and has not reached the store when he leaves.
      await typeNumber(tester, repsField(0, 0), '5');
      await showOnWorkoutPage(tester, removeSetButton(index, 3));
      await tester.tap(removeSetButton(index, 3));
      await tester.pump();
      await systemBack(tester);
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, repsField(index, 3));
      await tester.tap(repsField(index, 3), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      workouts.release();
      await tester.pumpAndSettle();
      final stored = await _stored(app, tester);
      expect(stored.first.sets.first.reps, 5);
      expect(stored.last.sets, hasLength(3));
    });

    testWidgets('a change to its set that comes after the tap on Remove, '
        'before the page is drawn again, is not sent behind the removal', (
      tester,
    ) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await showOnWorkoutPage(tester, _removeExercise(index));
      // The row as it is drawn now, with the callback its box calls.
      final dynamic row = tester.widget(_key('fs-set-$index-0'));
      workouts.hold();
      await tester.tap(_removeExercise(index));
      // No frame yet: the box is still the open one.
      // ignore: avoid_dynamic_calls
      row.onReps(9.0);
      workouts.release();
      await tester.pumpAndSettle();
      expect(await _stored(app, tester), hasLength(index));
      expect(workouts.repsSent, 0);
    });

    testWidgets('he types in it, leaves, comes back and removes it before '
        'what he typed is stored, and that fails: it is kept, and he is told', (
      tester,
    ) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await typeNumber(tester, repsField(index, 0), '10');
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pump();
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pump();

      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      expect(await _stored(app, tester), hasLength(index + 1));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailed, findsOneWidget);

      // Told of it, he leaves and comes back: he can remove it now.
      await systemBack(tester);
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, _removeExercise(index));
      await tester.tap(_removeExercise(index));
      await tester.pumpAndSettle();
      expect(await _stored(app, tester), hasLength(index));
    });

    testWidgets('a removal that failed is still said after a set is added '
        'to it, and no longer once he enters something', (tester) async {
      final (app, index) = await _withCurl(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      Future<void> toTop() async {
        tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
        await tester.pumpAndSettle();
      }

      await showOnWorkoutPage(tester, _removeExercise(index));
      workouts.failNextWrite = true;
      await tester.tap(_removeExercise(index));
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, _key('fs-add-set-$index'));
      await tester.tap(_key('fs-add-set-$index'));
      await tester.pumpAndSettle();
      expect((await _stored(app, tester)).last.sets, hasLength(4));
      await toTop();
      expect(_saveFailed, findsOneWidget);

      await typeNumber(tester, repsField(index, 0), '8');
      await toTop();
      expect(_saveFailed, findsNothing);
    });
  });

  testWidgets('while the workout is being finished, Remove exercise takes '
      'nothing, and the summary has the exercise', (tester) async {
    final (app, index) = await _withCurl(tester);
    final workouts = app.store.workouts as TestWorkoutRepository;
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    workouts.hold();
    await tester.tap(_key('fs-finish-anyway'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(
      _removeExercise(index),
      -100,
      scrollable: workoutScrollable,
    );
    await tester.tap(_removeExercise(index), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    workouts.release();
    await tester.pumpAndSettle();
    // Nothing was asked of the store: it was the page that took nothing.
    expect(workouts.exerciseRemovals, 0);
    expect(_key('fs-workout-locked'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('fs-workout-locked'),
        matching: find.textContaining('Barbell Curl'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(await _stored(app, tester), hasLength(index + 1));
  });

  testWidgets('another exercise starts from 3, 10 and 90 again; the one he '
      'comes back to keeps what he set', (tester) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await _openSheet(tester);
    String shown(Finder box) => tester
        .widget<EditableText>(
          find.descendant(of: box, matching: find.byType(EditableText)),
        )
        .controller
        .text;
    await _pick(tester, 'barbell curl', 'Barbell Curl');
    await _type(tester, _setsBox, '5');
    await tapVisible(tester, _key('fs-add-exercise-back'));
    await _pick(tester, 'barbell curl', 'Barbell Curl');
    expect(shown(_setsBox), '5');
    await tapVisible(tester, _key('fs-add-exercise-back'));
    await _pick(tester, 'goblet', 'Goblet Squat');
    expect(
      <String>[shown(_setsBox), shown(_repsBox), shown(_restBox)],
      <String>['3', '10', '90'],
    );
  });

  testWidgets('if adding goes wrong in a way nobody foresaw, the sheet says '
      'it did not save and can be used again', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FsTheme.dark,
        home: AddExerciseSheet(
          choices: choicesFor('Full Gym'),
          onAdd:
              ({
                required ExerciseChoice choice,
                required int sets,
                required int reps,
                required int restSeconds,
              }) async => throw StateError('refused by the test'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _pick(tester, 'barbell curl', 'Barbell Curl');
    await tapVisible(tester, _add);
    expect(find.text(addExerciseFailedNotice), findsOneWidget);
    expect(tester.widget<FsButton>(_add).onPressed, isNotNull);
    expect(
      tester.widget<FsButton>(_key('fs-add-exercise-back')).onPressed,
      isNotNull,
    );
  });

  testWidgets('with a screen reader: each box says its name, an exercise in '
      'the workout cannot be picked, and the sheet is used by its actions', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await _openSheet(tester);
    await tester.enterText(_search, 'barbell back squat');
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_choice('Back Squat')),
      isSemantics(hasTapAction: false),
    );
    await tester.enterText(_search, 'barbell curl');
    await tester.pumpAndSettle();
    tester.semantics.tap(find.semantics.byLabel(RegExp('^Barbell Curl')));
    await tester.pumpAndSettle();
    for (final (name, text) in <(String, String)>[
      ('Sets', '2'),
      ('Reps per set', '12'),
      ('Rest in seconds', '120'),
    ]) {
      tester.semantics.tap(find.semantics.byLabel(RegExp('^$name')));
      await tester.pump();
      tester.testTextInput.enterText(text);
      await tester.pumpAndSettle();
    }
    tester.semantics.tap(find.semantics.byLabel('Add to workout'));
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    final added = (await _stored(app, tester)).last;
    expect(added.name, 'Barbell Curl');
    expect(added.prescription, '2 x 12 (rest 120 sec)');
  });

  testWidgets('while the workout is being finished, Add exercise takes '
      'nothing', (tester) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final workouts = app.store.workouts as TestWorkoutRepository;
    await showOnWorkoutPage(tester, finishWorkoutButton);
    await tester.tap(finishWorkoutButton);
    await tester.pumpAndSettle();
    workouts.hold();
    await tester.tap(_key('fs-finish-anyway'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(_open, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_sheet, findsNothing);
    workouts.release();
    await tester.pumpAndSettle();
    expect(_key('fs-workout-locked'), findsOneWidget);
  });

  // 3.12 times is the largest text size of iOS, on the smallest iPhone.
  testWidgets('at the largest text size on the smallest iPhone the list, '
      'the boxes and the added exercise are whole and can be reached', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      size: const Size(375, 667),
      textScale: 3.12,
      clock: TestClock(liftingEvening),
    );
    // Started in the store: at this size the Start button is far below what
    // the page has built, and starting is not what this test is about.
    await tester.runAsync(
      () => app.store.workouts.seedSession(
        newSession(
          'large',
          liftingEvening,
          owner: app.ownerId,
          exercises: <SessionExercise>[
            exercise('squat', position: 0, movementId: 'Back Squat'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openTodaysWorkout(tester);
    await _openSheet(tester);
    expect(tester.takeException(), isNull);
    await _pick(tester, 'barbell curl', 'Barbell Curl');
    // With the keyboard up there are 400 points left.
    tester.view.viewInsets = FakeViewPadding(
      bottom: 267 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    for (final (box, text) in <(Finder, String)>[
      (_setsBox, '2'),
      (_repsBox, '12'),
      (_restBox, '120'),
    ]) {
      await _type(tester, box, text);
      final field = tester.getRect(box);
      expect(field.top, greaterThanOrEqualTo(0));
      expect(field.bottom, lessThanOrEqualTo(400));
    }
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    for (final box in <Finder>[_setsBox, _repsBox, _restBox, _add]) {
      await tester.ensureVisible(box);
      await tester.pumpAndSettle();
      expect(tester.getRect(box).left, greaterThanOrEqualTo(0));
      expect(tester.getRect(box).right, lessThanOrEqualTo(375));
    }
    await tester.tap(_add);
    await tester.pumpAndSettle();
    final stored = await _stored(app, tester);
    expect(stored.last.prescription, '2 x 12 (rest 120 sec)');
    final index = stored.length - 1;
    await showOnWorkoutPage(tester, _removeExercise(index));
    expect(
      tester.getRect(_removeExercise(index)).right,
      lessThanOrEqualTo(375),
    );
    expect(tester.takeException(), isNull);
  });

  for (final (name, themeMode, icons) in <(String, ThemeMode, Brightness)>[
    ('light', ThemeMode.light, Brightness.dark),
    ('dark', ThemeMode.dark, Brightness.light),
  ]) {
    testWidgets('the phone\'s clock and icons can be read over the sheet, '
        '$name, and are as before once it is closed', (tester) async {
      await pumpApp(
        tester,
        themeMode: themeMode,
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final before = SystemChrome.latestStyle;
      expect(before?.statusBarIconBrightness, Brightness.light);
      await _openSheet(tester);
      // The sheet has no dark header of its own under them.
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, icons);
      await tapVisible(tester, _key('fs-add-exercise-close'));
      expect(SystemChrome.latestStyle, before);
    });
  }

  final skip = !Platform.isWindows;
  for (final (name, themeMode) in <(String, ThemeMode)>[
    ('dark', ThemeMode.dark),
    ('light', ThemeMode.light),
  ]) {
    testWidgets('images: the list, the three boxes, the added exercise, '
        '$name', (tester) async {
      await pumpApp(
        tester,
        themeMode: themeMode,
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openSheet(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/workout_add_exercise_list_$name.png'),
      );
      await _pick(tester, 'barbell curl', 'Barbell Curl');
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/workout_add_exercise_boxes_$name.png'),
      );
      await tapVisible(tester, _add);
      final position = tester
          .state<ScrollableState>(workoutScrollable)
          .position;
      // Twice: the foot's place is an estimate until its rows are built.
      for (var i = 0; i < 2; i++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
      }
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/workout_added_exercise_$name.png'),
      );
    }, skip: skip);
  }
}
