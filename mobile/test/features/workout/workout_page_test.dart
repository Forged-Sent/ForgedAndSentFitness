import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show AsyncValueExtensions, ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/clock.dart' show clockCheckInterval;
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/design/fs_number_field.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/domain/prescription.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_prayer_dialog.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart'
    show
        personalRecordsProvider,
        sessionsOnDayProvider,
        SetChange,
        WorkoutKey,
        finishChange,
        sessionForDayProvider,
        workoutViewModelProvider,
        workoutWritesProvider;

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart'
    show AskedOfAWeek, exercise, newSession;

class _SlowSessionFeed extends TestWorkoutRepository {
  _SlowSessionFeed(super.days);

  Completer<void>? pending;

  Stream<WorkoutSession?> _lag(Stream<WorkoutSession?> source) =>
      source.asyncMap((session) async {
        await pending?.future;
        return session;
      });

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) =>
      _lag(super.watchSession(ownerId, day));

  @override
  Stream<WorkoutSession?> watchSessionById(String sessionId) =>
      _lag(super.watchSessionById(sessionId));
}

class _SlowWorkoutHistory extends TestWorkoutRepository {
  _SlowWorkoutHistory(super.days);

  final reading = Completer<void>();
  final releaseHistory = Completer<void>();
  final historyReturned = Completer<void>();

  @override
  Future<Map<String, LastTime>> lastTimes(
    String ownerId, {
    required LocalDate before,
    required Iterable<String> movementIds,
  }) async {
    if (!reading.isCompleted) reading.complete();
    await releaseHistory.future;
    final history = await super.lastTimes(
      ownerId,
      before: before,
      movementIds: movementIds,
    );
    if (!historyReturned.isCompleted) historyReturned.complete();
    return history;
  }
}

const LocalDate _monday = LocalDate(2026, 11, 9);

String _text(WidgetTester tester, Finder finder) =>
    tester.widget<Text>(finder).data!;

String _restTime(WidgetTester tester, int exercise) =>
    _text(tester, find.byKey(ValueKey<String>('fs-rest-time-$exercise')));

Finder _rest(String button, int exercise) =>
    find.byKey(ValueKey<String>('fs-rest-$button-$exercise'));

Future<void> _tapOnPage(WidgetTester tester, Finder finder) async {
  await showOnWorkoutPage(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Taps Finish workout and, if sets are blank, "Finish anyway".
Future<void> _finish(WidgetTester tester) async {
  await _tapOnPage(tester, finishWorkoutButton);
  final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
  if (anyway.evaluate().isNotEmpty) {
    await tester.tap(anyway);
    await tester.pumpAndSettle();
  }
}

/// The note that stands where the rest timer would, under the first
/// exercise of a superset.
final Finder _supersetNote = find.text(
  'Superset: go straight to the next exercise, no rest.',
);

/// Walks the workout page from its top to its foot, a third of a screen at
/// a time, and expects none of [finders] to find anything at any stop.
Future<void> _expectNowhereOnPage(
  WidgetTester tester,
  List<Finder> finders,
) async {
  final position = tester.state<ScrollableState>(workoutScrollable).position;
  position.jumpTo(0);
  await tester.pumpAndSettle();
  while (true) {
    for (final finder in finders) {
      expect(
        finder,
        findsNothing,
        reason: 'at ${position.pixels} of ${position.maxScrollExtent}',
      );
    }
    if (position.pixels >= position.maxScrollExtent) break;
    final next = position.pixels + 280;
    position.jumpTo(
      next < position.maxScrollExtent ? next : position.maxScrollExtent,
    );
    await tester.pumpAndSettle();
  }
  expect(position.pixels, position.maxScrollExtent);
}

/// The line that says a change did not save.
final Finder _saveFailedNotice = find.byKey(
  const ValueKey<String>('fs-workout-save-failed'),
);

/// What a number box shows.
String _typed(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .controller
    .text;

/// Whether a number box has the keyboard: its text field has the focus.
bool _hasKeyboard(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

/// Types [text] into [field] with the page at its top, where the first set
/// rows and the line that says a change did not save are both in view.
/// With [failing], the store refuses what he types.
Future<void> _typeAtTop(
  WidgetTester tester,
  Finder field,
  String text, {
  TestWorkoutRepository? failing,
}) async {
  tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
  expect(field, findsOneWidget, reason: 'the box is in view at the top');
  if (failing != null) failing.failWrites = true;
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

/// A second workout of Monday, started a minute after [liftingEvening] and
/// not finished: started last and in progress, so it is the one the day
/// shows from then on. The store allows it (a day can hold more than one
/// workout, D12). It is not what sync brings: under W1 another phone sends
/// a workout only once it is finished. Its one lift is named so that a
/// question about its sets would say so.
WorkoutSession _laterWorkoutOfTheDay(String ownerId) {
  final later = liftingEvening.add(const Duration(minutes: 1));
  final made = newSession(
    'w-later',
    later,
    owner: ownerId,
    exercises: <SessionExercise>[
      exercise(
        'w-later-lift',
        position: 0,
        movementId: 'Bench Press',
        name: 'The later lift',
      ),
    ],
  );
  return WorkoutSession(
    id: made.id,
    ownerId: made.ownerId,
    day: _monday,
    program: made.program,
    planDay: made.planDay,
    planWeek: made.planWeek,
    title: made.title,
    sessionType: made.sessionType,
    minutes: made.minutes,
    startedAtUtc: later.toUtc(),
    startUtcOffset: later.timeZoneOffset,
    finishEventId: eid('${made.id}-finish'),
    exercises: made.exercises,
  );
}

/// Stores the later workout of the day and lets the workout page's view
/// model take it in, without drawing the page again: what the page shows
/// is still the workout it showed before, as in the moment between the
/// store's answer and the next frame. Fails if the view model did not
/// take the later workout in.
Future<void> _laterWorkoutReachesTheModelOnly(
  WidgetTester tester,
  TestWorkoutRepository workouts,
  String ownerId,
) async {
  await tester.runAsync(
    () => workouts.storeOtherWorkout(_laterWorkoutOfTheDay(ownerId)),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(WorkoutPage)),
  );
  final model = workoutViewModelProvider(const WorkoutKey(_monday));
  // No frame is drawn here: idle runs what is waiting, and reading the
  // view model has it rebuilt from the store's new answer.
  for (
    var i = 0;
    i < 20 && container.read(model).value?.session?.id != 'w-later';
    i++
  ) {
    await tester.idle();
  }
  expect(
    container.read(model).value?.session?.id,
    'w-later',
    reason: 'the view model holds the later workout before the tap',
  );
}

/// Every set of [session] logged in the store: a lift's reps and weight,
/// a timed set's seconds, a tick row ticked. Finish then asks nothing.
Future<void> _logEverySet(
  TestWorkoutRepository workouts,
  WorkoutSession session,
) async {
  for (final exercise in session.exercises) {
    for (final set in exercise.sets) {
      if (exercise.measure == SetMeasure.tick) {
        await workouts.setTicked(set.id, ticked: true);
        continue;
      }
      await workouts.setReps(set.id, 5);
      if (exercise.weightMode != WeightMode.none) {
        await workouts.setWeight(set.id, 100);
      }
    }
  }
}

String _trainStatus(WidgetTester tester) => _text(
  tester,
  find.descendant(
    of: find.byKey(const ValueKey<String>('fs-train-status')),
    matching: find.byType(Text),
  ),
);

/// "Reorder", above the exercises of a workout in progress.
final Finder _reorderButton = find.byKey(
  const ValueKey<String>('fs-reorder-exercises'),
);

/// "Done", which ends the reordering.
final Finder _reorderDone = find.byKey(
  const ValueKey<String>('fs-reorder-done'),
);

/// One row of the list he reorders, by the place it stands at, from 0: an
/// exercise, or the two lifts of a superset together.
Finder _orderBlock(int place) =>
    find.byKey(ValueKey<String>('fs-order-$place'));

/// The handle he drags a row of that list by.
Finder _orderHandle(int place) =>
    find.byKey(ValueKey<String>('fs-order-handle-$place'));

Finder _moveButton(int place) => find.descendant(
  of: _orderBlock(place),
  matching: find.widgetWithText(FsButton, 'MOVE'),
);

final Finder _moveDialog = find.byKey(const ValueKey<String>('fs-order-move'));

Finder _moveChoice(String label) => find.descendant(
  of: _moveDialog,
  matching: find.widgetWithText(FsButton, label.toUpperCase()),
);

Future<void> _chooseMove(WidgetTester tester, int place, String label) async {
  await _tapOnPage(tester, _moveButton(place));
  final choice = _moveChoice(label);
  await tester.ensureVisible(choice);
  await tester.pumpAndSettle();
  await tester.tap(choice);
  await tester.pumpAndSettle();
}

/// The card of the exercise that [field] is in, on a workout in progress.
Finder _cardOf(Finder field) => find.ancestor(
  of: field,
  matching: find.byWidgetPredicate((Widget widget) {
    final key = widget.key;
    return key is ValueKey<String> &&
        key.value.startsWith('fs-workout-row-exercise-') &&
        !key.value.endsWith('-superset');
  }),
);

/// Whether the exercise card that [field] is in is the card of [name].
void _expectCard(Finder field, String name) => expect(
  find.descendant(
    of: _cardOf(field),
    matching: find.text(name, skipOffstage: false),
    skipOffstage: false,
  ),
  findsOneWidget,
  reason: name,
);

/// Opens the list he reorders, from a workout in progress.
Future<void> _openReorder(WidgetTester tester) async {
  await showOnWorkoutPage(tester, _reorderButton);
  await tester.tap(_reorderButton);
  await tester.pumpAndSettle();
}

/// The custom action named [label] that a screen reader offers on [node].
CustomSemanticsAction _action(String label) =>
    CustomSemanticsAction(label: label);

/// Whether a screen reader offers the action named [label] on [finder].
bool _offers(WidgetTester tester, Finder finder, String label) => tester
    .getSemantics(finder)
    .getSemanticsData()
    .customSemanticsActionIds!
    .contains(CustomSemanticsAction.getIdentifier(_action(label)));

/// Does what a screen reader does when he picks the action named [label]
/// on [finder].
Future<void> _screenReader(
  WidgetTester tester,
  Finder finder,
  String label,
) async {
  await showOnWorkoutPage(tester, finder);
  _screenReaderNow(tester, finder, label);
  await tester.pumpAndSettle();
}

/// The same on a row that is on the screen, with no frame before or after.
void _screenReaderNow(WidgetTester tester, Finder finder, String label) {
  expect(_offers(tester, finder, label), isTrue, reason: label);
  final node = tester.getSemantics(finder);
  node.owner!.performAction(
    node.id,
    SemanticsAction.customAction,
    CustomSemanticsAction.getIdentifier(_action(label)),
  );
}

/// The names of the stored session's exercises, in their stored order.
Future<List<String>> _storedOrder(
  WidgetTester tester,
  AppHarness app, [
  LocalDate day = _monday,
]) async => <String>[
  for (final exercise in (await app.savedSession(tester, day))!.exercises)
    exercise.name,
];

/// Monday, November 9, as the plan has it: the superset is the last two.
const List<String> _mondayOrder = <String>[
  'Barbell Back Squat',
  'Dumbbell Bench Press',
  'Barbell Bent-Over Row',
  'Barbell Romanian Deadlift',
  'Cable Face Pull',
  'Cable Curl',
  'Cable Overhead Triceps Extension',
];

void main() {
  setUpAll(loadAppFonts);

  testWidgets('Go to lift cannot leave an orphan dialog before first layout', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final router = GoRouter.of(tester.element(find.byType(WorkoutPage)));
    final go = find.byKey(const ValueKey('fs-go-to-lift'));
    tester.widget<FsButton>(go).onPressed!();
    router.go('/train');
    await tester.pumpAndSettle();
    expect(find.byType(TrainPage), findsOneWidget);
    expect(find.byType(FsDialog), findsNothing);
  });

  for (final swapping in [false, true]) {
    testWidgets(
      'a store change retires the open ${swapping ? 'swap' : 'prayer'} dialog',
      (tester) async {
        await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        if (swapping) {
          await startWorkout(tester);
          final alt = find.byKey(const ValueKey('fs-swap-0'));
          await showOnWorkoutPage(tester, alt);
          await tester.tap(alt);
        } else {
          await tester.tap(startWorkoutButton);
        }
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog), findsOneWidget);
        final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
        final other = testStore();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localStoreProvider.overrideWithValue(other),
              ...scope.overrides.skip(1),
            ],
            child: scope.child,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog, skipOffstage: false), findsNothing);
        expect(
          find.byType(WorkoutPrayerDialog, skipOffstage: false),
          findsNothing,
        );
        expect(
          await tester.runAsync(
            () => other.workouts.readSession(other.ownerId, _monday),
          ),
          isNull,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Go to lift returns with a focused box after the keyboard closes',
    (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening), textScale: 1.2);
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final go = find.byKey(const ValueKey('fs-go-to-lift'));
      final box = repsField(0, 0);
      // Leave room for the caret without triggering a scroll to reveal it.
      await Scrollable.ensureVisible(tester.element(box), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(go, findsOneWidget);
      final y = tester.getTopLeft(box).dy;
      await tester.tap(box);
      await tester.pumpAndSettle();
      final focus = FocusManager.instance.primaryFocus;
      expect(tester.getTopLeft(box).dy, closeTo(y, 1));
      addTearDown(tester.view.resetViewInsets);
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      await tester.pumpAndSettle();
      expect(go, findsNothing);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, same(focus));
      expect(go, findsOneWidget);
      await tapVisible(tester, go);
      expect(find.byType(FsDialog), findsOneWidget);
    },
  );

  testWidgets('retained workout controls cannot write across a store change', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    final other = testStore();
    await tester.runAsync(() async {
      for (final store in [app.store, other]) {
        await store.workouts.seedSession(
          newSession('same', liftingEvening, owner: store.ownerId),
        );
      }
    });
    await openTodaysWorkout(tester);
    final active = (await app.savedSession(tester, _monday))!;

    final reps = tester.widget<FsNumberField>(repsField(0, 0)).onChanged;
    final weight = tester.widget<FsNumberField>(weightField(0, 0)).onChanged;
    final add = tester
        .widget<FsButton>(find.byKey(const ValueKey('fs-add-set-0')))
        .onPressed!;
    final longer = tester
        .widget<FsButton>(find.byKey(const ValueKey('fs-rest-more-0')))
        .onPressed!;

    final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WorkoutPage)),
      listen: false,
    );
    container.updateOverrides([
      localStoreProvider.overrideWithValue(other),
      ...scope.overrides.skip(1),
    ]);
    // A keyboard edit or tap can arrive after the store changes but
    // before the old rows have been replaced.
    reps(8);
    weight(85);
    add();
    longer();
    await tester.pumpAndSettle();
    // A retained callback must also be harmless once disposed.
    reps(9);
    await tester.pumpAndSettle();
    for (final store in [other, app.store]) {
      final saved = await tester.runAsync(
        () => store.workouts.readSessionById(active.id),
      );
      final row = saved!.exercises.first;
      expect(row.sets.first.reps, active.exercises.first.sets.first.reps);
      expect(
        row.sets.first.weightLb,
        active.exercises.first.sets.first.weightLb,
      );
      expect(row.sets.length, active.exercises.first.sets.length);
      expect(row.restBaseSeconds, active.exercises.first.restBaseSeconds);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Go to lift is retired when its retained tab is left', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final session = (await app.savedSession(tester, _monday))!;
    final go = find.byKey(const ValueKey('fs-go-to-lift'));
    final row = find.byKey(
      ValueKey('fs-jump-lift-${session.exercises.first.id}'),
    );

    Future<void> switchTo(ShellDestination destination) async {
      tester
          .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
          .goBranch(ShellDestinations.all.indexOf(destination));
      await tester.pumpAndSettle();
    }

    for (final beforeLayout in <bool>[false, true]) {
      if (beforeLayout) {
        // No frame between opening the picker and leaving the tab.
        tester.widget<FsButton>(go).onPressed!();
      } else {
        await tapVisible(tester, go);
        expect(find.byType(FsDialog), findsOneWidget);
      }

      await switchTo(ShellDestinations.today);
      expect(find.byType(FsDialog, skipOffstage: false), findsNothing);
      // The page was retained offstage, not disposed.
      expect(find.byType(WorkoutPage, skipOffstage: false), findsOneWidget);
      expect(find.byType(WorkoutPage), findsNothing);

      await switchTo(ShellDestinations.train);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.byType(FsDialog), findsNothing);
    }

    // The picker opens, stays open through its own transition, and answers.
    await tapVisible(tester, go);
    expect(find.byType(FsDialog), findsOneWidget);
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
    expect(find.byType(WorkoutPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Go to lift selection takes over existing movement', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final session = (await app.savedSession(tester, _monday))!;
    await tapVisible(tester, find.byKey(const ValueKey('fs-go-to-lift')));
    final position = tester.state<ScrollableState>(workoutScrollable).position;
    unawaited(
      position.animateTo(
        900,
        duration: const Duration(seconds: 5),
        curve: Curves.linear,
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(position.isScrollingNotifier.value, isTrue);
    await tester.tap(
      find.byKey(ValueKey('fs-jump-lift-${session.exercises.first.id}')),
    );
    await tester.pumpAndSettle();
    expect(position.pixels, lessThan(100));

    await tapVisible(tester, find.byKey(const ValueKey('fs-go-to-lift')));
    await tester.tap(
      find.byKey(ValueKey('fs-jump-lift-${session.exercises.first.id}')),
    );
    // A new scroll after selecting a lift takes precedence over the jump.
    final newOffset = position.pixels + 100;
    position.jumpTo(newOffset);
    await tester.pumpAndSettle();
    expect(position.pixels, newOffset);
  });

  testWidgets('Go to lift distinguishes duplicate names at large text', (
    tester,
  ) async {
    final clock = TestClock(liftingEvening);
    final app = await pumpApp(tester, clock: clock);
    await tester.runAsync(
      () => app.store.workouts.seedSession(
        newSession(
          'jumps',
          liftingEvening,
          owner: app.ownerId,
          superset: const <int>[4, 5],
          exercises: [
            for (var i = 0; i < 7; i++)
              exercise(
                'jump-$i',
                position: i,
                movementId: 'Back Squat',
                name: 'Back Squat',
              ),
          ],
        ),
      ),
    );
    expect(
      await tester.runAsync(
        () => app.store.workouts.reorderExercises('jumps', [
          'jump-6',
          for (var i = 0; i < 6; i++) 'jump-$i',
        ]),
      ),
      isTrue,
    );
    await tester.pumpAndSettle();
    await openTodaysWorkout(tester);
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    await tester.pumpAndSettle();
    final go = find.byKey(const ValueKey<String>('fs-go-to-lift'));
    await tapVisible(tester, go);
    final choice = find.byKey(const ValueKey<String>('fs-jump-lift-jump-5'));
    expect(tester.widget<FsChevronRow>(choice).subtitle, 'Lift 7 of 7');
    await tapVisible(tester, choice);
    expect(
      find.byKey(const ValueKey<String>('fs-jump-lift-jump-5')),
      findsNothing,
    );
    expect(
      find
          .descendant(
            of: find.byKey(
              const ValueKey<String>('fs-workout-row-exercise-jump-5'),
            ),
            matching: find.text('Back Squat'),
          )
          .hitTestable(),
      findsOneWidget,
    );
    expect(tester.testTextInput.isVisible, isFalse);
    expect(tester.takeException(), isNull);

    await tapVisible(tester, go);
    final stale = tester.widget<FsChevronRow>(choice).onTap!;
    await pumpApp(tester, store: testStore(), clock: clock);
    stale();
    await tester.pumpAndSettle();
    expect(choice, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Go to lift returns to a named exercise without moving on Cancel',
    (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(workoutScrollable)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final offset = position.pixels;
      final go = find.byKey(const ValueKey<String>('fs-go-to-lift'));
      Focus.of(
        tester.element(
          find.descendant(of: go, matching: find.text('GO TO LIFT')),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('CANCEL'));
      expect(position.pixels, offset);

      await tester.tap(go);
      await tester.pumpAndSettle();
      final session = (await app.savedSession(tester, _monday))!;
      final first = find.byKey(
        ValueKey('fs-jump-lift-${session.exercises.first.id}'),
      );
      expect(first, findsOneWidget);
      await tapVisible(tester, first);
      final headingFocus = find.byWidgetPredicate(
        (widget) =>
            widget is Focus && widget.debugLabel == 'Selected lift heading',
      );
      expect(headingFocus, findsOneWidget);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'Selected lift heading',
      );
      expect(go, findsOneWidget);
      expect(position.pixels, lessThan(offset));
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.sets.first.reps,
        5,
      );
    },
  );

  testWidgets('Go to lift search finds names and exact numbers, then clears', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    const names = <String>['Back Squat', 'Bench Press', 'Back Squat'];
    await tester.runAsync(
      () => app.store.workouts.seedSession(
        newSession(
          'search',
          liftingEvening,
          owner: app.ownerId,
          exercises: [
            for (var i = 0; i < 11; i++)
              exercise(
                'find-$i',
                position: i,
                movementId: i < names.length ? names[i] : 'Cable Curl',
                name: i < names.length ? names[i] : 'Cable Curl',
              ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openTodaysWorkout(tester);
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    await tester.pumpAndSettle();
    final go = find.byKey(const ValueKey<String>('fs-go-to-lift'));
    final search = find.byKey(const ValueKey<String>('fs-lift-search'));
    final clear = find.byKey(const ValueKey<String>('fs-lift-search-clear'));
    Finder row(int i) => find.byKey(ValueKey<String>('fs-jump-lift-find-$i'));
    void expectRows(Set<int> shown) {
      for (var i = 0; i < 11; i++) {
        expect(
          row(i),
          shown.contains(i) ? findsOneWidget : findsNothing,
          reason: 'lift ${i + 1}',
        );
      }
    }

    final all = <int>{for (var i = 0; i < 11; i++) i};
    Future<void> type(String query) async {
      await tester.enterText(search, query);
      await tester.pumpAndSettle();
    }

    await tapVisible(tester, go);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(clear, findsNothing);
    expectRows(all);

    await type('bAcK sQ');
    expectRows({0, 2});
    expect(tester.widget<FsChevronRow>(row(2)).subtitle, 'Lift 3 of 11');
    await type('1');
    expectRows({0});
    await type('11');
    expectRows({10});
    await type('   ');
    expectRows(all);
    await type('deadlift');
    expectRows({});
    expect(
      find.text('No lifts match. Clear the search to see every lift.'),
      findsOneWidget,
    );
    await tapVisible(tester, clear);
    expectRows(all);
    expect(clear, findsNothing);

    await type('bench');
    await tapVisible(tester, find.text('CANCEL'));
    await tapVisible(tester, go);
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expectRows(all);

    await type('back');
    await tapVisible(tester, row(2));
    expect(find.byType(FsDialog), findsNothing);
    expect(
      find
          .descendant(
            of: find.byKey(
              const ValueKey<String>('fs-workout-row-exercise-find-2'),
            ),
            matching: find.text('Back Squat'),
          )
          .hitTestable(),
      findsOneWidget,
    );

    await tapVisible(tester, go);
    await type('11');
    await tapVisible(tester, row(10));
    expect(find.byType(FsDialog), findsNothing);
    expect(
      find
          .descendant(
            of: find.byKey(
              const ValueKey<String>('fs-workout-row-exercise-find-10'),
            ),
            matching: find.text('Cable Curl'),
          )
          .hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Go to lift keeps the rest shortcut through a search', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final first = (await app.savedSession(tester, _monday))!.exercises.first;
    final go = find.byKey(const ValueKey<String>('fs-go-to-lift'));
    final search = find.byKey(const ValueKey<String>('fs-lift-search'));
    final jump = find.byKey(ValueKey<String>('fs-jump-rest-${first.id}'));
    await _tapOnPage(tester, _rest('go', 0));
    await tapVisible(tester, go);
    await tester.enterText(search, 'no such lift');
    await tester.pumpAndSettle();
    expect(jump, findsNothing);
    await tester.enterText(search, '1');
    await tester.pumpAndSettle();
    expect(jump, findsOneWidget);

    // The keyboard is up when the shortcut is chosen, and closes after.
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tapVisible(tester, jump);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
    expect(_rest('go', 0).hitTestable(), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Selected rest timer',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Go to lift yields to a scroll while the keyboard closes', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final first = (await app.savedSession(tester, _monday))!.exercises.first;
    final go = find.byKey(const ValueKey<String>('fs-go-to-lift'));
    final jump = find.byKey(ValueKey<String>('fs-jump-rest-${first.id}'));
    await _tapOnPage(tester, _rest('go', 0));
    await tapVisible(tester, go);

    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tapVisible(tester, jump);
    final page = find
        .ancestor(of: _rest('go', 0), matching: find.byType(Scrollable))
        .first;
    await tester.drag(page, const Offset(0, -200));
    await tester.pumpAndSettle();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      isNot('Selected rest timer'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Go to lift keeps the search visible during Cancel fade', (
    tester,
  ) async {
    await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await tapVisible(tester, find.byKey(const ValueKey('fs-go-to-lift')));
    final search = find.byKey(const ValueKey('fs-lift-search'));
    await tester.enterText(search, 'squat');
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pumpAndSettle();

    final dialog = find.byType(FsDialog);
    final cancel = find.descendant(of: dialog, matching: find.text('CANCEL'));
    await tester.tap(cancel);
    await tester.pump();
    tester.view.resetViewInsets();
    await tester.pump(const Duration(milliseconds: 30));

    expect(dialog, findsOneWidget);
    expect(find.text('squat'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
  });

  final library = loadBundledWorkoutLibrary();

  group('before it is started', () {
    testWidgets('an initial workout read error offers retry', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      final workouts = app.store.workouts as TestWorkoutRepository;
      final router = GoRouter.of(
        tester.element(find.byType(StatefulNavigationShell)),
      );
      workouts.failSessionReads = true;
      router.go('/train/workout/${_monday.iso}');
      await tester.pumpAndSettle();
      expect(find.text('This workout could not be loaded.'), findsOneWidget);
      expect(startWorkoutButton, findsNothing);

      workouts.failSessionReads = false;
      await tapVisible(
        tester,
        find.byWidgetPredicate(
          (widget) => widget is FsButton && widget.label == 'Try again',
        ),
      );
      expect(startWorkoutButton, findsOneWidget);
      expect(find.text('This workout could not be loaded.'), findsNothing);
    });

    testWidgets('the page shows what the plan asks for today', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);

      expect(find.text('MONDAY, NOVEMBER 9'), findsOneWidget);
      expect(find.text('WEEK 1 · DAY 1 · 45 MIN'), findsOneWidget);
      expect(find.text('FULL BODY A: BACK SQUAT'), findsOneWidget);
      expect(startWorkoutButton, findsOneWidget);
      expect(
        tester.widget<FsButton>(startWorkoutButton).label,
        'Pray, then train',
      );
      // The exercises, by the names for a full gym, with what to do.
      expect(find.text('Barbell Back Squat'), findsOneWidget);
      expect(find.text('3 x 5 (RPE 7, rest 2 min)'), findsOneWidget);
      // Nothing to type into, no clock, nothing stored.
      expect(find.byType(FsNumberField), findsNothing);
      expect(workoutClock, findsNothing);
      expect(finishWorkoutButton, findsNothing);
      expect(await app.savedSession(tester, _monday), isNull);
    });
  });

  group('the workout prayer (decision Q11)', () {
    testWidgets('the plan stays behind the prayer during a held refresh', (
      tester,
    ) async {
      final days = TestDayRepository();
      final store = testStore(days: days);
      final workouts = _SlowSessionFeed(days);
      final app = await pumpApp(
        tester,
        store: LocalStore(
          ownerId: store.ownerId,
          days: days,
          workouts: workouts,
          journal: store.journal,
          settings: store.settings,
          close: store.close,
        ),
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      );
      await tapVisible(tester, startWorkoutButton);
      expect(find.byType(WorkoutPrayerDialog), findsOneWidget);

      workouts.pending = Completer<void>();
      container.invalidate(sessionForDayProvider(_monday));
      await tester.pumpAndSettle();
      expect(
        container
            .read(workoutViewModelProvider(const WorkoutKey(_monday)))
            .isLoading,
        isTrue,
      );
      expect(find.text('FULL BODY A: BACK SQUAT'), findsOneWidget);
      expect(find.text('Loading the workout…'), findsNothing);

      await tester.tap(prayerAmenButton);
      await tester.pump();
      workouts.pending!.complete();
      workouts.pending = null;
      await tester.pumpAndSettle();
      expect(repsField(0, 0), findsOneWidget);
      expect(await app.savedSession(tester, _monday), isNotNull);
    });

    testWidgets('comes before starting, with Amen and a visible Not now', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);

      await tester.tap(startWorkoutButton);
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
      expect(find.text('BEFORE YOU TRAIN'), findsOneWidget);
      expect(find.text('WORKOUT PRAYER'), findsOneWidget);
      // The words on screen are the bundled ones, in order.
      for (final line in library.prayerLines.take(5)) {
        expect(find.text(line), findsOneWidget);
      }
      expect(find.text(library.prayerLines.last.toUpperCase()), findsOneWidget);
      expect(tester.widget<FsButton>(prayerAmenButton).label, 'Amen');
      expect(tester.widget<FsButton>(prayerNotNowButton).label, 'Not now');
      expect(tester.widget<FsButton>(prayerNotNowButton).onPressed, isNotNull);
      // Nothing starts until he answers.
      expect(await app.savedSession(tester, _monday), isNull);
    });

    testWidgets('Not now returns without starting', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await tester.tap(startWorkoutButton);
      await tester.pumpAndSettle();

      await tester.tap(prayerNotNowButton);
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutPrayerDialog), findsNothing);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(workoutClock, findsNothing);
      // He can still start it when he is ready.
      expect(tester.widget<FsButton>(startWorkoutButton).onPressed, isNotNull);
    });

    testWidgets('Android back does what Not now does', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await tester.tap(startWorkoutButton);
      await tester.pumpAndSettle();

      await systemBack(tester);

      // Back closed the prayer only: he is still on the workout page.
      expect(find.byType(WorkoutPrayerDialog), findsNothing);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(tester.widget<FsButton>(startWorkoutButton).onPressed, isNotNull);
    });

    testWidgets('a tap outside the box does nothing', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await tester.tap(startWorkoutButton);
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutPrayerDialog), findsOneWidget);
      expect(await app.savedSession(tester, _monday), isNull);
    });

    testWidgets('Amen starts the session and the clock', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);

      await startWorkout(tester);

      expect(find.byType(WorkoutPrayerDialog), findsNothing);
      expect(startWorkoutButton, findsNothing);
      expect(find.text('WORKOUT TIME'), findsOneWidget);
      expect(_text(tester, workoutClock), '0:00');
      expect(
        find.text('Started 6:00 PM. Log each set, then rest.'),
        findsOneWidget,
      );
      final session = (await app.savedSession(tester, _monday))!;
      expect(session.day, _monday);
      expect(session.finished, isFalse);
      expect(session.startedAtUtc, liftingEvening.toUtc());
      expect(session.title, 'Full Body A: Back Squat');
    });

    testWidgets('the prayer scrolls at twice the text size on a small phone', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(320, 568),
        textScale: 2,
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      await tester.tap(startWorkoutButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Not now is below the fold; scrolling the box brings it up.
      await tester.ensureVisible(prayerNotNowButton);
      await tester.pumpAndSettle();
      await tester.tap(prayerNotNowButton);
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutPrayerDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('the session copies the plan when it starts (review finding U3)', () {
    testWidgets('every exercise is stored with its movement id and its '
        'prescription text', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      final session = (await app.savedSession(tester, _monday))!;
      final planned = library.days.first.exercises;
      expect(session.planDay, 1);
      expect(session.planWeek, 1);
      expect(
        session.exercises.map((e) => e.movementId),
        planned.map((e) => e.movementId),
      );
      expect(
        session.exercises.map((e) => e.prescription),
        planned.map((e) => e.prescription),
      );
      expect(session.exercises.first.movementId, 'Back Squat');
      expect(session.exercises.first.name, 'Barbell Back Squat');
      expect(session.exercises.first.sets, hasLength(3));
      expect(session.exercises.first.weightMode, WeightMode.required);
      expect(session.exercises.first.restBaseSeconds, 120);
      // The superset's first half has no rest timer; its second has one.
      expect(session.exercises[5].hasRestTimer, isFalse);
      expect(session.exercises[6].hasRestTimer, isTrue);
      expect(session.exercises[6].restBaseSeconds, 60);
    });

    testWidgets('a recovery day has timed sets and tick rows', (tester) async {
      // Tuesday, November 10.
      final app = await pumpApp(tester);
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      final session = (await app.savedSession(
        tester,
        const LocalDate(2026, 11, 10),
      ))!;
      expect(session.sessionType, 'Recovery');
      expect(session.exercises.first.measure, SetMeasure.tick);
      expect(session.exercises.first.sets, hasLength(1));
      expect(session.exercises[1].measure, SetMeasure.seconds);
      expect(session.exercises[1].sets, hasLength(2));

      // A tick row is marked done with one tap, and unmarked with another.
      final tick = find.byKey(const ValueKey<String>('fs-tick-0'));
      await _tapOnPage(tester, tick);
      var stored = (await app.savedSession(
        tester,
        const LocalDate(2026, 11, 10),
      ))!;
      expect(stored.exercises.first.sets.single.ticked, isTrue);
      await _tapOnPage(tester, tick);
      stored = (await app.savedSession(tester, const LocalDate(2026, 11, 10)))!;
      expect(stored.exercises.first.sets.single.ticked, isFalse);

      // A timed set takes seconds and no weight.
      await typeNumber(tester, repsField(1, 0), '25');
      expect(weightField(1, 0), findsNothing);
      stored = (await app.savedSession(tester, const LocalDate(2026, 11, 10)))!;
      expect(stored.exercises[1].sets.first.reps, 25);
      expect(
        stored.exercises[1].isLogged(stored.exercises[1].sets.first),
        isTrue,
      );
    });
  });

  group('logging sets', () {
    testWidgets('every field change is written to the store at once', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      // Each keystroke is stored as it is typed, not when he leaves the
      // box or the page.
      await typeNumber(tester, repsField(0, 0), '5');
      var squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(squat.sets[0].reps, 5);
      expect(squat.sets[0].weightLb, isNull);

      await typeNumber(tester, weightField(0, 0), '13');
      squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(squat.sets[0].weightLb, 13);

      await typeNumber(tester, weightField(0, 0), '132.5');
      squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(squat.sets[0].weightLb, 132.5);

      // Clearing a box clears the stored value.
      await typeNumber(tester, repsField(0, 0), '');
      squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(squat.sets[0].reps, isNull);
      expect(squat.sets[0].weightLb, 132.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a set\'s mark fills once it has reps and its weight', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final mark = find.byKey(const ValueKey<String>('fs-logged-0-0'));
      await showOnWorkoutPage(tester, mark);
      expect(
        tester.getSemantics(mark),
        isSemantics(label: 'Set 1 not logged yet'),
      );

      await typeNumber(tester, repsField(0, 0), '5');
      expect(
        tester.getSemantics(mark),
        isSemantics(label: 'Set 1 not logged yet'),
      );

      await typeNumber(tester, weightField(0, 0), '135');
      expect(tester.getSemantics(mark), isSemantics(label: 'Set 1 logged'));
      handle.dispose();
    });

    testWidgets('the boxes take numbers only, within the prototype\'s limits', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      await typeNumber(tester, repsField(0, 0), '12abc');
      await typeNumber(tester, weightField(0, 0), '5000');
      await typeNumber(tester, weightField(0, 1), '132,5');

      final squat = (await app.savedSession(tester, _monday))!.exercises.first;
      // Letters never reach the box; a weight over 2,000 lb is stored as
      // 2,000; a decimal comma is read as a decimal point.
      expect(squat.sets[0].reps, anyOf(isNull, 12));
      expect(squat.sets[0].weightLb, 2000);
      expect(squat.sets[1].weightLb, 132.5);

      // A second decimal digit is not taken, and the stored weight stays.
      await typeNumber(tester, weightField(0, 1), '132.55');
      expect(
        (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.sets[1].weightLb,
        132.5,
      );
    });

    testWidgets('the boxes say what they are to a screen reader', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, repsField(0, 0));

      expect(find.bySemanticsLabel('Set 1 reps'), findsWidgets);
      expect(find.bySemanticsLabel('Set 1 weight in pounds'), findsWidgets);
      handle.dispose();
    });

    testWidgets('if a change cannot be stored, the page says so', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final failed = find.byKey(
        const ValueKey<String>('fs-workout-save-failed'),
      );
      expect(failed, findsNothing);

      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 0), '5');
      await tester.drag(workoutScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(failed, findsOneWidget);
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        isNull,
      );

      // The same box, typed in again and stored, clears the notice.
      workouts.failWrites = false;
      await typeNumber(tester, repsField(0, 0), '6');
      await tester.drag(workoutScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(failed, findsNothing);
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        6,
      );
    });

    testWidgets('the notice stays until the change that failed is stored: '
        'other changes being stored do not clear it', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final failed = find.byKey(
        const ValueKey<String>('fs-workout-save-failed'),
      );
      Future<void> expectNotice(Matcher matcher) async {
        await tester.drag(workoutScrollable, const Offset(0, 3000));
        await tester.pumpAndSettle();
        expect(failed, matcher);
      }

      // The reps of set 1 cannot be stored.
      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 0), '5');
      workouts.failWrites = false;
      await expectNotice(findsOneWidget);

      // Three other changes are stored: the same set's weight, the next
      // set's reps, and a rest timer button.
      await typeNumber(tester, weightField(0, 0), '135');
      await expectNotice(findsOneWidget);
      await typeNumber(tester, repsField(0, 1), '4');
      await expectNotice(findsOneWidget);
      await _tapOnPage(tester, _rest('more', 0));
      await expectNotice(findsOneWidget);
      var squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(squat.sets[0].reps, isNull);
      expect(squat.sets[0].weightLb, 135);
      expect(squat.sets[1].reps, 4);
      expect(squat.restBaseSeconds, 135);

      // The reps of set 1, typed again and stored: nothing is unsaved now.
      await typeNumber(tester, repsField(0, 0), '5');
      await expectNotice(findsNothing);
      squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(squat.sets[0].reps, 5);
    });

    testWidgets('two changes that failed are each waited for', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final failed = find.byKey(
        const ValueKey<String>('fs-workout-save-failed'),
      );
      Future<void> expectNotice(Matcher matcher) async {
        await tester.drag(workoutScrollable, const Offset(0, 3000));
        await tester.pumpAndSettle();
        expect(failed, matcher);
      }

      // A set's reps and a rest timer button both fail.
      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 0), '5');
      await _tapOnPage(tester, _rest('more', 0));
      workouts.failWrites = false;
      await expectNotice(findsOneWidget);

      // The timer is stored: the reps are still not.
      await _tapOnPage(tester, _rest('more', 0));
      await expectNotice(findsOneWidget);
      // The timer that failed changed nothing, so this is its first step.
      expect(
        (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.restBaseSeconds,
        135,
      );

      // The box kept the keyboard and his "5" through all of that. He
      // leaves it, and it shows what is stored: nothing.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(_typed(tester, repsField(0, 0)), '');

      // He types the reps again. They are stored: both are.
      await typeNumber(tester, repsField(0, 0), '5');
      await expectNotice(findsNothing);
    });

    testWidgets('the box he is typing in keeps the keyboard and what he '
        'typed when "That did not save" appears', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      expect(_saveFailedNotice, findsNothing);

      // The reps he types into set 1 cannot be stored, and the line comes
      // in above the set rows while he is still in the box.
      await _typeAtTop(tester, repsField(0, 0), '5', failing: workouts);
      expect(_saveFailedNotice, findsOneWidget);

      // The box is the one he was in: it has the keyboard and what he
      // typed, not what is stored.
      expect(_typed(tester, repsField(0, 0)), '5');
      expect(_hasKeyboard(tester, repsField(0, 0)), isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        isNull,
      );

      // He types on in the same box, and that is what is stored.
      workouts.failWrites = false;
      tester.testTextInput.enterText('6');
      await tester.pumpAndSettle();
      expect(_typed(tester, repsField(0, 0)), '6');
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        6,
      );
    });

    testWidgets('the box he is typing in keeps the keyboard and what he '
        'typed when "That did not save" goes away', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      // The reps of set 1 could not be stored: the line is there.
      await _typeAtTop(tester, repsField(0, 0), '5', failing: workouts);
      workouts.failWrites = false;
      expect(_saveFailedNotice, findsOneWidget);

      // He is in that box and types the reps again. They are stored, so
      // the line goes away above him.
      await tester.tap(repsField(0, 0));
      await tester.pump();
      expect(_hasKeyboard(tester, repsField(0, 0)), isTrue);
      tester.testTextInput.enterText('6');
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsNothing);
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        6,
      );

      // The box is still the one he is in, with what he typed, and he
      // types on.
      expect(_typed(tester, repsField(0, 0)), '6');
      expect(_hasKeyboard(tester, repsField(0, 0)), isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('7');
      await tester.pumpAndSettle();
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        7,
      );
    });

    testWidgets('leaving the page while a change is still being written '
        'loses nothing', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      // A slow disk: the first keystroke is held, the rest queue behind it.
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      await typeNumber(tester, repsField(0, 1), '4');
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        isNull,
      );

      // He goes back to Train before any of it is written.
      await systemBack(tester);
      expect(find.byType(WorkoutPage), findsNothing);
      expect(find.byType(TrainPage), findsOneWidget);

      // The disk catches up after the page is gone.
      workouts.release();
      await tester.pumpAndSettle();

      final squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(squat.sets.map((s) => (s.reps, s.weightLb)), <(int?, double?)>[
        (5, 135),
        (4, null),
        (null, null),
      ]);
      // And the page shows them when he comes back.
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: weightField(0, 0),
                matching: find.byType(EditableText),
              ),
            )
            .controller
            .text,
        '135',
      );
    });

    testWidgets('if the session cannot be stored, it is not started', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      (app.store.workouts as TestWorkoutRepository).failWrites = true;
      await openTodaysWorkout(tester);

      await startWorkout(tester);

      expect(
        find.byKey(const ValueKey<String>('fs-workout-save-failed')),
        findsOneWidget,
      );
      expect(workoutClock, findsNothing);
      expect(tester.widget<FsButton>(startWorkoutButton).onPressed, isNotNull);
      expect(await app.savedSession(tester, _monday), isNull);
    });
  });

  group('adding and removing a set', () {
    Future<SessionExercise> squat(AppHarness app, WidgetTester tester) async =>
        (await app.savedSession(tester, _monday))!.exercises.first;

    testWidgets('"Add set" puts one more row under the exercise, with the '
        'same target, stored at once', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      expect(repsField(0, 3), findsNothing);

      await _tapOnPage(tester, addSetButton(0));

      await showOnWorkoutPage(tester, repsField(0, 3));
      expect(find.text('SET 4'), findsWidgets);
      var stored = await squat(app, tester);
      expect(stored.sets, hasLength(4));
      expect(stored.sets.last.position, 3);
      expect(stored.sets.last.target, stored.sets[2].target);
      expect(stored.sets.last.isBlank, isTrue);
      // Only that exercise gained a row.
      expect(repsField(1, 3), findsNothing);

      // It is logged like any other set.
      await typeNumber(tester, repsField(0, 3), '5');
      await typeNumber(tester, weightField(0, 3), '150');
      stored = await squat(app, tester);
      expect(stored.sets.last.reps, 5);
      expect(stored.sets.last.weightLb, 150);
      expect(stored.isLogged(stored.sets.last), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row he added can be removed while it is empty; a row '
        'from the plan has no Remove', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      await showOnWorkoutPage(tester, removeSetButton(0, 3));

      for (var set = 0; set < 3; set++) {
        expect(removeSetButton(0, set), findsNothing);
      }
      expect(
        find.bySemanticsLabel('Remove set 4, which is empty'),
        findsOneWidget,
      );

      await _tapOnPage(tester, removeSetButton(0, 3));

      expect(repsField(0, 3), findsNothing);
      expect(removeSetButton(0, 3), findsNothing);
      expect((await squat(app, tester)).sets, hasLength(3));
    });

    testWidgets('once anything is typed in a row he added, Remove is gone; '
        'clearing the row brings it back', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));

      await typeNumber(tester, weightField(0, 3), '45');
      expect(removeSetButton(0, 3), findsNothing);
      await typeNumber(tester, weightField(0, 3), '');
      await typeNumber(tester, repsField(0, 3), '5');
      expect(removeSetButton(0, 3), findsNothing);
      expect((await squat(app, tester)).sets, hasLength(4));

      await typeNumber(tester, repsField(0, 3), '');
      await showOnWorkoutPage(tester, removeSetButton(0, 3));
      expect(removeSetButton(0, 3), findsOneWidget);
    });

    testWidgets('Remove tapped while what he just typed in that row is '
        'still on its way to the store removes nothing', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      await showOnWorkoutPage(tester, removeSetButton(0, 3));
      final workouts = app.store.workouts as TestWorkoutRepository;

      // A slow disk holds the reps he types; the page still shows Remove.
      workouts.hold();
      await typeNumber(tester, repsField(0, 3), '5');
      await _tapOnPage(tester, removeSetButton(0, 3));
      workouts.release();
      await tester.pumpAndSettle();

      final stored = await squat(app, tester);
      expect(stored.sets, hasLength(4));
      expect(stored.sets.last.reps, 5);
      await showOnWorkoutPage(tester, repsField(0, 3));
      expect(_typed(tester, repsField(0, 3)), '5');
      expect(removeSetButton(0, 3), findsNothing);
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('Remove tapped, and the page left and opened again before the '
        'row is gone: the row takes no typing there either, and it goes', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.hold();
      await _tapOnPage(tester, removeSetButton(0, 3));
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();

      await showOnWorkoutPage(tester, repsField(0, 3));
      await tester.tap(repsField(0, 3), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(removeSetButton(0, 3), findsNothing);

      workouts.release();
      await tester.pumpAndSettle();
      expect(repsField(0, 3), findsNothing);
      expect((await squat(app, tester)).sets, hasLength(3));
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('Remove tapped behind something he typed in the row, the page '
        'left, and the typing fails: the row stays and can be typed in', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.hold();
      await typeNumber(tester, repsField(0, 3), '5');
      workouts.failNextWrite = true;
      await _tapOnPage(tester, removeSetButton(0, 3));
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      workouts.release();
      await tester.pumpAndSettle();
      expect((await squat(app, tester)).sets, hasLength(4));

      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);
      await typeNumber(tester, repsField(0, 3), '5');
      expect((await squat(app, tester)).sets.last.reps, 5);
    });

    testWidgets('removing another row does not clear a failed removal', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      await _tapOnPage(tester, addSetButton(0));
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failNextWrite = true;
      await _tapOnPage(tester, removeSetButton(0, 3));
      await _tapOnPage(tester, removeSetButton(0, 4));
      expect((await squat(app, tester)).sets, hasLength(4));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);
      await _tapOnPage(tester, removeSetButton(0, 3));
      expect((await squat(app, tester)).sets, hasLength(3));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('a removal that fails after he left the page is told when he '
        'is back, and the row is there', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.hold();
      await _tapOnPage(tester, removeSetButton(0, 3));
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);
      expect((await squat(app, tester)).sets, hasLength(4));

      // Tried again and done, there is nothing left to say.
      await _tapOnPage(tester, removeSetButton(0, 3));
      expect((await squat(app, tester)).sets, hasLength(3));
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('a row he is typing in keeps the keyboard when the row '
        'above it loses its Remove', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      // Two rows he added, both empty, each with its Remove.
      await _tapOnPage(tester, addSetButton(0));
      await _tapOnPage(tester, addSetButton(0));
      final workouts = app.store.workouts as TestWorkoutRepository;

      // A slow disk holds what he types in the first of them, so it still
      // shows Remove. He goes on to the second.
      workouts.hold();
      await typeNumber(tester, repsField(0, 3), '5');
      await showOnWorkoutPage(tester, repsField(0, 4));
      await tester.tap(repsField(0, 4));
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(removeSetButton(0, 3), findsOneWidget);

      // The first row's reps are stored and its Remove goes. The row he is
      // in now is the same row: the keyboard stays, and he types on.
      workouts.release();
      await tester.pumpAndSettle();
      expect(removeSetButton(0, 3), findsNothing);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('4');
      await tester.pumpAndSettle();
      final stored = await squat(app, tester);
      expect(stored.sets[3].reps, 5);
      expect(stored.sets[4].reps, 4);
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('from the tap on Remove until the row is gone, the row '
        'takes no typing', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      await showOnWorkoutPage(tester, removeSetButton(0, 3));
      final workouts = app.store.workouts as TestWorkoutRepository;

      // A slow disk holds the removal.
      workouts.hold();
      await tester.tap(removeSetButton(0, 3));
      await tester.pump();

      // He taps the row's boxes meanwhile: neither opens the keyboard, so
      // nothing can be typed into a row that is about to be gone.
      for (final box in <Finder>[repsField(0, 3), weightField(0, 3)]) {
        await showOnWorkoutPage(tester, box);
        await tester.tap(box, warnIfMissed: false);
        await tester.pump();
        expect(tester.testTextInput.hasAnyClients, isFalse);
      }
      // And Remove is not offered twice.
      expect(removeSetButton(0, 3), findsNothing);
      // A row from the plan still takes typing.
      await showOnWorkoutPage(tester, repsField(0, 2));
      await tester.tap(repsField(0, 2));
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isTrue);

      workouts.release();
      await tester.pumpAndSettle();
      expect(repsField(0, 3), findsNothing);
      expect((await squat(app, tester)).sets, hasLength(3));
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('a row whose typing could not be stored is not offered for '
        'removal: it stays for him to try again', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 3), '5');
      workouts.failWrites = false;

      // The store holds an empty row, but he typed in it and that is not
      // stored: removing the row would lose where it goes.
      expect((await squat(app, tester)).sets.last.isBlank, isTrue);
      await showOnWorkoutPage(tester, repsField(0, 3));
      expect(removeSetButton(0, 3), findsNothing);

      // He types it again, and it is stored.
      await typeNumber(tester, repsField(0, 3), '6');
      final stored = await squat(app, tester);
      expect(stored.sets, hasLength(4));
      expect(stored.sets.last.reps, 6);
    });

    testWidgets('Remove tapped while what he typed in the row is still on '
        'its way, and that then fails: the row stays', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      await showOnWorkoutPage(tester, removeSetButton(0, 3));
      final workouts = app.store.workouts as TestWorkoutRepository;

      // A slow disk holds the reps he types, and will refuse them; the
      // removal after it would be stored.
      workouts.hold();
      await typeNumber(tester, repsField(0, 3), '5');
      workouts.failNextWrite = true;
      await _tapOnPage(tester, removeSetButton(0, 3));
      workouts.release();
      await tester.pumpAndSettle();

      expect((await squat(app, tester)).sets, hasLength(4));
      await tester.drag(workoutScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);

      // The row is there to type in again, and then the notice goes.
      await typeNumber(tester, repsField(0, 3), '5');
      expect((await squat(app, tester)).sets.last.reps, 5);
      await tester.drag(workoutScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('removing an empty row moves the rows after it up, with '
        'what they hold', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      await _tapOnPage(tester, addSetButton(0));
      await typeNumber(tester, repsField(0, 4), '6');
      await typeNumber(tester, weightField(0, 4), '100');

      await _tapOnPage(tester, removeSetButton(0, 3));

      expect(repsField(0, 4), findsNothing);
      await showOnWorkoutPage(tester, repsField(0, 3));
      expect(_typed(tester, repsField(0, 3)), '6');
      expect(_typed(tester, weightField(0, 3)), '100');
      final stored = await squat(app, tester);
      expect(stored.sets, hasLength(4));
      expect(stored.sets.last.reps, 6);
      expect(stored.sets.last.weightLb, 100);
      expect(stored.sets.map((s) => s.position), <int>[0, 1, 2, 3]);
    });

    testWidgets('an exercise takes twelve rows and no more', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      for (var rows = 3; rows < maxSets; rows++) {
        await _tapOnPage(tester, addSetButton(0));
      }

      expect((await squat(app, tester)).sets, hasLength(maxSets));
      await showOnWorkoutPage(tester, repsField(0, maxSets - 1));
      expect(addSetButton(0), findsNothing);
      // The next exercise still has its own.
      await showOnWorkoutPage(tester, addSetButton(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('an exercise that is only marked done has no "Add set"', (
      tester,
    ) async {
      // Tuesday, November 10: a recovery day.
      await pumpApp(tester);
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      await showOnWorkoutPage(
        tester,
        find.byKey(const ValueKey<String>('fs-tick-0')),
      );
      expect(addSetButton(0), findsNothing);
      // A timed exercise has one.
      await showOnWorkoutPage(tester, addSetButton(1));
      expect(addSetButton(1), findsOneWidget);
    });

    testWidgets('last time\'s value stands beside an added set too, by its '
        'place', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await tester.runAsync(() async {
        final workouts = app.store.workouts;
        await workouts.seedSession(
          newSession(
            'earlier',
            DateTime(2026, 11, 4, 18),
            owner: app.ownerId,
            exercises: <SessionExercise>[
              exercise('e-squat', position: 0, movementId: 'Back Squat'),
            ],
          ),
        );
        // That day he added a fourth set and logged it.
        await workouts.addSet('e-squat', setId: 'e-squat-extra');
        await workouts.setReps('e-squat-s0', 5);
        await workouts.setWeight('e-squat-s0', 135);
        await workouts.setReps('e-squat-extra', 3);
        await workouts.setWeight('e-squat-extra', 150);
      });
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(
        _text(tester, find.byKey(const ValueKey<String>('fs-last-0-0'))),
        '135×5',
      );
      expect(find.byKey(const ValueKey<String>('fs-last-0-3')), findsNothing);

      await _tapOnPage(tester, addSetButton(0));

      await showOnWorkoutPage(tester, repsField(0, 3));
      expect(
        _text(tester, find.byKey(const ValueKey<String>('fs-last-0-3'))),
        '150×3',
      );
    });

    testWidgets('if a set cannot be added, the page says so, and that does '
        'not hold Finish up', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.failWrites = true;
      await _tapOnPage(tester, addSetButton(0));
      workouts.failWrites = false;

      expect(repsField(0, 3), findsNothing);
      expect((await squat(app, tester)).sets, hasLength(3));
      await tester.drag(workoutScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);

      // Nothing he entered is missing from the store, so he can finish.
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
    });

    testWidgets('a finished workout has no "Add set" and no Remove, and '
        'lists the added set he logged', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, addSetButton(0));
      await _tapOnPage(tester, addSetButton(0));
      await typeNumber(tester, repsField(0, 3), '4');
      await typeNumber(tester, weightField(0, 3), '155');

      await _finish(tester);

      expect(lockedSummary, findsOneWidget);
      expect(find.text('Add set'), findsNothing);
      expect(find.text('Remove'), findsNothing);
      expect(find.text('4 reps × 155 lb'), findsOneWidget);
      // The empty row he added is still stored: a finished workout is
      // locked as it stood.
      final stored = await squat(app, tester);
      expect(stored.sets, hasLength(5));
      final workouts = app.store.workouts;
      final refused = await tester.runAsync(() async {
        final added = await workouts.addSet(stored.id, setId: 'late');
        final removed = await workouts.removeSet(stored.sets.last.id);
        return added || removed;
      });
      expect(refused, isFalse);
      expect((await squat(app, tester)).sets, hasLength(5));
    });
  });

  group('a superset is drawn as one group', () {
    final group = find.byKey(const ValueKey<String>('fs-superset-group'));
    Finder inGroup(Finder what) => find.descendant(of: group, matching: what);
    final a1 = find.byKey(const ValueKey<String>('fs-superset-label-A1'));
    final a2 = find.byKey(const ValueKey<String>('fs-superset-label-A2'));

    testWidgets('before the workout is started: the two exercises stand in '
        'one group, labelled A1 and A2', (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);

      await showOnWorkoutPage(tester, group);
      expect(group, findsOneWidget);
      expect(inGroup(find.text('SUPERSET')), findsOneWidget);
      // Monday, November 9: the curl and the triceps extension.
      expect(inGroup(find.text('Cable Curl')), findsOneWidget);
      expect(
        inGroup(find.text('Cable Overhead Triceps Extension')),
        findsOneWidget,
      );
      expect(inGroup(a1), findsOneWidget);
      expect(inGroup(a2), findsOneWidget);
      expect(_text(tester, a1), 'A1');
      expect(_text(tester, a2), 'A2');
      // A1 stands above A2, and no other exercise is in the group or
      // carries a label.
      expect(tester.getTopLeft(a1).dy, lessThan(tester.getTopLeft(a2).dy));
      expect(inGroup(find.text('Cable Face Pull')), findsNothing);
      expect(a1, findsOneWidget);
      expect(a2, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('during the workout: the same group, with its set rows, '
        'and the rest timer rules as before', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      await showOnWorkoutPage(tester, group);
      expect(group, findsOneWidget);
      expect(inGroup(find.text('Cable Curl')), findsOneWidget);
      expect(
        inGroup(find.text('Cable Overhead Triceps Extension')),
        findsOneWidget,
      );
      await showOnWorkoutPage(tester, repsField(5, 0));
      expect(inGroup(repsField(5, 0)), findsOneWidget);
      // The first half still has no timer. Looked for while A1's own card
      // is built, anywhere in it, on screen or not.
      expect(
        find.byKey(const ValueKey<String>('fs-rest-go-5'), skipOffstage: false),
        findsNothing,
      );
      // Its note stands where a timer would.
      await showOnWorkoutPage(tester, _supersetNote);
      expect(inGroup(_supersetNote), findsOneWidget);
      expect(inGroup(repsField(5, 0)), findsOneWidget);
      await showOnWorkoutPage(tester, repsField(6, 0));
      expect(inGroup(repsField(6, 0)), findsOneWidget);
      expect(inGroup(repsField(4, 0)), findsNothing);
      // The second half still has one.
      await showOnWorkoutPage(tester, _rest('go', 6));
      expect(inGroup(_rest('go', 6)), findsOneWidget);

      // The mark was copied into the session when it was started, and is
      // what the group is drawn from.
      final session = (await app.savedSession(tester, _monday))!;
      expect(session.exercises, hasLength(7));
      expect(session.exercises[5].name, 'Cable Curl');
      expect(session.superset, <int>[5, 6]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a screen reader hears the group and each label', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, group);

      expect(
        find.bySemanticsLabel(
          'Superset of 2 exercises, done one after the other',
        ),
        findsOneWidget,
      );
      await showOnWorkoutPage(tester, a1);
      expect(tester.getSemantics(a1).label, contains('Superset A1'));
      await showOnWorkoutPage(tester, a2);
      expect(tester.getSemantics(a2).label, contains('Superset A2'));
    });

    testWidgets('a day with no superset has no group', (tester) async {
      // Tuesday, November 10: a recovery day.
      await pumpApp(tester);
      await openTodaysWorkout(tester);
      expect(find.byType(WorkoutPage), findsOneWidget);
      // Before it is started, from the top of the page to its foot.
      await _expectNowhereOnPage(tester, <Finder>[
        group,
        find.text('SUPERSET'),
      ]);

      await startWorkout(tester);
      // And while it is logged, every exercise down to Finish.
      await _expectNowhereOnPage(tester, <Finder>[
        group,
        find.text('SUPERSET'),
      ]);
      await showOnWorkoutPage(tester, finishWorkoutButton);
      expect(finishWorkoutButton, findsOneWidget);
    });

    testWidgets('the finished workout\'s summary is as it was: no group', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');

      await _finish(tester);

      expect(lockedSummary, findsOneWidget);
      await tester.drag(workoutScrollable, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(group, findsNothing);
      expect(a1, findsNothing);
    });

    testWidgets('a session that holds no mark is drawn with no group, '
        'though the program marks a superset for its day', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      // Today's workout as a build before the mark was stored started it:
      // the program's own seven exercises for plan day 1, and no mark.
      final day1 = library.days.first;
      expect(day1.superset, <int>[5, 6]);
      await tester.runAsync(
        () => app.store.workouts.seedSession(
          newSession(
            'before',
            liftingEvening,
            owner: app.ownerId,
            exercises: <SessionExercise>[
              for (var i = 0; i < day1.exercises.length; i++)
                exercise(
                  'b$i',
                  position: i,
                  movementId: day1.exercises[i].movementId,
                  prescription: day1.exercises[i].prescription,
                ),
            ],
          ),
        ),
      );
      await openTodaysWorkout(tester);

      await showOnWorkoutPage(tester, repsField(6, 0));
      expect(group, findsNothing);
      expect(a1, findsNothing);
      // The session is not given a mark from the plan either.
      expect((await app.savedSession(tester, _monday))!.superset, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a session keeps its group if the mark it holds is not the '
        'one the program gives its day', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      // A session that holds a mark of its own, at its first two
      // exercises: it is drawn from that, and the program is not asked.
      await tester.runAsync(
        () => app.store.workouts.seedSession(
          newSession(
            'own',
            liftingEvening,
            owner: app.ownerId,
            superset: <int>[0, 1],
            exercises: <SessionExercise>[
              exercise('o0', position: 0, movementId: 'Barbell Curl'),
              exercise('o1', position: 1, movementId: 'Skull Crusher'),
              exercise('o2', position: 2, movementId: 'Back Squat'),
            ],
          ),
        ),
      );
      await openTodaysWorkout(tester);

      await showOnWorkoutPage(tester, group);
      expect(inGroup(find.text('Barbell Curl')), findsOneWidget);
      expect(inGroup(find.text('Skull Crusher')), findsOneWidget);
      expect(inGroup(find.text('Back Squat')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('reordering the exercises (decision 2026-12-05-reorder-exercises, '
      'A)', () {
    final supersetGroup = find.byKey(
      const ValueKey<String>('fs-superset-group'),
    );
    Finder inGroup(Finder what) =>
        find.descendant(of: supersetGroup, matching: what);

    testWidgets('a workout in progress offers Reorder; the plan before Start '
        'and the finished summary do not', (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      expect(_reorderButton, findsNothing);

      await startWorkout(tester);
      await showOnWorkoutPage(tester, _reorderButton);
      expect(_reorderButton, findsOneWidget);
      expect(tester.widget<FsButton>(_reorderButton).label, 'Reorder');
      expect(
        tester.getSemantics(_reorderButton).label,
        'Reorder the exercises',
      );

      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      await _expectNowhereOnPage(tester, <Finder>[_reorderButton]);
    });

    testWidgets('Reorder shows one row for each exercise, the superset as one '
        'row with both its lifts, and Done brings the set rows back', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);

      expect(find.byType(FsNumberField), findsNothing);
      expect(finishWorkoutButton, findsNothing);
      expect(_reorderDone, findsOneWidget);
      for (var place = 0; place < 5; place++) {
        await showOnWorkoutPage(tester, _orderBlock(place));
        expect(
          find.descendant(
            of: _orderBlock(place),
            matching: find.text(_mondayOrder[place]),
          ),
          findsOneWidget,
        );
        expect(
          tester.getSemantics(_orderBlock(place)).label,
          '${_mondayOrder[place]}, ${place + 1} of 6',
        );
        expect(_orderHandle(place), findsOneWidget);
      }
      // The superset: one row, both lifts, A1 over A2.
      await showOnWorkoutPage(tester, _orderBlock(5));
      for (final name in <String>[
        'SUPERSET',
        'Cable Curl',
        'Cable Overhead Triceps Extension',
        'A1',
        'A2',
      ]) {
        expect(
          find.descendant(of: _orderBlock(5), matching: find.text(name)),
          findsOneWidget,
          reason: name,
        );
      }
      expect(
        tester.getSemantics(_orderBlock(5)).label,
        'Superset: Cable Curl, then Cable Overhead Triceps Extension, 6 of 6',
      );
      expect(_orderBlock(6), findsNothing);

      await showOnWorkoutPage(tester, _reorderDone);
      await tester.tap(_reorderDone);
      await tester.pumpAndSettle();
      expect(_orderBlock(0), findsNothing);
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(repsField(0, 0), findsOneWidget);
      await showOnWorkoutPage(tester, finishWorkoutButton);
      expect(finishWorkoutButton, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a screen reader moves an exercise with Move up and Move '
        'down; the order is stored and the set rows follow it', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await _openReorder(tester);

      // The first row cannot go up, and the last cannot go down.
      await showOnWorkoutPage(tester, _orderBlock(0));
      expect(_offers(tester, _orderBlock(0), 'Move up'), isFalse);
      expect(_offers(tester, _orderBlock(0), 'Move down'), isTrue);
      await showOnWorkoutPage(tester, _orderBlock(5));
      expect(_offers(tester, _orderBlock(5), 'Move up'), isTrue);
      expect(_offers(tester, _orderBlock(5), 'Move down'), isFalse);

      await _screenReader(tester, _orderBlock(0), 'Move down');
      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        ..._mondayOrder.skip(2),
      ]);
      expect(
        tester.getSemantics(_orderBlock(1)).label,
        'Barbell Back Squat, 2 of 6',
      );

      await _screenReader(tester, _orderBlock(2), 'Move up');
      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Bent-Over Row',
        'Barbell Back Squat',
        ..._mondayOrder.skip(3),
      ]);

      await showOnWorkoutPage(tester, _reorderDone);
      await tester.tap(_reorderDone);
      await tester.pumpAndSettle();
      // The squat's rows went with it, with what he typed.
      await showOnWorkoutPage(tester, repsField(2, 0));
      expect(_typed(tester, repsField(2, 0)), '5');
      _expectCard(repsField(2, 0), 'Barbell Back Squat');
      await showOnWorkoutPage(tester, repsField(1, 0));
      _expectCard(repsField(1, 0), 'Barbell Bent-Over Row');
      await showOnWorkoutPage(tester, repsField(0, 0));
      _expectCard(repsField(0, 0), 'Dumbbell Bench Press');
      final stored = (await app.savedSession(tester, _monday))!;
      expect(stored.exercises[2].sets.first.reps, 5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Move picker keeps the current session, whole superset, '
        'sets and rest timer through relaunch', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _tapOnPage(tester, _rest('go', 6));
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      final before = (await app.savedSession(tester, _monday))!;
      expect(before.exercises.last.restEndsAtUtc, isNotNull);
      await _openReorder(tester);
      expect(tester.testTextInput.isVisible, isFalse);

      await _chooseMove(tester, 0, 'Move down');
      await _chooseMove(tester, 1, 'Move to end');
      await _chooseMove(tester, 4, 'Move to start');
      await _chooseMove(tester, 2, 'Move up');
      const placements = <int>[5, 6, 2, 1, 3, 4, 0];
      expect(await _storedOrder(tester, app), <String>[
        for (final place in placements) _mondayOrder[place],
      ]);
      await _tapOnPage(tester, _reorderDone);

      app.clock.time = liftingEvening.add(const Duration(seconds: 10));
      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);
      final after = (await app.savedSession(tester, _monday))!;
      expect(after.id, before.id);
      expect(after.superset, <int>[0, 1]);
      expect(after.exercises.map((e) => e.id), <String>[
        for (final place in placements) before.exercises[place].id,
      ]);
      expect(
        after.exercises.last.sets.first.id,
        before.exercises.first.sets.first.id,
      );
      expect(after.exercises.last.sets.first.reps, 5);
      expect(after.exercises.last.sets.first.weightLb, 135);
      expect(
        after.exercises[1].restEndsAtUtc,
        before.exercises.last.restEndsAtUtc,
      );
      await showOnWorkoutPage(tester, repsField(6, 0));
      _expectCard(repsField(6, 0), 'Barbell Back Squat');
      expect(_typed(tester, repsField(6, 0)), '5');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Move picker offers only valid directions and Cancel '
        'makes no change even after two requests', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _moveButton(0));
      final open = tester.widget<FsButton>(_moveButton(0)).onPressed!;
      open();
      open();
      await tester.pumpAndSettle();
      expect(_moveDialog, findsOneWidget);
      expect(_moveChoice('Move up'), findsNothing);
      expect(_moveChoice('Move to start'), findsNothing);
      expect(_moveChoice('Move down'), findsOneWidget);
      expect(_moveChoice('Move to end'), findsOneWidget);
      await tester.tap(_moveChoice('Cancel'));
      await tester.pumpAndSettle();
      expect(_moveDialog, findsNothing);
      expect(await _storedOrder(tester, app), _mondayOrder);
      expect(_reorderDone, findsOneWidget);
    });

    testWidgets('the Move picker uses the new position if an earlier move '
        'fails while the picker is open', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await _screenReader(tester, _orderBlock(2), 'Move up');
      await _tapOnPage(tester, _moveButton(1));
      expect(
        find.descendant(of: _moveDialog, matching: find.text(_mondayOrder[2])),
        findsOneWidget,
      );

      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), _mondayOrder);
      await tester.tap(_moveChoice('Move down'));
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), <String>[
        ..._mondayOrder.take(2),
        _mondayOrder[3],
        _mondayOrder[2],
        ..._mondayOrder.skip(4),
      ]);
    });

    testWidgets('the Move picker updates valid directions after a rollback '
        'takes a lift away from the start', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await _screenReader(tester, _orderBlock(1), 'Move up');
      await _tapOnPage(tester, _moveButton(0));
      expect(_moveChoice('Move up'), findsNothing);
      expect(_moveChoice('Move to start'), findsNothing);

      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), _mondayOrder);
      expect(_moveChoice('Move up'), findsOneWidget);
      expect(_moveChoice('Move to start'), findsOneWidget);
      await tester.tap(_moveChoice('Move up'));
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), <String>[
        _mondayOrder[1],
        _mondayOrder[0],
        ..._mondayOrder.skip(2),
      ]);
    });

    testWidgets('a refused Move choice uses the save notice and can be '
        'retried', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      (app.store.workouts as TestWorkoutRepository).failNextWrite = true;
      await _chooseMove(tester, 0, 'Move down');
      expect(await _storedOrder(tester, app), _mondayOrder);
      await showOnWorkoutPage(tester, _saveFailedNotice);
      expect(_saveFailedNotice, findsOneWidget);

      await _chooseMove(tester, 0, 'Move down');
      expect(await _storedOrder(tester, app), <String>[
        _mondayOrder[1],
        _mondayOrder[0],
        ..._mondayOrder.skip(2),
      ]);
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('the Move picker on a 320 by 568 screen at 3.12 times text '
        'size opens and chooses a destination with the keyboard', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      await tester.pumpAndSettle();
      await _openReorder(tester);
      final move = _moveButton(0);
      await showOnWorkoutPage(tester, move);
      Focus.of(
        tester.element(find.descendant(of: move, matching: find.text('MOVE'))),
      ).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_moveDialog, findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        Focus.of(tester.element(find.text('MOVE DOWN'))).hasPrimaryFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final end = find.text('MOVE TO END');
      expect(Focus.of(tester.element(end)).hasPrimaryFocus, isTrue);
      expect(end.hitTestable(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_moveDialog, findsNothing);
      expect(await _storedOrder(tester, app), <String>[
        ..._mondayOrder.skip(1),
        _mondayOrder[0],
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a covered workout or Move picker cannot act through the '
        'covering dialog', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _moveButton(0));
      final openMove = tester.widget<FsButton>(_moveButton(0)).onPressed!;
      final page = tester.element(find.byType(WorkoutPage));
      Future<void> cover() => showFsDialog<void>(
        page,
        builder: (context) => FsDialog(
          title: 'Covering dialog',
          children: const <Widget>[],
          actions: <Widget>[
            FsButton.ghost(
              label: 'Close cover',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );

      final overPage = cover();
      await tester.pumpAndSettle();
      openMove();
      await tester.pumpAndSettle();
      expect(_moveDialog, findsNothing);
      await tester.tap(find.text('CLOSE COVER'));
      await tester.pumpAndSettle();
      await overPage;

      await _tapOnPage(tester, _moveButton(0));
      final chooseMove = tester
          .widget<FsButton>(_moveChoice('Move down'))
          .onPressed!;
      final overPicker = cover();
      await tester.pumpAndSettle();
      chooseMove();
      await tester.pumpAndSettle();
      expect(find.text('CLOSE COVER'), findsOneWidget);
      await tester.tap(find.text('CLOSE COVER'));
      await tester.pumpAndSettle();
      await overPicker;
      await tester.tap(_moveChoice('Cancel'));
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), _mondayOrder);
    });

    testWidgets('a Move picker left open through a finish cannot reorder '
        'the locked workout', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await _tapOnPage(tester, _moveButton(0));
      final active = (await app.savedSession(tester, _monday))!;
      final workouts = app.store.workouts as TestWorkoutRepository;

      await tester.runAsync(
        () => workouts.finishAheadOfHeld(
          active.exercises.first.sets.first.id,
          active.id,
          app.clock.now(),
        ),
      );
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
      expect(await _storedOrder(tester, app), _mondayOrder);
      expect(_moveDialog, findsNothing);
      expect(_reorderDone, findsNothing);
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('a Move picker left open when the workout is replaced '
        'changes neither session', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await _tapOnPage(tester, _moveButton(0));
      final active = (await app.savedSession(tester, _monday))!;
      final workouts = app.store.workouts as TestWorkoutRepository;
      final replacement = newSession(
        'w-replacement',
        liftingEvening,
        owner: app.ownerId,
        exercises: <SessionExercise>[
          exercise('new-1', position: 0, movementId: 'Back Squat'),
          exercise('new-2', position: 1, movementId: 'Bench Press'),
        ],
      );
      await tester.runAsync(() async {
        await workouts.discardAheadOfHeld(
          active,
          await workouts.seen(active.ownerId, active.day),
        );
        await workouts.seedSession(replacement);
      });
      await tester.pumpAndSettle();
      expect(_moveDialog, findsNothing);
      expect(
        await tester.runAsync(() => workouts.readSessionById(active.id)),
        isNull,
      );
      final current = (await app.savedSession(tester, _monday))!;
      expect(current.id, replacement.id);
      expect(
        current.exercises.map((e) => e.id),
        replacement.exercises.map((e) => e.id),
      );
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('a Move picker opened under an earlier store closes by '
        'itself beneath another dialog even when the new store has matching '
        'session and exercise IDs', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await _tapOnPage(tester, _moveButton(0));
      final active = (await app.savedSession(tester, _monday))!;
      final choose = tester
          .widget<FsButton>(_moveChoice('Move down'))
          .onPressed!;
      final overPicker = showFsDialog<void>(
        tester.element(find.byType(WorkoutPage)),
        builder: (context) => FsDialog(
          title: 'Over the picker',
          children: const <Widget>[],
          actions: <Widget>[
            FsButton.ghost(
              label: 'Close cover',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final newStore = testStore();
      final workouts = newStore.workouts as TestWorkoutRepository;
      await tester.runAsync(
        () => workouts.seedSession(
          newSession(
            active.id,
            liftingEvening,
            owner: active.ownerId,
            superset: active.superset,
            exercises: <SessionExercise>[
              for (final e in active.exercises)
                exercise(
                  e.id,
                  position: e.position,
                  movementId: e.movementId,
                  name: 'Other store ${e.name}',
                  prescription: e.prescription,
                ),
            ],
          ),
        ),
      );
      final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(newStore),
            ...scope.overrides.skip(1),
          ],
          child: scope.child,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          const ValueKey<String>('fs-order-move'),
          skipOffstage: false,
        ),
        findsNothing,
      );
      expect(find.text('CLOSE COVER'), findsOneWidget);
      choose();
      await tester.pumpAndSettle();
      expect(find.text('CLOSE COVER'), findsOneWidget);
      await tester.tap(find.text('CLOSE COVER'));
      await tester.pumpAndSettle();
      await overPicker;
      expect(_moveDialog, findsNothing);
      final current = (await tester.runAsync(
        () => workouts.readSessionById(active.id),
      ))!;
      expect(
        current.exercises.map((e) => e.id),
        active.exercises.map((e) => e.id),
      );
      expect(await _storedOrder(tester, app), _mondayOrder);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the superset moves as one block, and keeps its group, its '
        'labels and its rest timer rule', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);

      await _screenReader(tester, _orderBlock(5), 'Move up');
      expect(await _storedOrder(tester, app), <String>[
        ..._mondayOrder.take(4),
        'Cable Curl',
        'Cable Overhead Triceps Extension',
        'Cable Face Pull',
      ]);
      expect((await app.savedSession(tester, _monday))!.superset, <int>[4, 5]);

      await _screenReader(tester, _orderBlock(4), 'Move up');
      await _screenReader(tester, _orderBlock(3), 'Move up');
      await _screenReader(tester, _orderBlock(2), 'Move up');
      await _screenReader(tester, _orderBlock(1), 'Move up');
      expect(await _storedOrder(tester, app), <String>[
        'Cable Curl',
        'Cable Overhead Triceps Extension',
        ..._mondayOrder.take(5),
      ]);
      expect((await app.savedSession(tester, _monday))!.superset, <int>[0, 1]);
      expect(_offers(tester, _orderBlock(0), 'Move up'), isFalse);

      await showOnWorkoutPage(tester, _reorderDone);
      await tester.tap(_reorderDone);
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, supersetGroup);
      expect(inGroup(find.text('Cable Curl')), findsOneWidget);
      expect(
        inGroup(find.text('Cable Overhead Triceps Extension')),
        findsOneWidget,
      );
      await showOnWorkoutPage(tester, repsField(0, 0));
      _expectCard(repsField(0, 0), 'Cable Curl');
      await showOnWorkoutPage(tester, repsField(2, 0));
      _expectCard(repsField(2, 0), 'Barbell Back Squat');
      await showOnWorkoutPage(tester, supersetGroup);
      final a1 = find.byKey(const ValueKey<String>('fs-superset-label-A1'));
      final a2 = find.byKey(const ValueKey<String>('fs-superset-label-A2'));
      expect(inGroup(a1), findsOneWidget);
      expect(tester.getTopLeft(a1).dy, lessThan(tester.getTopLeft(a2).dy));
      // The first of the two still has no timer; the second has a minute.
      expect(
        find.byKey(const ValueKey<String>('fs-rest-go-0'), skipOffstage: false),
        findsNothing,
      );
      await showOnWorkoutPage(tester, _supersetNote);
      expect(inGroup(_supersetNote), findsOneWidget);
      await showOnWorkoutPage(tester, _rest('go', 1));
      expect(inGroup(_rest('go', 1)), findsOneWidget);
      expect(_restTime(tester, 1), '1:00');
      expect(tester.takeException(), isNull);
    });

    testWidgets('he drags an exercise by its handle to another place', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(1));

      // Far enough that the row he drags ends inside the second half of
      // the next row: it then goes after it.
      final step = tester.getSize(_orderBlock(1)).height * 0.75;
      await tester.timedDrag(
        _orderHandle(0),
        Offset(0, step),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();

      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        ..._mondayOrder.skip(2),
      ]);
      expect(
        tester.getSemantics(_orderBlock(0)).label,
        'Dumbbell Bench Press, 1 of 6',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('at 3.12 times the text size on a small phone, the drag and '
        'the screen-reader actions work, and nothing overflows', (
      tester,
    ) async {
      final app = await pumpApp(
        tester,
        size: const Size(375, 667),
        textScale: 3.12,
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, startWorkoutButton);
      await startWorkout(tester);
      await _openReorder(tester);
      expect(tester.takeException(), isNull);

      await showOnWorkoutPage(tester, _orderBlock(1));
      await showOnWorkoutPage(tester, _orderBlock(0));
      // Drag the bottom of the first row just past the next row's middle
      // and release before the list scrolls at the edge of the tall rows.
      final step = tester.getSize(_orderBlock(1)).height * 0.6;
      await tester.drag(_orderHandle(0), Offset(0, step));
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        ..._mondayOrder.skip(2),
      ]);

      await _screenReader(tester, _orderBlock(5), 'Move up');
      expect((await app.savedSession(tester, _monday))!.superset, <int>[4, 5]);

      // Every row of the list, from the top to the foot.
      final position = tester
          .state<ScrollableState>(workoutScrollable)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await showOnWorkoutPage(tester, _reorderDone);
      await tester.tap(_reorderDone);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('close and reopen: the order he gave is still there', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await _screenReader(tester, _orderBlock(0), 'Move down');
      await _screenReader(tester, _orderBlock(1), 'Move down');

      app.clock.time = liftingEvening.add(const Duration(minutes: 3));
      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);

      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Bent-Over Row',
        'Barbell Back Squat',
        ..._mondayOrder.skip(3),
      ]);
      // He comes back to the set rows, in his order.
      expect(_orderBlock(0), findsNothing);
      for (final (place, name) in <(int, String)>[
        (0, 'Dumbbell Bench Press'),
        (1, 'Barbell Bent-Over Row'),
        (2, 'Barbell Back Squat'),
      ]) {
        await showOnWorkoutPage(tester, repsField(place, 0));
        _expectCard(repsField(place, 0), name);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('holding a tall reorder row at the lower viewport edge '
        'scrolls the list and drops the exercise farther down', (tester) async {
      final app = await pumpApp(
        tester,
        size: const Size(375, 667),
        textScale: 3.12,
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, startWorkoutButton);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(0));

      final position = tester
          .state<ScrollableState>(workoutScrollable)
          .position;
      final before = position.pixels;
      final start = tester.getCenter(_orderHandle(0));
      final edge = tester.getBottomLeft(workoutScrollable).dy - 12;
      final drag = await tester.startGesture(start);
      await drag.moveBy(Offset(0, edge - start.dy));
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(position.pixels, greaterThan(before));
      final midway = position.pixels;
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(position.pixels, greaterThan(midway));
      await drag.up();
      await tester.pumpAndSettle();

      final moved = await _storedOrder(tester, app);
      expect(moved.indexOf(_mondayOrder.first), greaterThan(0));
      expect(moved, unorderedEquals(_mondayOrder));
      expect(tester.takeException(), isNull);
    });

    testWidgets('next week the plan\'s order comes back, and "last time" is '
        'found by the exercise', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await _screenReader(tester, _orderBlock(0), 'Move down');
      await showOnWorkoutPage(tester, _reorderDone);
      await tester.tap(_reorderDone);
      await tester.pumpAndSettle();
      // The squat now stands second.
      await typeNumber(tester, repsField(1, 0), '5');
      await typeNumber(tester, weightField(1, 0), '135');
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);

      // Monday, November 16: the same workout, week 2.
      const nextMonday = LocalDate(2026, 11, 16);
      app.clock.time = DateTime(2026, 11, 16, 18);
      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);

      // Before Start: the plan's order.
      final first = find.byKey(
        const ValueKey<String>('fs-workout-row-planned-0'),
      );
      await showOnWorkoutPage(tester, first);
      expect(
        find.descendant(of: first, matching: find.text('Barbell Back Squat')),
        findsOneWidget,
      );
      await startWorkout(tester);
      expect(await _storedOrder(tester, app, nextMonday), _mondayOrder);
      expect((await app.savedSession(tester, nextMonday))!.superset, <int>[
        5,
        6,
      ]);
      // Last time's value stands beside the squat, first again today.
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(
        _text(tester, find.byKey(const ValueKey<String>('fs-last-0-0'))),
        '135×5',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('if the new order cannot be stored, the page says so and '
        'shows the order the store holds', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);

      workouts.failWrites = true;
      await _screenReader(tester, _orderBlock(0), 'Move down');

      expect(await _storedOrder(tester, app), _mondayOrder);
      await showOnWorkoutPage(tester, _orderBlock(0));
      expect(
        tester.getSemantics(_orderBlock(0)).label,
        'Barbell Back Squat, 1 of 6',
      );
      await showOnWorkoutPage(tester, _saveFailedNotice);
      expect(_saveFailedNotice, findsOneWidget);

      // The same move, tried again and stored, clears the notice.
      workouts.failWrites = false;
      await _screenReader(tester, _orderBlock(0), 'Move down');
      expect((await _storedOrder(tester, app)).take(2), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
      ]);
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('"Done" waits until the new order is stored or refused, so a '
        'box he types in never moves under him and loses what he typed', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);

      workouts.hold();
      await _screenReader(tester, _orderBlock(0), 'Move down');
      await showOnWorkoutPage(tester, _reorderDone);
      await tester.tap(_reorderDone);
      await tester.pumpAndSettle();
      // The order is still on its way: no box to type in yet.
      expect(repsField(0, 0), findsNothing);
      expect(_reorderDone, findsOneWidget);

      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();
      // Refused: the boxes come in the order the store holds, and the next
      // change that fails keeps what he typed in its box.
      expect(_reorderDone, findsNothing);
      expect(_saveFailedNotice, findsOneWidget);
      expect(await _storedOrder(tester, app), _mondayOrder);
      workouts.failNextWrite = true;
      await typeNumber(tester, repsField(0, 0), '9');
      expect(_typed(tester, repsField(0, 0)), '9');
    });

    testWidgets('a move refused after he opened the page again does not take '
        'the box he types in from him', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);
      workouts.hold();
      await _screenReader(tester, _orderBlock(0), 'Move down');
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();

      // The page shows the order he asked for, not the one still in the
      // store. He types in the squat's first box.
      await typeNumber(tester, repsField(1, 0), '9');
      _expectCard(repsField(1, 0), 'Barbell Back Squat');
      final typing = FocusManager.instance.primaryFocus;

      // The move is refused, and his change after it too: the squat goes
      // back to the top with him in its box.
      workouts.failNextWrite = true;
      workouts.failSets = true;
      workouts.release();
      await tester.pumpAndSettle();
      workouts.failSets = false;
      expect(FocusManager.instance.primaryFocus, same(typing));
      expect(tester.testTextInput.isVisible, isTrue);
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      _expectCard(repsField(0, 0), 'Barbell Back Squat');
      expect(_typed(tester, repsField(0, 0)), '9');
      expect(FocusManager.instance.primaryFocus, same(typing));
      expect(_saveFailedNotice, findsOneWidget);
      expect(await _storedOrder(tester, app), _mondayOrder);
    });

    testWidgets('"Done" tapped while a row he let go of still settles keeps '
        'the move', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(1));
      final step = tester.getSize(_orderBlock(1)).height * 0.75;
      await tester.timedDrag(
        _orderHandle(0),
        Offset(0, step),
        const Duration(milliseconds: 600),
      );
      await tester.pump(const Duration(milliseconds: 20));
      // The row is still coming down.
      expect(tester.hasRunningAnimations, isTrue);
      tester.widget<FsButton>(_reorderDone).onPressed!();
      await tester.pumpAndSettle();

      expect(_reorderDone, findsNothing);
      expect((await _storedOrder(tester, app)).take(2), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
      ]);
      _expectCard(repsField(1, 0), 'Barbell Back Squat');
    });

    testWidgets('"Done" tapped while a move is being stored also keeps a row '
        'he lets go of meanwhile', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);
      workouts.hold();
      await _screenReader(tester, _orderBlock(2), 'Move up');
      await showOnWorkoutPage(tester, _orderBlock(1));
      tester.widget<FsButton>(_reorderDone).onPressed!();
      await tester.pump();

      final step = tester.getSize(_orderBlock(1)).height * 0.75;
      await tester.timedDrag(
        _orderHandle(0),
        Offset(0, step),
        const Duration(milliseconds: 600),
      );
      await tester.pump(const Duration(milliseconds: 20));
      workouts.release();
      await tester.pumpAndSettle();

      expect(_reorderDone, findsNothing);
      expect((await _storedOrder(tester, app)).take(3), <String>[
        'Barbell Bent-Over Row',
        'Barbell Back Squat',
        'Dumbbell Bench Press',
      ]);
    });

    testWidgets('a drag that starts near a corner of the handle\'s box moves '
        'the row, not only one on the drawn lines', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(1));

      final box = tester.getRect(_orderHandle(0));
      expect(box.width, greaterThanOrEqualTo(44));
      expect(box.height, greaterThanOrEqualTo(44));
      final step = tester.getSize(_orderBlock(1)).height * 0.75;
      await tester.timedDragFrom(
        box.topLeft + const Offset(4, 4),
        Offset(0, step),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();

      expect((await _storedOrder(tester, app)).take(2), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
      ]);
    });

    testWidgets('a save that fails while he drags the same lift again: the '
        'drop moves the lift he picked up, not the one now at its old '
        'place', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);

      // The squat goes below the press; its save waits.
      workouts.hold();
      await _screenReader(tester, _orderBlock(0), 'Move down');
      expect(
        tester.getSemantics(_orderBlock(1)).label,
        'Barbell Back Squat, 2 of 6',
      );

      // He picks the squat up again.
      final row = tester.getSize(_orderBlock(2)).height;
      final drag = await tester.startGesture(tester.getCenter(_orderHandle(1)));
      await drag.moveBy(const Offset(0, 22));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(
        find.ancestor(
          of: _orderHandle(1),
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.elevation == 6,
          ),
        ),
        findsOneWidget,
      );

      // While he holds it, the first save fails: the page goes back to the
      // order the store holds, with the squat first again.
      workouts.failWrites = true;
      workouts.release();
      await tester.pump();
      await tester.pump();
      workouts.failWrites = false;
      expect(await _storedOrder(tester, app), _mondayOrder);

      // He drags it down two rows and a half, a little at a time, and
      // drops it.
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(Offset(0, row / 4));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();
      await tester.pumpAndSettle();

      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Bent-Over Row',
        'Barbell Romanian Deadlift',
        'Barbell Back Squat',
        ..._mondayOrder.skip(4),
      ]);
      expect((await app.savedSession(tester, _monday))!.superset, <int>[5, 6]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row he puts down where he picked it up stands there, also '
        'where a move that failed took it away while he held it', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(1));

      workouts.hold();
      _screenReaderNow(tester, _orderBlock(0), 'Move down');
      await tester.pumpAndSettle();
      // The squat is second now, and he picks it up.
      final drag = await tester.startGesture(tester.getCenter(_orderHandle(1)));
      await drag.moveBy(const Offset(0, 22));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(
        find.ancestor(
          of: _orderHandle(1),
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.elevation == 6,
          ),
        ),
        findsOneWidget,
      );
      workouts.failWrites = true;
      workouts.release();
      await tester.pump();
      await tester.pump();
      workouts.failWrites = false;
      expect(await _storedOrder(tester, app), _mondayOrder);
      await drag.up();
      await tester.pumpAndSettle();

      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        ..._mondayOrder.skip(2),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('while a set he typed has not saved, Reorder takes no tap, '
        'and what he typed stays in its box', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      await _typeAtTop(tester, repsField(0, 0), '7', failing: workouts);
      expect(_saveFailedNotice, findsOneWidget);
      workouts.failWrites = false;

      await showOnWorkoutPage(tester, _reorderButton);
      expect(tester.widget<FsButton>(_reorderButton).onPressed, isNull);
      await tester.tap(_reorderButton, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(_orderBlock(0), findsNothing);
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(_typed(tester, repsField(0, 0)), '7');
      expect(_hasKeyboard(tester, repsField(0, 0)), isTrue);
    });

    testWidgets('a set still being saved when he taps Reorder is waited for: '
        'if it fails, the set rows stay', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.hold();
      await _typeAtTop(tester, repsField(0, 0), '7');
      await showOnWorkoutPage(tester, _reorderButton);
      await tester.tap(_reorderButton);
      await tester.pump();

      workouts.failWrites = true;
      workouts.release();
      await tester.pumpAndSettle();
      workouts.failWrites = false;

      expect(_orderBlock(0), findsNothing);
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);
      expect(repsField(0, 0), findsOneWidget);
    });

    testWidgets('two taps on Reorder while a set is still being saved open '
        'the short rows once', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.hold();
      await _typeAtTop(tester, repsField(0, 0), '7');
      await showOnWorkoutPage(tester, _reorderButton);
      await tester.tap(_reorderButton);
      await tester.pump();
      await tester.tap(_reorderButton);
      await tester.pump();
      workouts.release();
      await tester.pumpAndSettle();

      await showOnWorkoutPage(tester, _orderBlock(0));
      expect(_orderBlock(0), findsOneWidget);
      expect(find.byType(FsNumberField), findsNothing);
      await showOnWorkoutPage(tester, _reorderDone);
      expect(_reorderDone, findsOneWidget);
    });

    testWidgets('Finish tapped while a tap on Reorder waits for a set: the '
        'set rows stay, and after "Fix it" no short rows are open', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.hold();
      await _typeAtTop(tester, repsField(0, 0), '5');
      await showOnWorkoutPage(tester, _reorderButton);
      await tester.tap(_reorderButton);
      await tester.pump();
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pump();
      workouts.release();
      await tester.pumpAndSettle();

      // Finish asks for the weight of the set with reps and none; the short
      // rows never open.
      final back = find.byKey(const ValueKey<String>('fs-finish-fix'));
      expect(back, findsOneWidget);
      expect(_orderBlock(0), findsNothing);
      await tester.tap(back);
      await tester.pumpAndSettle();

      expect(_orderBlock(0), findsNothing);
      await showOnWorkoutPage(tester, finishWorkoutButton);
      expect(finishWorkoutButton, findsOneWidget);
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(_typed(tester, repsField(0, 0)), '5');
      expect(tester.takeException(), isNull);
    });

    testWidgets('after a drag he cancels, Move up on the third row moves the '
        'third row, and the next row he drags is the one that moves', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);

      // He picks up the squat, and the drag is cancelled.
      final drag = await tester.startGesture(tester.getCenter(_orderHandle(0)));
      await drag.moveBy(const Offset(0, 8));
      await tester.pump();
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), _mondayOrder);

      await _screenReader(tester, _orderBlock(2), 'Move up');

      expect(await _storedOrder(tester, app), <String>[
        'Barbell Back Squat',
        'Barbell Bent-Over Row',
        'Dumbbell Bench Press',
        ..._mondayOrder.skip(3),
      ]);
    });

    /// Picks up the short row at [from] and drags it down past the next two.
    /// He has not let go of it.
    Future<TestGesture> dragPastTwo(WidgetTester tester, {int from = 0}) async {
      await showOnWorkoutPage(tester, _orderBlock(0));
      final step =
          tester.getSize(_orderBlock(from + 1)).height +
          tester.getSize(_orderBlock(from + 2)).height * 0.75;
      final drag = await tester.startGesture(
        tester.getCenter(_orderHandle(from)),
      );
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(Offset(0, step / 10));
        await tester.pump(const Duration(milliseconds: 40));
      }
      return drag;
    }

    testWidgets('a screen reader\'s move of another row while the row he let '
        'go of settles moves its own row, and the drop still moves the one he '
        'dragged, wherever it stands by then', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);

      final drag = await dragPastTwo(tester);
      await drag.up();
      await tester.pump(const Duration(milliseconds: 50));
      _screenReaderNow(tester, _orderBlock(2), 'Move to the start');
      await tester.pumpAndSettle();

      expect(await _storedOrder(tester, app), <String>[
        'Barbell Bent-Over Row',
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        ..._mondayOrder.skip(3),
      ]);
      expect(tester.takeException(), isNull);

      // And nothing is left picked up.
      await _screenReader(tester, _orderBlock(2), 'Move up');
      expect(await _storedOrder(tester, app), <String>[
        'Barbell Bent-Over Row',
        'Barbell Back Squat',
        'Dumbbell Bench Press',
        ..._mondayOrder.skip(3),
      ]);
    });

    for (final (action, place, expected) in <(String, int, List<String>)>[
      (
        'Move up',
        2,
        <String>[
          'Barbell Bent-Over Row',
          'Dumbbell Bench Press',
          'Barbell Back Squat',
          'Barbell Romanian Deadlift',
        ],
      ),
      (
        'Move down',
        1,
        <String>[
          'Barbell Bent-Over Row',
          'Dumbbell Bench Press',
          'Barbell Back Squat',
          'Barbell Romanian Deadlift',
        ],
      ),
      (
        'Move down',
        2,
        <String>[
          'Dumbbell Bench Press',
          'Barbell Back Squat',
          'Barbell Bent-Over Row',
          'Barbell Romanian Deadlift',
        ],
      ),
    ]) {
      testWidgets('a screen reader\'s "$action" on row ${place + 1} while the '
          'row he let go of comes down moves it one place in the order the '
          'workout has by then', (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        await _openReorder(tester);
        final drag = await dragPastTwo(tester);
        await drag.up();
        await tester.pump(const Duration(milliseconds: 50));
        _screenReaderNow(tester, _orderBlock(place), action);
        await tester.pumpAndSettle();
        expect(await _storedOrder(tester, app), <String>[
          ...expected,
          ..._mondayOrder.skip(4),
        ]);
      });
    }

    // The second row dropped past the next two: the order is then squat, row,
    // deadlift, bench press.
    for (final (action, place, expected) in <(String, int, List<String>)>[
      (
        'Move up',
        2,
        <String>[
          'Barbell Bent-Over Row',
          'Barbell Back Squat',
          'Barbell Romanian Deadlift',
          'Dumbbell Bench Press',
        ],
      ),
      (
        'Move down',
        3,
        <String>[
          'Barbell Back Squat',
          'Barbell Bent-Over Row',
          'Dumbbell Bench Press',
          'Barbell Romanian Deadlift',
        ],
      ),
    ]) {
      testWidgets('the same for "$action" with a row from the middle dropped '
          'past the one he moves: it goes the way he asked, one place', (
        tester,
      ) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        await _openReorder(tester);
        final drag = await dragPastTwo(tester, from: 1);
        await drag.up();
        await tester.pump(const Duration(milliseconds: 50));
        _screenReaderNow(tester, _orderBlock(place), action);
        await tester.pumpAndSettle();
        expect(await _storedOrder(tester, app), <String>[
          ...expected,
          ..._mondayOrder.skip(4),
        ]);
      });
    }

    testWidgets('a row let go of when it is drawn lifted but has not begun to '
        'rise is moved, and nothing is left picked up', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(0));
      final step =
          tester.getSize(_orderBlock(1)).height +
          tester.getSize(_orderBlock(2)).height * 0.75;

      final drag = await tester.startGesture(tester.getCenter(_orderHandle(0)));
      await drag.moveBy(const Offset(0, 8));
      // The frame that draws it lifted, with no time gone by.
      await tester.pump(Duration.zero);
      await drag.moveBy(Offset(0, step));
      await drag.up();
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Bent-Over Row',
        'Barbell Back Squat',
        ..._mondayOrder.skip(3),
      ]);

      // The rows take a drag and a screen reader's move again.
      await _screenReader(tester, _orderBlock(2), 'Move up');
      final again = await dragPastTwo(tester);
      await again.up();
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), <String>[
        'Barbell Back Squat',
        'Barbell Bent-Over Row',
        'Dumbbell Bench Press',
        ..._mondayOrder.skip(3),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('after a move that did not save, a row put down where it was '
        'does not take the notice away', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);
      workouts.failWrites = true;
      await _screenReader(tester, _orderBlock(0), 'Move down');
      workouts.failWrites = false;

      await showOnWorkoutPage(tester, _orderBlock(0));
      final drag = await tester.startGesture(tester.getCenter(_orderHandle(1)));
      await drag.moveBy(const Offset(0, 4));
      await tester.pump(const Duration(milliseconds: 300));
      await drag.up();
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), _mondayOrder);
      tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);
    });

    testWidgets('a screen reader\'s move of another row while he holds one, '
        'which he then puts down where it was, is kept', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(0));

      final drag = await tester.startGesture(tester.getCenter(_orderHandle(0)));
      await drag.moveBy(const Offset(0, 8));
      _screenReaderNow(tester, _orderBlock(1), 'Move up');
      await drag.up();
      await tester.pumpAndSettle();

      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        ..._mondayOrder.skip(2),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('while a row he let go of comes down, a screen reader hears '
        'each row\'s place in the new order', (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      final drag = await dragPastTwo(tester);
      await drag.up();
      await tester.pump(const Duration(milliseconds: 50));
      // The press is first now and the squat third; the rows are still drawn
      // at their old places.
      String heard(int drawn) => tester.getSemantics(_orderBlock(drawn)).label;
      expect(heard(1), 'Dumbbell Bench Press, 1 of 6');
      expect(heard(2), 'Barbell Bent-Over Row, 2 of 6');
      expect(heard(0), 'Barbell Back Squat, 3 of 6');
      // The squat can go up now, which it could not before.
      expect(_offers(tester, _orderBlock(0), 'Move up'), isTrue);
      expect(_offers(tester, _orderBlock(0), 'Move to the start'), isTrue);
      expect(_offers(tester, _orderBlock(0), 'Move down'), isTrue);
      expect(_offers(tester, _orderBlock(1), 'Move down'), isTrue);
      // The press is first. Flutter's list still offers "Move up" on it for
      // this quarter of a second; it stays where it is.
      if (_offers(tester, _orderBlock(1), 'Move up')) {
        _screenReaderNow(tester, _orderBlock(1), 'Move up');
      }
      await tester.pumpAndSettle();
      expect(heard(0), 'Dumbbell Bench Press, 1 of 6');
      expect(heard(1), 'Barbell Bent-Over Row, 2 of 6');
      expect(heard(2), 'Barbell Back Squat, 3 of 6');
      expect(_offers(tester, _orderBlock(0), 'Move up'), isFalse);
      expect(_offers(tester, _orderBlock(0), 'Move down'), isTrue);
    });

    testWidgets('a row that was first can be moved up while it comes down in '
        'its new place', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      final drag = await dragPastTwo(tester);
      await drag.up();
      await tester.pump(const Duration(milliseconds: 50));
      _screenReaderNow(tester, _orderBlock(0), 'Move up');
      await tester.pumpAndSettle();
      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        'Barbell Bent-Over Row',
        ..._mondayOrder.skip(3),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a move of other rows that fails while he holds a row, and '
        'then a move that takes its place: put down where it was, it leaves '
        'that move alone', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(0));

      workouts.hold();
      _screenReaderNow(tester, _orderBlock(2), 'Move down');
      await tester.pumpAndSettle();
      final drag = await tester.startGesture(tester.getCenter(_orderHandle(0)));
      await drag.moveBy(const Offset(0, 8));
      await tester.pump();
      workouts.failWrites = true;
      workouts.release();
      await tester.pump();
      await tester.pump();
      workouts.failWrites = false;
      expect(await _storedOrder(tester, app), _mondayOrder);
      _screenReaderNow(tester, _orderBlock(1), 'Move up');
      await drag.up();
      await tester.pumpAndSettle();

      expect(await _storedOrder(tester, app), <String>[
        'Dumbbell Bench Press',
        'Barbell Back Squat',
        ..._mondayOrder.skip(2),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a screen reader\'s move of another row before the row he '
        'picked up is drawn lifted moves its own row', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(0));

      final drag = await tester.startGesture(tester.getCenter(_orderHandle(0)));
      await drag.moveBy(const Offset(0, 8));
      _screenReaderNow(tester, _orderBlock(2), 'Move up');
      await tester.pump();
      await drag.cancel();
      await tester.pumpAndSettle();

      expect(await _storedOrder(tester, app), <String>[
        'Barbell Back Squat',
        'Barbell Bent-Over Row',
        'Dumbbell Bench Press',
        ..._mondayOrder.skip(3),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row let go of before the page has drawn it lifted, after a '
        'move that failed put the rows back, is the row that moves', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(0));
      final step =
          tester.getSize(_orderBlock(1)).height +
          tester.getSize(_orderBlock(2)).height * 0.75;

      workouts.hold();
      _screenReaderNow(tester, _orderBlock(1), 'Move up');
      await tester.pumpAndSettle();
      // The bench press is first now, and he picks it up.
      final drag = await tester.startGesture(tester.getCenter(_orderHandle(0)));
      await drag.moveBy(Offset(0, step));
      workouts.failWrites = true;
      workouts.release();
      await tester.idle();
      workouts.failWrites = false;
      await drag.moveBy(const Offset(0, 1));
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await _storedOrder(tester, app), <String>[
        'Barbell Back Squat',
        'Barbell Bent-Over Row',
        'Dumbbell Bench Press',
        ..._mondayOrder.skip(3),
      ]);

      await _screenReader(tester, _orderBlock(2), 'Move up');
      expect(await _storedOrder(tester, app), _mondayOrder);
    });

    testWidgets('Back tapped the moment he lets go of a row keeps the move', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      final drag = await dragPastTwo(tester);
      await drag.up();
      await tester.tap(find.text('‹ BACK'));
      // Before the row has settled.
      await tester.pump();
      const moved = <String>[
        'Dumbbell Bench Press',
        'Barbell Bent-Over Row',
        'Barbell Back Squat',
      ];
      expect((await _storedOrder(tester, app)).take(3), moved);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsNothing);
      expect(find.byType(TrainPage), findsOneWidget);
      expect(await _storedOrder(tester, app), <String>[
        ...moved,
        ..._mondayOrder.skip(3),
      ]);
      expect(tester.takeException(), isNull);

      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      _expectCard(repsField(0, 0), 'Dumbbell Bench Press');
    });

    testWidgets('a tap on the Train tab the moment he lets go of a row, which '
        'closes the page, keeps the move', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      final drag = await dragPastTwo(tester);
      await drag.up();
      await tester.tap(find.text('TRAIN'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsNothing);
      expect((await _storedOrder(tester, app)).take(3), <String>[
        'Dumbbell Bench Press',
        'Barbell Bent-Over Row',
        'Barbell Back Squat',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a move that could not be stored after he left the page is '
        'told when he is back, and holds nothing up', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _openReorder(tester);
      workouts.hold();
      await _screenReader(tester, _orderBlock(0), 'Move down');
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();

      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsOneWidget);
      _expectCard(repsField(0, 0), 'Barbell Back Squat');
      expect(await _storedOrder(tester, app), _mondayOrder);

      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
      expect(await _storedOrder(tester, app), _mondayOrder);
    });

    testWidgets('a screen reader is told how many short rows there are', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openReorder(tester);
      await showOnWorkoutPage(tester, _orderBlock(5));
      final counts = <int>[];
      final numbers = <String, int>{};
      String said(SemanticsNode node) {
        final words = StringBuffer(node.label);
        node.visitChildren((SemanticsNode child) {
          words.write(said(child));
          return true;
        });
        return words.toString();
      }

      bool visit(SemanticsNode node) {
        if (node.getSemanticsData().scrollChildCount case final int count) {
          counts.add(count);
        }
        if (node.indexInParent case final int number) {
          numbers[said(node)] = number;
        }
        node.visitChildren(visit);
        return true;
      }

      visit(tester.getSemantics(find.byType(WorkoutPage)));
      expect(counts, <int>[6]);
      expect(numbers, isNotEmpty);
      for (final MapEntry(key: label, value: number) in numbers.entries) {
        // "Barbell Back Squat, 1 of 6"; the superset is one row, the last.
        expect(label, contains('${number + 1} of 6'));
      }
      expect(numbers.values, contains(5));
    });

    testWidgets('while Finish is being saved, Reorder takes no tap', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');

      workouts.hold();
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
      await tester.tap(anyway);
      await tester.pump();

      await showOnWorkoutPage(tester, _reorderButton);
      expect(tester.widget<FsButton>(_reorderButton).onPressed, isNull);
      workouts.release();
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
    });
  });

  group('kill mid-set and relaunch (P07 acceptance 1, on the screen)', () {
    testWidgets('every entered set is there and the clock is right', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      await typeNumber(tester, repsField(0, 1), '5');
      await typeNumber(tester, weightField(0, 1), '137.5');
      // Mid-set: reps typed, weight not yet.
      await typeNumber(tester, repsField(0, 2), '4');
      await _tapOnPage(tester, _rest('go', 0));

      // The phone kills the app; 17 minutes later he opens it again.
      app.clock.time = liftingEvening.add(
        const Duration(minutes: 17, seconds: 5),
      );
      await relaunchApp(tester, app);

      // Train knows the workout is in progress.
      await openTab(tester, 'Train');
      expect(
        tester.widget<FsChevronRow>(trainTodayRow).subtitle,
        'Core · 45 min · In progress · Tap to continue',
      );
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();

      // The clock has kept running while the app was gone.
      expect(_text(tester, workoutClock), '17:05');
      expect(startWorkoutButton, findsNothing);
      // Every box holds what he typed.
      String shown(Finder field) => tester
          .widget<EditableText>(
            find.descendant(of: field, matching: find.byType(EditableText)),
          )
          .controller
          .text;
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(shown(repsField(0, 0)), '5');
      expect(shown(weightField(0, 0)), '135');
      expect(shown(repsField(0, 1)), '5');
      expect(shown(weightField(0, 1)), '137.5');
      expect(shown(repsField(0, 2)), '4');
      expect(shown(weightField(0, 2)), '');
      // The rest timer started before the kill ran out long ago.
      await showOnWorkoutPage(tester, _rest('go', 0));
      expect(_restTime(tester, 0), 'GO');
      expect(tester.takeException(), isNull);
    });
  });

  group('last time\'s values (review finding U3)', () {
    for (final holdHistory in [false, true]) {
      testWidgets(
        holdHistory
            ? 'a late last time read cannot overwrite the replacement store history'
            : 'last time uses the replacement store for matching workout IDs',
        (tester) async {
          final days = TestDayRepository();
          final base = testStore(days: days);
          final slow = holdHistory ? _SlowWorkoutHistory(days) : null;
          final first = slow == null
              ? base
              : LocalStore(
                  ownerId: base.ownerId,
                  days: days,
                  workouts: slow,
                  journal: base.journal,
                  settings: base.settings,
                  close: base.close,
                );
          final second = testStore();
          await tester.runAsync(() async {
            for (final (store, weight, reps) in [
              (first, 135.0, 5),
              (second, 95.0, 8),
            ]) {
              final workouts = store.workouts;
              await workouts.seedSession(
                newSession(
                  'same',
                  liftingEvening,
                  owner: store.ownerId,
                  exercises: [
                    exercise('current', position: 0, movementId: 'Back Squat'),
                  ],
                ),
              );
              await workouts.seedSession(
                newSession(
                  'earlier',
                  DateTime(2026, 11, 4, 18),
                  owner: store.ownerId,
                  exercises: [
                    exercise('prior', position: 0, movementId: 'Back Squat'),
                  ],
                ),
              );
              await workouts.setReps('prior-s0', reps);
              await workouts.setWeight('prior-s0', weight);
            }
          });

          await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
          await openTodaysWorkout(tester);
          final last = find.byKey(const ValueKey('fs-last-0-0'));
          if (slow == null) {
            expect(_text(tester, last), '135×5');
          } else {
            expect(slow.reading.isCompleted, isTrue);
            expect(last, findsNothing);
          }
          final page = tester.element(find.byType(WorkoutPage));
          final container = ProviderScope.containerOf(page, listen: false);
          final scope = tester.widget<ProviderScope>(
            find.byType(ProviderScope),
          );
          final model = workoutViewModelProvider(const WorkoutKey(_monday));
          // Keep the provider observed while the store-keyed page remounts.
          final subscription = container.listen(model, (_, _) {});
          addTearDown(subscription.close);
          final notifier = container.read(model.notifier);
          container.updateOverrides([
            localStoreProvider.overrideWithValue(second),
            ...scope.overrides.skip(1),
          ]);
          await tester.pumpAndSettle();
          expect(container.read(model.notifier), same(notifier));
          expect(_text(tester, last), '95×8');

          if (slow != null) {
            slow.releaseHistory.complete();
            await tester.pumpAndSettle();
            expect(slow.historyReturned.isCompleted, isTrue);
            expect(_text(tester, last), '95×8');
            container.invalidate(model);
            await tester.pumpAndSettle();
            expect(_text(tester, last), '95×8');
          }
        },
      );
    }

    testWidgets('stand beside each set, found by movement, not by position', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      // An earlier workout where the squat came third, after two other
      // lifts, and where the first exercise was a row.
      await tester.runAsync(() async {
        final workouts = app.store.workouts;
        await workouts.seedSession(
          newSession(
            'earlier',
            DateTime(2026, 11, 4, 18),
            owner: app.ownerId,
            exercises: <SessionExercise>[
              exercise('e-row', position: 0, movementId: 'Barbell Row'),
              exercise('e-press', position: 1, movementId: 'Overhead Press'),
              exercise(
                'e-squat',
                position: 2,
                movementId: 'Back Squat',
                name: 'Barbell Back Squat',
              ),
            ],
          ),
        );
        await workouts.setReps('e-row-s0', 8);
        await workouts.setWeight('e-row-s0', 95);
        await workouts.setReps('e-squat-s0', 5);
        await workouts.setWeight('e-squat-s0', 135);
        await workouts.setReps('e-squat-s1', 4);
        await workouts.setWeight('e-squat-s1', 140);
      });

      await openTodaysWorkout(tester);
      await startWorkout(tester);

      // Today the squat is first. Its rows show the squat's numbers, not
      // the numbers of what stood first last time.
      await showOnWorkoutPage(tester, repsField(0, 0));
      expect(find.text('LAST TIME · NOV 4'), findsWidgets);
      expect(
        _text(tester, find.byKey(const ValueKey<String>('fs-last-0-0'))),
        '135×5',
      );
      expect(
        _text(tester, find.byKey(const ValueKey<String>('fs-last-0-1'))),
        '140×4',
      );
      // No third set was logged last time.
      expect(find.byKey(const ValueKey<String>('fs-last-0-2')), findsNothing);
      expect(
        find.text('140 lb × 4 reps on your last working set'),
        findsOneWidget,
      );

      // The row is third today and was first then: still its own numbers.
      await showOnWorkoutPage(tester, repsField(2, 0));
      expect(
        _text(tester, find.byKey(const ValueKey<String>('fs-last-2-0'))),
        '95×8',
      );
      // A lift never done before has nothing beside it.
      await showOnWorkoutPage(tester, repsField(1, 0));
      expect(find.byKey(const ValueKey<String>('fs-last-1-0')), findsNothing);
    });

    testWidgets('stand beside the set they were logged in, when an earlier '
        'set was left empty', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      // An earlier workout where only the squat's second set was logged.
      await tester.runAsync(() async {
        final workouts = app.store.workouts;
        await workouts.seedSession(
          newSession(
            'earlier',
            DateTime(2026, 11, 4, 18),
            owner: app.ownerId,
            exercises: <SessionExercise>[
              exercise(
                'e-squat',
                position: 0,
                movementId: 'Back Squat',
                name: 'Barbell Back Squat',
              ),
            ],
          ),
        );
        await workouts.setReps('e-squat-s1', 4);
        await workouts.setWeight('e-squat-s1', 140);
      });

      await openTodaysWorkout(tester);
      await startWorkout(tester);

      await showOnWorkoutPage(tester, repsField(0, 0));
      // Set 1 was not logged last time, so nothing stands beside it.
      expect(find.byKey(const ValueKey<String>('fs-last-0-0')), findsNothing);
      expect(
        _text(tester, find.byKey(const ValueKey<String>('fs-last-0-1'))),
        '140×4',
      );
      expect(find.byKey(const ValueKey<String>('fs-last-0-2')), findsNothing);
      // The line above the sets still names the last set he logged.
      expect(
        find.text('140 lb × 4 reps on your last working set'),
        findsOneWidget,
      );
    });
  });

  group('the rest timer', () {
    testWidgets(
      'Go to lift tracks running and finished rest without changing it',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        final first = (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first;
        final go = find.byKey(const ValueKey('fs-go-to-lift'));
        final jump = find.byKey(ValueKey('fs-jump-rest-${first.id}'));
        await tapVisible(tester, go);
        expect(jump, findsNothing);
        await tapVisible(tester, find.text('CANCEL'));
        await _tapOnPage(tester, _rest('go', 0));
        app.clock.time = liftingEvening.add(const Duration(seconds: 45));
        await tester.pump(const Duration(seconds: 1));
        await _tapOnPage(tester, _rest('go', 6));
        await tapVisible(tester, go);
        expect(jump, findsOneWidget);
        expect(tester.widget<FsButton>(jump).label, 'Rest 1:15');
        expect(
          tester.getSemantics(jump).label,
          'Open rest timer for ${first.name}, lift 1. 75 seconds remaining',
        );
        final focus = Focus.of(
          tester.element(
            find.descendant(of: jump, matching: find.byType(Text)),
          ),
        );
        focus.requestFocus();
        await tester.pumpAndSettle();
        app.clock.time = liftingEvening.add(const Duration(seconds: 121));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.widget<FsButton>(jump).label, 'Rest • GO');
        expect(
          tester.getSemantics(jump).label,
          'Open rest timer for ${first.name}, lift 1. Rest is over',
        );
        final completed = tester.widget<FsButton>(jump);
        await tester.pump(const Duration(seconds: 2));
        expect(tester.widget<FsButton>(jump), same(completed));
        // A phone clock correction is not an edit to the timer.
        app.clock.time = liftingEvening.add(const Duration(seconds: 119));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.widget<FsButton>(jump).label, 'Rest 0:01');
        app.clock.time = liftingEvening.add(const Duration(seconds: 122));
        await tester.pump(const Duration(seconds: 1));
        expect(tester.widget<FsButton>(jump).label, 'Rest • GO');
        expect(focus.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog), findsNothing);
        expect(_rest('go', 0).hitTestable(), findsOneWidget);
        expect(_restTime(tester, 0), 'GO');
        expect(
          tester
              .getSemantics(find.byKey(const ValueKey('fs-rest-time-0')))
              .label,
          '${first.name}, lift 1. Rest is over',
        );
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'Selected rest timer',
        );
        expect(tester.testTextInput.isVisible, isFalse);
        final stored = (await app.savedSession(tester, _monday))!.exercises;
        expect(
          stored.first.restEndsAtUtc,
          liftingEvening.toUtc().add(const Duration(seconds: 120)),
        );
        expect(
          stored[6].restEndsAtUtc,
          liftingEvening.toUtc().add(const Duration(seconds: 105)),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Go to lift releases the rest marker when another view resets the timer',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        final first = (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first;
        final go = find.byKey(const ValueKey('fs-go-to-lift'));
        final jump = find.byKey(ValueKey('fs-jump-rest-${first.id}'));
        await _tapOnPage(tester, _rest('go', 0));
        await tapVisible(tester, go);
        expect(jump, findsOneWidget);
        await tester.tap(jump);
        await tester.pump();
        await tester.runAsync(
          () => app.store.workouts.setRest(
            first.id,
            baseSeconds: first.restBaseSeconds,
          ),
        );
        await tester.pumpAndSettle();
        await showOnWorkoutPage(tester, _rest('go', 0));
        expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Start');
        expect(
          find.byWidgetPredicate(
            (w) => w is Focus && w.debugLabel == 'Selected rest timer',
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Go to lift reaches a paused rest at large text and reset removes the shortcut',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        final first = (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first;
        final go = find.byKey(const ValueKey('fs-go-to-lift'));
        final jump = find.byKey(ValueKey('fs-jump-rest-${first.id}'));
        await _tapOnPage(tester, _rest('go', 0));
        app.clock.time = liftingEvening.add(const Duration(seconds: 30));
        await _tapOnPage(tester, _rest('go', 0));
        await showOnWorkoutPage(tester, _rest('go', 6));
        tester.view.physicalSize = const Size(320, 568);
        tester.platformDispatcher.textScaleFactorTestValue = 3.12;
        app.clock.time = liftingEvening.add(const Duration(minutes: 10));
        await tester.pumpAndSettle();
        await tapVisible(tester, go);
        expect(jump, findsOneWidget);
        expect(tester.widget<FsButton>(jump).label, 'Paused 1:30');
        await tapVisible(tester, jump);
        expect(_restTime(tester, 0), '1:30');
        expect(
          find.byKey(const ValueKey('fs-rest-time-0')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Resume');
        await _tapOnPage(tester, _rest('reset', 0));
        await tapVisible(tester, go);
        expect(jump, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('counts down from the rest the prescription writes', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, _rest('go', 0));

      // "rest 2 min".
      expect(_restTime(tester, 0), '2:00');
      expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Start');

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Pause');
      app.clock.time = liftingEvening.add(const Duration(seconds: 45));
      await tester.pump(const Duration(seconds: 1));
      expect(_restTime(tester, 0), '1:15');

      // It ends at an instant that is stored, not counted in memory.
      final stored = (await app.savedSession(tester, _monday))!.exercises.first;
      expect(
        stored.restEndsAtUtc,
        liftingEvening.toUtc().add(const Duration(seconds: 120)),
      );

      // At zero it says go.
      app.clock.time = liftingEvening.add(const Duration(seconds: 121));
      await tester.pump(const Duration(seconds: 1));
      expect(_restTime(tester, 0), 'GO');
      expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Start');
    });

    testWidgets('pauses, resumes, resets and moves by 15 seconds', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, _rest('reset', 0));

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      app.clock.time = liftingEvening.add(const Duration(seconds: 30));
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '1:30');
      expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Resume');
      // Paused, it does not move with the clock.
      app.clock.time = liftingEvening.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(_restTime(tester, 0), '1:30');

      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Pause');
      expect(_restTime(tester, 0), '1:30');

      // Running, +15 gives 15 more seconds now and next time.
      await tester.tap(_rest('more', 0));
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '1:45');

      await tester.tap(_rest('reset', 0));
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '2:15');
      expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Start');

      await tester.tap(_rest('less', 0));
      await tester.pumpAndSettle();
      await tester.tap(_rest('less', 0));
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '1:45');
      expect(
        (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.restBaseSeconds,
        105,
      );
    });

    testWidgets('never goes under 15 seconds or over 10 minutes', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, _rest('reset', 0));

      for (var i = 0; i < 12; i++) {
        await tester.tap(_rest('less', 0));
        await tester.pumpAndSettle();
      }
      expect(_restTime(tester, 0), '0:15');

      for (var i = 0; i < 45; i++) {
        await tester.tap(_rest('more', 0));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '10:00');
    });

    testWidgets('at ten minutes, +15 does not make a running rest longer; '
        'at fifteen seconds, −15 does not make it shorter', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, _rest('reset', 0));
      Future<DateTime?> endsAt() async => (await app.savedSession(
        tester,
        _monday,
      ))!.exercises.first.restEndsAtUtc;

      // Up to the longest rest, then start it.
      for (var i = 0; i < 40; i++) {
        await tester.tap(_rest('more', 0));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '10:00');
      final longest = await endsAt();
      expect(longest, liftingEvening.toUtc().add(const Duration(minutes: 10)));

      for (var i = 0; i < 3; i++) {
        await tester.tap(_rest('more', 0));
        await tester.pumpAndSettle();
      }
      expect(_restTime(tester, 0), '10:00');
      expect(await endsAt(), longest);
      // One step down from the limit does move it, by that step.
      await tester.tap(_rest('less', 0));
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '9:45');
      expect(await endsAt(), longest!.subtract(const Duration(seconds: 15)));

      // Down to the shortest rest, then start it.
      await tester.tap(_rest('reset', 0));
      await tester.pumpAndSettle();
      for (var i = 0; i < 45; i++) {
        await tester.tap(_rest('less', 0));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await tester.tap(_rest('go', 0));
      await tester.pumpAndSettle();
      expect(_restTime(tester, 0), '0:15');
      final shortest = await endsAt();
      expect(shortest, liftingEvening.toUtc().add(const Duration(seconds: 15)));

      for (var i = 0; i < 3; i++) {
        await tester.tap(_rest('less', 0));
        await tester.pumpAndSettle();
      }
      // Still running, and still fifteen seconds: it has not run out.
      expect(_restTime(tester, 0), '0:15');
      expect(await endsAt(), shortest);
      expect(tester.widget<FsButton>(_rest('go', 0)).label, 'Pause');
    });

    testWidgets('the first half of a superset has no timer; the second '
        'has a minute', (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      await showOnWorkoutPage(tester, _rest('go', 6));
      expect(_restTime(tester, 6), '1:00');
      expect(_rest('go', 5), findsNothing);
      expect(
        find.text('Superset: go straight to the next exercise, no rest.'),
        findsOneWidget,
      );
    });
  });

  group('the workout clock', () {
    testWidgets('shows the time since the session started', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      app.clock.time = liftingEvening.add(
        const Duration(minutes: 12, seconds: 34),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(_text(tester, workoutClock), '12:34');

      app.clock.time = liftingEvening.add(
        const Duration(hours: 1, minutes: 2, seconds: 3),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(_text(tester, workoutClock), '1:02:03');
    });
  });

  group('finishing', () {
    testWidgets('locks the workout into a summary and checks the Workout '
        'box on Today', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      await typeNumber(tester, repsField(0, 1), '5');
      await typeNumber(tester, weightField(0, 1), '140');
      app.clock.time = liftingEvening.add(const Duration(minutes: 42));

      await _tapOnPage(tester, finishWorkoutButton);
      // Sets are blank: he is asked, and may finish without them.
      expect(find.text('SOME SETS ARE BLANK'), findsOneWidget);
      expect(
        find.text('• Barbell Back Squat, Set 3: nothing entered'),
        findsOneWidget,
      );
      expect(find.text('• and 11 more'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pumpAndSettle();

      // A locked summary: no boxes, no buttons, the time it took.
      expect(lockedSummary, findsOneWidget);
      expect(find.byType(FsNumberField), findsNothing);
      expect(finishWorkoutButton, findsNothing);
      expect(startWorkoutButton, findsNothing);
      expect(find.text('FINISHED IN'), findsOneWidget);
      expect(_text(tester, workoutClock), '42:00');
      expect(find.text('Finished at 6:42 PM. Locked.'), findsOneWidget);
      expect(find.text('1,375'), findsOneWidget); // 5 x 135 + 5 x 140
      expect(find.text('LB VOLUME'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      // The count's label and the section's heading.
      expect(find.text('WORK SETS'), findsNWidgets(2));
      expect(find.text('5 reps × 135 lb'), findsOneWidget);
      expect(find.text('5 reps × 140 lb'), findsOneWidget);
      expect(find.text('Not logged'), findsWidgets);
      // The clock has stopped.
      app.clock.time = liftingEvening.add(const Duration(hours: 3));
      await tester.pump(const Duration(seconds: 2));
      expect(_text(tester, workoutClock), '42:00');

      final session = (await app.savedSession(tester, _monday))!;
      expect(session.finished, isTrue);
      expect(
        session.finishedAtUtc,
        liftingEvening.add(const Duration(minutes: 42)).toUtc(),
      );

      // Train says so.
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(_trainStatus(tester), 'WORKOUT COMPLETE');
      final today = tester.widget<FsChevronRow>(trainTodayRow);
      expect(today.mark, FsRowMark.check);
      expect(today.subtitle, 'Core · 45 min · Finished · Tap to view');
      expect(
        tester
            .widget<FsChevronRow>(
              find.byKey(const ValueKey<String>('fs-week-2026-11-09')),
            )
            .mark,
        FsRowMark.check,
      );

      // The Workout box on Today has checked itself.
      await openTab(tester, 'Today');
      await showBox(tester, 't_workout');
      final workoutBox = tester.widget<FsBoxRow>(box('t_workout'));
      expect(workoutBox.checked, isTrue);
      expect(workoutBox.subtitle, 'Finished in Train');
      await scrollTodayToTop(tester);
      expect(find.text('1/7'), findsOneWidget);
      expect(find.text('1 OF 4'), findsOneWidget);
      // Decision Q6: the streak counts devotional days, not workouts.
      expect(find.text('0 DAYS'), findsOneWidget);
      expect(await app.savedDoneDays(tester), {
        _monday: {DayItems.workout},
      });
    });

    testWidgets('twice records one completion (P07 acceptance 2)', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, finishWorkoutButton);

      // Two taps on Finish before the page has redrawn.
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
      await tester.tap(anyway);
      await tester.tap(anyway, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);

      // And a finish replayed straight at the store, an hour later.
      final session = (await app.savedSession(tester, _monday))!;
      final again = await tester.runAsync(
        () => app.store.workouts.finishSession(
          session.id,
          liftingEvening.add(const Duration(hours: 1)),
        ),
      );

      expect(again, FinishOutcome.alreadyFinished);
      final events = await app.savedEvents(tester, _monday, DayItems.workout);
      expect(events, hasLength(1));
      expect(events.single.id, session.finishEventId);
      expect(
        (await app.savedSession(tester, _monday))!.finishedAtUtc,
        liftingEvening.toUtc(),
      );
      expect((app.store.days as TestDayRepository).saveAttempts, 1);
    });

    testWidgets(
      'Fix it reveals the first required field without opening the keyboard',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        await typeNumber(tester, repsField(0, 0), '5');
        await typeNumber(tester, repsField(0, 1), '8');
        await _tapOnPage(tester, finishWorkoutButton);
        expect(weightField(0, 0).hitTestable(), findsNothing);
        await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
        await tester.pumpAndSettle();

        expect(weightField(0, 0).hitTestable(), findsOneWidget);
        expect(tester.widget<FsNumberField>(weightField(0, 0)).invalid, isTrue);
        expect(tester.widget<FsNumberField>(weightField(0, 1)).invalid, isTrue);
        expect(tester.testTextInput.isVisible, isFalse);
        final saved = (await app.savedSession(tester, _monday))!;
        expect(saved.finished, isFalse);
        expect(saved.exercises.first.sets.first.weightLb, isNull);
        expect(saved.exercises.first.sets.first.reps, 5);
      },
    );

    testWidgets('dismissing a required correction keeps Finish in view', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await _tapOnPage(tester, finishWorkoutButton);
      expect(find.text('FIX THIS SET FIRST'), findsOneWidget);
      await systemBack(tester);
      await tester.pumpAndSettle();
      expect(finishWorkoutButton.hitTestable(), findsOneWidget);
      expect(weightField(0, 0).hitTestable(), findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
    });

    testWidgets(
      'Fix it reveals the warm-up and then the superset at large text',
      (tester) async {
        final app = await pumpApp(
          tester,
          clock: TestClock(liftingEvening),
          size: const Size(375, 667),
          textScale: 3.12,
        );
        await openTodaysWorkout(tester);
        await showOnWorkoutPage(tester, startWorkoutButton);
        await startWorkout(tester);
        await _tapOnPage(
          tester,
          find.byKey(const ValueKey<String>('fs-warm-up-0')),
        );
        await typeNumber(tester, repsField(0, 0), '4');
        await typeNumber(tester, repsField(5, 0), '10');

        for (final (exercise, weight) in [(0, '45'), (5, '20')]) {
          // At 3.12× this workout exceeds the default test scroll limit.
          await tester.scrollUntilVisible(
            finishWorkoutButton,
            380,
            scrollable: workoutScrollable,
            maxScrolls: 120,
          );
          await tapVisible(tester, finishWorkoutButton);
          await tapVisible(
            tester,
            find.byKey(const ValueKey<String>('fs-finish-fix')),
          );
          final target = weightField(exercise, 0);
          expect(target.hitTestable(), findsOneWidget);
          expect(tester.widget<FsNumberField>(target).invalid, isTrue);
          expect(tester.testTextInput.isVisible, isFalse);
          await typeNumber(tester, target, weight);
        }
        final session = (await app.savedSession(tester, _monday))!;
        expect(session.exercises.first.sets.first.isWarmUp, isTrue);
        expect(session.exercises.first.sets.first.weightLb, 45);
        expect(session.exercises[5].sets.first.weightLb, 20);
        expect(session.finished, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Fix it does not override a user who takes over the scroll', (
      tester,
    ) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '6');
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
      await tester.pump();
      final position = tester
          .state<ScrollableState>(workoutScrollable)
          .position;
      expect(position.extentBefore, greaterThan(100));
      position.jumpTo(position.pixels - 80);
      final desired = position.pixels;
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(desired, 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'leaving during Fix it cancels the reveal when the app returns',
      (tester) async {
        await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        await typeNumber(tester, repsField(0, 0), '5');
        await _tapOnPage(tester, finishWorkoutButton);
        await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
        await tester.pump();
        final position = tester
            .state<ScrollableState>(workoutScrollable)
            .position;
        final before = position.pixels;
        expect(position.extentBefore, greaterThan(100));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(position.pixels, closeTo(before, 1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Fix it can seek the other side after the workout moved', (
      tester,
    ) async {
      await pumpApp(
        tester,
        clock: TestClock(liftingEvening),
        size: const Size(375, 667),
        textScale: 2,
      );
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, startWorkoutButton);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      final position = tester
          .state<ScrollableState>(workoutScrollable)
          .position;
      await _tapOnPage(tester, finishWorkoutButton);
      // A slow read can finish after he has left the end of the list.
      position.jumpTo(position.maxScrollExtent * .38);
      await tester.pumpAndSettle();
      expect(position.extentBefore, lessThan(position.extentAfter));
      expect(weightField(0, 0), findsNothing);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-finish-fix')),
      );
      expect(weightField(0, 0).hitTestable(), findsOneWidget);
    });

    testWidgets(
      'a retained Finish action cannot open a question in another store',
      (tester) async {
        final first = testStore();
        final second = testStore();
        await tester.runAsync(() async {
          for (final store in [first, second]) {
            await store.workouts.seedSession(
              newSession('same', liftingEvening, owner: store.ownerId),
            );
          }
        });
        await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await showOnWorkoutPage(tester, finishWorkoutButton);
        final stale = tester.widget<FsButton>(finishWorkoutButton).onPressed!;
        final replacement = await pumpApp(
          tester,
          store: second,
          clock: TestClock(liftingEvening),
        );
        await showOnWorkoutPage(tester, finishWorkoutButton);
        stale();
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog), findsNothing);
        expect(
          (await replacement.savedSession(tester, _monday))!.finished,
          isFalse,
        );
        expect(await replacement.savedDoneDays(tester), isEmpty);
        await _tapOnPage(tester, finishWorkoutButton);
        expect(find.byType(FsDialog), findsOneWidget);
      },
    );

    testWidgets('old workout disappears while the next store is loading', (
      tester,
    ) async {
      final first = testStore();
      await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '9');
      expect(weightField(0, 0), findsOneWidget);
      final days = TestDayRepository();
      final second = testStore(days: days);
      final slow = _SlowSessionFeed(days)..pending = Completer<void>();
      await pumpApp(
        tester,
        store: LocalStore(
          ownerId: second.ownerId,
          days: days,
          workouts: slow,
          journal: second.journal,
          settings: second.settings,
          close: second.close,
        ),
        clock: TestClock(liftingEvening),
      );
      expect(weightField(0, 0), findsNothing);
      expect(find.text('9'), findsNothing);
      slow.pending!.complete();
      slow.pending = null;
      await tester.pumpAndSettle();
      expect(startWorkoutButton, findsOneWidget);
    });

    for (final leave in [false, true]) {
      testWidgets(
        'Fix it follows a stored edit ahead of the workout feed (left screen: $leave)',
        (tester) async {
          final days = TestDayRepository();
          final slow = _SlowSessionFeed(days);
          final first = testStore(days: days);
          final app = await pumpApp(
            tester,
            store: LocalStore(
              ownerId: first.ownerId,
              days: days,
              workouts: slow,
              journal: first.journal,
              settings: first.settings,
              close: first.close,
            ),
            clock: TestClock(liftingEvening),
          );
          await openTodaysWorkout(tester);
          await startWorkout(tester);
          slow.pending = Completer<void>();
          await typeNumber(tester, repsField(0, 0), '5');
          await _tapOnPage(tester, finishWorkoutButton);
          expect(weightField(0, 0).hitTestable(), findsNothing);
          await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
          await tester.pumpAndSettle();
          if (leave) {
            await openTab(tester, 'Today');
            await openTab(tester, 'Train');
            expect(finishWorkoutButton.hitTestable(), findsOneWidget);
          }
          slow.pending!.complete();
          slow.pending = null;
          await tester.pumpAndSettle();
          if (leave) {
            expect(finishWorkoutButton.hitTestable(), findsOneWidget);
            expect(weightField(0, 0).hitTestable(), findsNothing);
          } else {
            expect(weightField(0, 0).hitTestable(), findsOneWidget);
            expect(
              tester.widget<FsNumberField>(weightField(0, 0)).invalid,
              isTrue,
            );
          }
          expect(tester.testTextInput.isVisible, isFalse);
          expect((await app.savedSession(tester, _monday))!.finished, isFalse);
        },
      );
    }

    for (final correction in [true, false]) {
      testWidgets(
        'Finish question is removed when another store opens the same workout ID (correction: $correction)',
        (tester) async {
          final first = testStore();
          final second = testStore();
          await tester.runAsync(() async {
            for (final store in [first, second]) {
              await store.workouts.seedSession(
                newSession('same', liftingEvening, owner: store.ownerId),
              );
            }
            if (correction) await first.workouts.setReps('same-squat-s0', 5);
          });
          await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
          await openTodaysWorkout(tester);
          await _tapOnPage(tester, finishWorkoutButton);
          expect(find.byType(FsDialog), findsOneWidget);
          final replacement = await pumpApp(
            tester,
            store: second,
            clock: TestClock(liftingEvening),
          );
          expect(find.byType(FsDialog), findsNothing);
          expect(
            (await replacement.savedSession(tester, _monday))!.finished,
            isFalse,
          );
          expect(await replacement.savedDoneDays(tester), isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('a set with reps and no weight has to be fixed first', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');

      await _tapOnPage(tester, finishWorkoutButton);

      expect(find.text('FIX THIS SET FIRST'), findsOneWidget);
      expect(
        find.text('• Barbell Back Squat, Set 1: add the weight'),
        findsOneWidget,
      );
      // There is no way past it from here.
      expect(
        find.byKey(const ValueKey<String>('fs-finish-anyway')),
        findsNothing,
      );
      expect(
        tester.widget<FsDialog>(find.byType(FsDialog)).tone,
        FsDialogTone.warning,
      );
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
      await tester.pumpAndSettle();

      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      // The box that is missing its number is outlined.
      await showOnWorkoutPage(tester, weightField(0, 0));
      expect(tester.widget<FsNumberField>(weightField(0, 0)).invalid, isTrue);
      expect(tester.widget<FsNumberField>(repsField(0, 0)).invalid, isFalse);

      // Fixed, the workout finishes.
      await typeNumber(tester, weightField(0, 0), '135');
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
    });

    Finder reviewSetRows() => find.descendant(
      of: find.byType(FsDialog),
      matching: find.byType(FsChevronRow),
    );

    testWidgets(
      'Review set uses the same row after it became counted with the question open',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        await typeNumber(tester, weightField(0, 1), '140');
        await _tapOnPage(tester, finishWorkoutButton);
        final before = (await app.savedSession(tester, _monday))!;
        final setId = before.exercises.first.sets[1].id;
        await tester.runAsync(() => app.store.workouts.setReps(setId, 6));
        await tester.pumpAndSettle();
        await tester.tap(reviewSetRows().at(1));
        await tester.pumpAndSettle();
        expect(repsField(0, 1).hitTestable(), findsOneWidget);
        final saved = (await app.savedSession(tester, _monday))!;
        expect(saved.finished, isFalse);
        expect(saved.exercises.first.sets[1].reps, 6);
        expect(saved.exercises.first.sets[1].weightLb, 140);
        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets(
      'Review set survives a viewport correction while rows are being built',
      (tester) async {
        await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        await typeNumber(tester, weightField(0, 1), '140');
        await _tapOnPage(tester, finishWorkoutButton);
        await tester.tap(reviewSetRows().at(1));
        await tester.pump();
        final position = tester
            .state<ScrollableState>(workoutScrollable)
            .position;
        expect(position.extentBefore, greaterThan(100));
        // Simulate RenderViewport correcting its estimate when preceding rows
        // first enter layout. A real scroll, in contrast, must cancel the jump.
        position.correctBy(-47);
        await tester.pumpAndSettle();
        expect(repsField(0, 1).hitTestable(), findsOneWidget);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'Selected workout set',
        );
      },
    );

    testWidgets(
      'Review set returns to a weight without counting or changing it',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        await typeNumber(tester, weightField(0, 1), '140');
        await _tapOnPage(tester, finishWorkoutButton);
        expect(repsField(0, 1).hitTestable(), findsNothing);
        expect(reviewSetRows(), findsNWidgets(8));
        final second = reviewSetRows().at(1);
        expect(
          tester.getSemantics(second).label,
          contains('Set 2: a weight but no reps'),
        );
        await tester.tap(second);
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog), findsNothing);
        expect(repsField(0, 1).hitTestable(), findsOneWidget);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(tester.widget<FsNumberField>(repsField(0, 1)).invalid, isFalse);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'Selected workout set',
        );
        // A native focus event is sent by the keyed render object. A
        // labelled descendant alone cannot receive an ancestor's event.
        final landing = find
            .descendant(
              of: find.byWidgetPredicate(
                (widget) =>
                    widget is Focus &&
                    widget.debugLabel == 'Selected workout set',
              ),
              matching: find.byWidgetPredicate(
                (widget) => widget.key is GlobalKey,
              ),
            )
            .first;
        expect(
          tester.renderObject(landing).debugSemantics?.label,
          contains('Barbell Back Squat, Set 2'),
        );
        expect(
          find.bySemanticsLabel(RegExp(r'Barbell Back Squat, Set 2')),
          findsWidgets,
        );
        final saved = (await app.savedSession(tester, _monday))!;
        expect(saved.finished, isFalse);
        expect(saved.exercises.first.sets[1].weightLb, 140);
        expect(saved.exercises.first.sets[1].reps, isNull);
        expect(await app.savedDoneDays(tester), isEmpty);
        await typeNumber(tester, repsField(0, 1), '5');
        await _finish(tester);
        expect(lockedSummary, findsOneWidget);
        expect(find.text('700'), findsOneWidget);
      },
    );

    testWidgets(
      'Review set finds a later blank at large text; a second tap cannot dismiss the workout',
      (tester) async {
        final app = await pumpApp(
          tester,
          clock: TestClock(liftingEvening),
          size: const Size(360, 640),
          textScale: 2,
        );
        await openTodaysWorkout(tester);
        await showOnWorkoutPage(tester, startWorkoutButton);
        await startWorkout(tester);
        await tester.scrollUntilVisible(
          finishWorkoutButton,
          340,
          scrollable: workoutScrollable,
          maxScrolls: 120,
        );
        await tapVisible(tester, finishWorkoutButton);
        expect(reviewSetRows(), findsNWidgets(8));
        final selected = reviewSetRows().last;
        final session = (await app.savedSession(tester, _monday))!;
        final id = checkBeforeFinish(session).uncounted[7].setId;
        final pick = tester.widget<FsChevronRow>(selected).onTap!;
        await tester.ensureVisible(selected);
        await tester.pumpAndSettle();
        await tester.tap(selected);
        pick();
        await tester.pumpAndSettle();
        expect(find.byType(WorkoutPage), findsOneWidget);
        final lift = session.exercises.indexWhere(
          (lift) => lift.sets.any((set) => set.id == id),
        );
        final row = session.exercises[lift].sets.indexWhere(
          (set) => set.id == id,
        );
        expect(repsField(lift, row).hitTestable(), findsOneWidget);
        expect(tester.testTextInput.isVisible, isFalse);
        expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      },
    );

    testWidgets(
      'Review set cannot close the new Finish dialog when a store reuses the IDs',
      (tester) async {
        final first = testStore();
        final second = testStore();
        await tester.runAsync(() async {
          for (final store in [first, second]) {
            await store.workouts.seedSession(
              newSession('same', liftingEvening, owner: store.ownerId),
            );
          }
        });
        await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await _tapOnPage(tester, finishWorkoutButton);
        final stale = tester.widget<FsChevronRow>(reviewSetRows().first).onTap!;
        final next = await pumpApp(
          tester,
          store: second,
          clock: TestClock(liftingEvening),
        );
        await _tapOnPage(tester, finishWorkoutButton);
        stale();
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog), findsOneWidget);
        expect((await next.savedSession(tester, _monday))!.finished, isFalse);
        expect(await next.savedDoneDays(tester), isEmpty);
      },
    );

    testWidgets('a set with a weight and no reps does not hold Finish up, '
        'and the summary says it was not counted and why', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      // Set 2: the weight, and no reps.
      await typeNumber(tester, weightField(0, 1), '140');

      await _tapOnPage(tester, finishWorkoutButton);

      // He is told which set and why, and may finish without it.
      expect(find.text('SOME SETS WILL NOT BE COUNTED'), findsOneWidget);
      expect(
        find.text('• Barbell Back Squat, Set 2: a weight but no reps'),
        findsOneWidget,
      );
      expect(
        find.text('• Barbell Back Squat, Set 3: nothing entered'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('fs-finish-fix')), findsNothing);
      expect(
        tester.widget<FsDialog>(find.byType(FsDialog)).tone,
        FsDialogTone.notice,
      );
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pumpAndSettle();

      // Finished. The summary names the set that was not counted and says
      // what it is missing; the set left empty has no line.
      expect(lockedSummary, findsOneWidget);
      expect(find.text('5 reps × 135 lb'), findsOneWidget);
      expect(find.text('Not counted: 140 lb, no reps'), findsOneWidget);
      expect(find.textContaining('Not counted'), findsOneWidget);
      // It adds nothing to the totals: one set, 5 x 135.
      expect(find.text('675'), findsOneWidget);
      expect(find.text('WORK SET'), findsOneWidget);

      final session = (await app.savedSession(tester, _monday))!;
      expect(session.finished, isTrue);
      expect(session.totals.loggedSets, 1);
      // What he typed is still in the locked workout.
      expect(session.exercises.first.sets[1].weightLb, 140);
      expect(session.exercises.first.sets[1].reps, isNull);
      expect(await app.savedDoneDays(tester), {
        _monday: {DayItems.workout},
      });
    });

    testWidgets('Go back and Android back leave the workout open', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-back')));
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);

      await _tapOnPage(tester, finishWorkoutButton);
      await systemBack(tester);
      expect(find.byType(FsDialog), findsNothing);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(await app.savedDoneDays(tester), isEmpty);
    });

    testWidgets('from the tap on Finish until the summary shows, the set '
        'boxes take no typing', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      await tester.drag(workoutScrollable, const Offset(0, 600));
      await tester.pumpAndSettle();
      final workouts = app.store.workouts as TestWorkoutRepository;

      // A slow disk holds the finish.
      workouts.hold();
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pump();
      expect(lockedSummary, findsNothing);

      // He taps boxes meanwhile: none opens the keyboard. What he typed
      // now would go behind the finish, into a workout that is locked by
      // then, and be dropped without a word.
      for (final box in <Finder>[
        repsField(0, 0),
        repsField(0, 1),
        weightField(0, 1),
      ]) {
        await showOnWorkoutPage(tester, box);
        await tester.tap(box, warnIfMissed: false);
        await tester.pump();
        expect(tester.testTextInput.hasAnyClients, isFalse);
      }

      workouts.release();
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      final squat = (await app.savedSession(tester, _monday))!.exercises.first;
      expect((squat.sets[0].reps, squat.sets[0].weightLb), (5, 135.0));
      expect(squat.sets[1].reps, isNull);
      expect(squat.sets[1].weightLb, isNull);
      expect(_saveFailedNotice, findsNothing);
    });

    testWidgets('if Finish then fails, the boxes open again', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      final workouts = app.store.workouts as TestWorkoutRepository;
      (app.store.days as TestDayRepository).failWrites = true;

      workouts.hold();
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pump();
      await showOnWorkoutPage(tester, repsField(0, 1));
      await tester.tap(repsField(0, 1), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isFalse);

      workouts.release();
      await tester.pumpAndSettle();
      (app.store.days as TestDayRepository).failWrites = false;
      expect(lockedSummary, findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);

      // The workout is still his to log.
      await typeNumber(tester, repsField(0, 1), '4');
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[1].reps,
        4,
      );
    });

    testWidgets('a tick tapped while Finish is being saved is not taken: if '
        'Finish then fails, the exercise is as he left it', (tester) async {
      // Tuesday, November 10: a recovery day, whose first exercise is
      // only marked done.
      const tuesday = LocalDate(2026, 11, 10);
      final app = await pumpApp(tester);
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      (app.store.days as TestDayRepository).failWrites = true;
      final tick = find.byKey(const ValueKey<String>('fs-tick-0'));

      workouts.hold();
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pump();
      await showOnWorkoutPage(tester, tick);
      await tester.tap(tick, warnIfMissed: false);
      await tester.pump();

      workouts.release();
      await tester.pumpAndSettle();
      (app.store.days as TestDayRepository).failWrites = false;

      // The finish failed, so a tick queued behind it would have been
      // stored. It was never taken.
      final stored = (await app.savedSession(tester, tuesday))!;
      expect(stored.finished, isFalse);
      expect(stored.exercises.first.sets.single.ticked, isFalse);
      // And the tick works again.
      await _tapOnPage(tester, tick);
      expect(
        (await app.savedSession(
          tester,
          tuesday,
        ))!.exercises.first.sets.single.ticked,
        isTrue,
      );
    });

    testWidgets('"Add set" and Remove tapped while Finish is being saved are '
        'not taken: if Finish then fails, the rows are as he left them', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      // A fourth row on the first exercise, empty, so it shows Remove.
      await _tapOnPage(tester, addSetButton(0));
      final workouts = app.store.workouts as TestWorkoutRepository;
      (app.store.days as TestDayRepository).failWrites = true;

      workouts.hold();
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pump();
      for (final button in <Finder>[removeSetButton(0, 3), addSetButton(1)]) {
        await showOnWorkoutPage(tester, button);
        await tester.tap(button, warnIfMissed: false);
        await tester.pump();
      }

      workouts.release();
      await tester.pumpAndSettle();
      (app.store.days as TestDayRepository).failWrites = false;

      // The finish failed, so a row change queued behind it would have
      // been stored. Neither was taken.
      final stored = (await app.savedSession(tester, _monday))!;
      expect(stored.finished, isFalse);
      expect(stored.exercises[0].sets, hasLength(4));
      expect(stored.exercises[1].sets, hasLength(3));
      // And both work again.
      await _tapOnPage(tester, removeSetButton(0, 3));
      await _tapOnPage(tester, addSetButton(1));
      final after = (await app.savedSession(tester, _monday))!;
      expect(after.exercises[0].sets, hasLength(3));
      expect(after.exercises[1].sets, hasLength(4));
    });

    testWidgets('"Go back" in the finish check, and a set that has to be '
        'fixed first, open the boxes again', (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      // Sets are blank: he is asked, and goes back.
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-back')));
      await tester.pumpAndSettle();
      await typeNumber(tester, repsField(0, 0), '5');
      expect(tester.testTextInput.hasAnyClients, isTrue);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Reps with no weight: it has to be fixed, and can be.
      await _tapOnPage(tester, finishWorkoutButton);
      expect(find.byType(FsDialog), findsOneWidget);
      await systemBack(tester);
      await typeNumber(tester, weightField(0, 0), '135');
      expect(tester.testTextInput.hasAnyClients, isTrue);
    });

    testWidgets('if finishing cannot be saved, the workout stays open and '
        'the page says so', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      (app.store.days as TestDayRepository).failWrites = true;

      await _finish(tester);

      expect(lockedSummary, findsNothing);
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('fs-workout-save-failed')),
        findsOneWidget,
      );
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(await app.savedDoneDays(tester), isEmpty);

      // Trying again when the store works finishes it.
      (app.store.days as TestDayRepository).failWrites = false;
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      expect(await app.savedDoneDays(tester), {
        _monday: {DayItems.workout},
      });
    });

    testWidgets('a set that did not save holds Finish up until it is '
        'stored: nothing he entered is locked out', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await typeNumber(tester, weightField(0, 0), '135');

      // Two changes cannot be stored: the reps of set 2, then those of
      // set 1. He is still in set 1's box, which shows the 5 he typed.
      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 1), '4');
      await typeNumber(tester, repsField(0, 0), '5');
      workouts.failWrites = false;
      expect(_typed(tester, repsField(0, 0)), '5');

      await _finish(tester);

      // Nothing is locked, and he was not asked whether to finish without
      // the set: he is at the top of the page, where the notice is.
      expect(lockedSummary, findsNothing);
      expect(find.byType(FsDialog), findsNothing);
      expect(_saveFailedNotice, findsOneWidget);
      expect(
        tester.state<ScrollableState>(workoutScrollable).position.pixels,
        0,
      );
      // The box he was in shows what is stored, which is nothing.
      expect(_typed(tester, repsField(0, 0)), '');
      var session = (await app.savedSession(tester, _monday))!;
      expect(session.finished, isFalse);
      expect(session.exercises.first.sets[0].reps, isNull);
      expect(await app.savedDoneDays(tester), isEmpty);

      // Another tap does the same. So does one of the two being stored:
      // the other is still not.
      await _finish(tester);
      await typeNumber(tester, repsField(0, 1), '4');
      await typeNumber(tester, weightField(0, 1), '140');
      await _finish(tester);
      expect(lockedSummary, findsNothing);
      expect(find.byType(FsDialog), findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);

      // The reps of set 1 typed again and stored: the notice goes, and the
      // workout finishes with both sets in it.
      await typeNumber(tester, repsField(0, 0), '5');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsNothing);
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      expect(find.text('5 reps × 135 lb'), findsOneWidget);
      expect(find.text('4 reps × 140 lb'), findsOneWidget);
      session = (await app.savedSession(tester, _monday))!;
      expect(session.finished, isTrue);
      expect(session.exercises.first.sets[0].reps, 5);
      expect(session.exercises.first.sets[1].reps, 4);
      expect(await app.savedDoneDays(tester), {
        _monday: {DayItems.workout},
      });
    });

    for (final manualScroll in [false, true]) {
      testWidgets(
        manualScroll
            ? 'Find set yields to a scroll while the keyboard closes'
            : 'Find set leaves the current field before revealing a failed weight',
        (tester) async {
          final app = await pumpApp(tester, clock: TestClock(liftingEvening));
          await openTodaysWorkout(tester);
          await startWorkout(tester);
          final workouts = app.store.workouts as TestWorkoutRepository;
          workouts.failWrites = true;
          await typeNumber(tester, weightField(5, 0), '20');
          workouts.failWrites = false;
          await typeNumber(tester, repsField(0, 0), '6');

          addTearDown(tester.view.resetViewInsets);
          tester.view.viewInsets = const FakeViewPadding(bottom: 240);
          await tester.pumpAndSettle();
          final locate = find.byKey(
            const ValueKey('fs-workout-find-failed-set'),
          );
          await showOnWorkoutPage(tester, locate);
          expect(tester.testTextInput.isVisible, isTrue);
          await tester.tap(locate);
          await tester.pumpAndSettle();
          expect(tester.testTextInput.isVisible, isFalse);

          if (manualScroll) {
            final position = tester
                .state<ScrollableState>(workoutScrollable)
                .position;
            final before = position.pixels;
            await tester.drag(workoutScrollable, const Offset(0, -160));
            await tester.pumpAndSettle();
            final chosen = position.pixels;
            expect(chosen, greaterThan(before));
            tester.view.resetViewInsets();
            await tester.pumpAndSettle();
            expect(position.pixels, closeTo(chosen, 1));
            expect(
              FocusManager.instance.primaryFocus?.debugLabel,
              isNot('Failed set field'),
            );
            return;
          }

          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          final weight = weightField(5, 0);
          expect(weight.hitTestable(), findsOneWidget);
          expect(tester.widget<FsNumberField>(weight).invalid, isTrue);
          expect(
            tester.widget<FsNumberField>(repsField(5, 0)).invalid,
            isFalse,
          );
          final focused = FocusManager.instance.primaryFocus;
          expect(focused?.debugLabel, 'Failed set field');
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics &&
                  (widget.properties.label?.endsWith('weight did not save') ??
                      false),
            ),
            findsOneWidget,
          );
          final saved = (await app.savedSession(tester, _monday))!;
          expect(saved.exercises[0].sets[0].reps, 6);
          expect(saved.exercises[5].sets[0].weightLb, isNull);
        },
      );
    }

    testWidgets('Find set yields to another field while the keyboard closes', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failWrites = true;
      await typeNumber(tester, weightField(5, 0), '20');
      workouts.failWrites = false;
      await typeNumber(tester, repsField(0, 0), '6');

      addTearDown(tester.view.resetViewInsets);
      tester.view.viewInsets = const FakeViewPadding(bottom: 120);
      await tester.pumpAndSettle();
      final locate = find.byKey(const ValueKey('fs-workout-find-failed-set'));
      await _tapOnPage(tester, locate);
      expect(tester.testTextInput.isVisible, isFalse);

      final position = tester
          .state<ScrollableState>(workoutScrollable)
          .position;
      final before = position.pixels;
      final box = repsField(0, 1);
      expect(box.hitTestable(), findsOneWidget);
      await tester.tap(box);
      await tester.pumpAndSettle();
      final input = find.descendant(
        of: box,
        matching: find.byType(EditableText),
      );
      final focus = tester.widget<EditableText>(input).focusNode;
      expect(focus.hasPrimaryFocus, isTrue);
      expect(position.pixels, before);

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(position.pixels, before);
    });

    testWidgets('Find set keeps its cue until the same field saves', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final weight = weightField(0, 0);
      final locate = find.byKey(const ValueKey('fs-workout-find-failed-set'));
      final cue = find.bySemanticsLabel(RegExp(r'weight did not save'));
      void expectCue() {
        expect(tester.widget<FsNumberField>(weight).invalid, isTrue);
        expect(cue, findsOneWidget);
      }

      workouts.failWrites = true;
      await typeNumber(tester, weight, '130');
      workouts.failWrites = false;
      await _tapOnPage(tester, locate);
      expectCue();

      await _tapOnPage(tester, _rest('more', 0));
      await showOnWorkoutPage(tester, weight);
      expectCue();

      workouts.failWrites = true;
      await typeNumber(tester, weight, '135');
      expectCue();
      expect(_typed(tester, weight), '135');
      expect(tester.testTextInput.isVisible, isTrue);
      workouts.failWrites = false;

      final shell = tester.widget<StatefulNavigationShell>(
        find.byType(StatefulNavigationShell),
      );
      shell.goBranch(ShellDestinations.all.indexOf(ShellDestinations.today));
      await tester.pumpAndSettle();
      shell.goBranch(ShellDestinations.all.indexOf(ShellDestinations.train));
      await tester.pumpAndSettle();
      expectCue();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expectCue();

      await _tapOnPage(tester, find.byKey(const ValueKey('fs-go-to-lift')));
      final session = (await app.savedSession(tester, _monday))!;
      await tapVisible(
        tester,
        find.byKey(ValueKey('fs-jump-lift-${session.exercises.first.id}')),
      );
      await showOnWorkoutPage(tester, weight);
      expectCue();

      await typeNumber(tester, weight, '140');
      expect(tester.widget<FsNumberField>(weight).invalid, isFalse);
      expect(cue, findsNothing);
      expect(_typed(tester, weight), '140');
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('Find set clears the cue when a held retry succeeds', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      final semantics = tester.ensureSemantics();
      await tester.runAsync(() async {
        final workouts = app.store.workouts;
        await workouts.seedSession(
          newSession(
            'earlier',
            DateTime(2026, 11, 4, 18),
            owner: app.ownerId,
            exercises: [
              exercise('prior-squat', position: 0, movementId: 'Back Squat'),
            ],
          ),
        );
        await workouts.setReps('prior-squat-s0', 5);
        await workouts.setWeight('prior-squat-s0', 95);
      });
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final weight = weightField(0, 0);
      workouts.failWrites = true;
      await typeNumber(tester, weight, '130');
      workouts.failWrites = false;
      workouts.hold();
      await typeNumber(tester, weight, '135');
      final locate = find.byKey(const ValueKey('fs-workout-find-failed-set'));
      await _tapOnPage(tester, locate);
      expect(weight.hitTestable(), findsOneWidget);
      expect(tester.widget<FsNumberField>(weight).invalid, isTrue);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'Failed set field',
      );

      expect(find.bySemanticsLabel(RegExp(r'Last time.*95')), findsWidgets);
      workouts.release();
      await tester.pumpAndSettle();
      expect(tester.widget<FsNumberField>(weight).invalid, isFalse);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        isNot('Failed set field'),
      );
      expect(locate, findsNothing);
      expect(
        (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.sets.first.weightLb,
        135,
      );
      semantics.dispose();
    });

    testWidgets('Find set reveals failed edits in workout order after Finish', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await _tapOnPage(tester, find.byKey(const ValueKey('fs-warm-up-0')));
      workouts.failWrites = true;
      await typeNumber(tester, repsField(5, 0), '6');
      await typeNumber(tester, weightField(0, 0), '135');
      workouts.failWrites = false;

      await _finish(tester);
      expect(_saveFailedNotice.hitTestable(), findsOneWidget);
      expect(find.byType(FsDialog), findsNothing);
      final locate = find.byKey(const ValueKey('fs-workout-find-failed-set'));
      final obsolete = tester.widget<FsButton>(locate).onPressed!;
      await tester.tap(locate);
      await tester.pumpAndSettle();
      expect(weightField(0, 0).hitTestable(), findsOneWidget);
      expect(tester.widget<FsNumberField>(weightField(0, 0)).invalid, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      final before = (await app.savedSession(tester, _monday))!;
      expect(before.exercises[0].sets[0].isWarmUp, isTrue);
      expect(before.exercises[0].sets[0].weightLb, isNull);
      expect(before.exercises[5].sets[0].reps, isNull);

      await typeNumber(tester, weightField(0, 0), '135');
      await _finish(tester);
      final scroll = tester.state<ScrollableState>(workoutScrollable).position;
      final offset = scroll.pixels;
      obsolete();
      await tester.pumpAndSettle();
      expect(scroll.pixels, offset);
      await tester.tap(locate);
      await tester.pumpAndSettle();
      expect(repsField(5, 0).hitTestable(), findsOneWidget);
      expect(tester.widget<FsNumberField>(repsField(5, 0)).invalid, isTrue);
      expect(tester.testTextInput.isVisible, isFalse);
      await typeNumber(tester, repsField(5, 0), '6');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(_saveFailedNotice, findsNothing);
      expect(locate, findsNothing);
    });

    testWidgets(
      'Find set ignores a callback from a replaced store with the same IDs',
      (tester) async {
        final first = testStore();
        final second = testStore();
        await tester.runAsync(() async {
          for (final store in [first, second]) {
            await store.workouts.seedSession(
              newSession('same', liftingEvening, owner: store.ownerId),
            );
          }
        });
        final clock = TestClock(liftingEvening);
        final locate = find.byKey(const ValueKey('fs-workout-find-failed-set'));
        await pumpApp(tester, store: first, clock: clock);
        await openTodaysWorkout(tester);
        (first.workouts as TestWorkoutRepository).failWrites = true;
        await typeNumber(tester, repsField(0, 0), '6');
        await _finish(tester);
        final obsolete = tester.widget<FsButton>(locate).onPressed!;

        await pumpApp(tester, store: second, clock: clock);
        await openTodaysWorkout(tester);
        expect(locate, findsNothing);
        (second.workouts as TestWorkoutRepository).failWrites = true;
        await typeNumber(tester, weightField(0, 0), '135');
        await _finish(tester);
        final scroll = tester
            .state<ScrollableState>(workoutScrollable)
            .position;
        final before = scroll.pixels;
        obsolete();
        await tester.pumpAndSettle();
        expect(scroll.pixels, before);
        await tester.tap(locate);
        await tester.pumpAndSettle();
        expect(weightField(0, 0).hitTestable(), findsOneWidget);
        expect(tester.testTextInput.isVisible, isFalse);
      },
    );

    testWidgets('a tick that did not save holds Finish up too', (tester) async {
      // Tuesday, November 10: a recovery day, whose first row is a tick.
      const tuesday = LocalDate(2026, 11, 10);
      final app = await pumpApp(tester);
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final tick = find.byKey(const ValueKey<String>('fs-tick-0'));

      workouts.failWrites = true;
      await _tapOnPage(tester, tick);
      workouts.failWrites = false;
      await _finish(tester);
      expect(lockedSummary, findsNothing);
      expect(find.byType(FsDialog), findsNothing);
      expect((await app.savedSession(tester, tuesday))!.finished, isFalse);

      final locate = find.byKey(const ValueKey('fs-workout-find-failed-set'));
      await tester.tap(locate);
      await tester.pumpAndSettle();
      expect(tick.hitTestable(), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        (await app.savedSession(
          tester,
          tuesday,
        ))!.exercises.first.sets.single.ticked,
        isFalse,
      );

      // Ticked again and stored, the workout finishes with the tick in it.
      await _tapOnPage(tester, tick);
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      final session = (await app.savedSession(tester, tuesday))!;
      expect(session.finished, isTrue);
      expect(session.exercises.first.sets.single.ticked, isTrue);
    });

    testWidgets('a rest timer that did not save does not hold Finish up', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.failWrites = true;
      await _tapOnPage(tester, _rest('more', 0));
      workouts.failWrites = false;
      await _finish(tester);

      // Where a rest timer stood is no part of what a finished workout
      // keeps.
      expect(lockedSummary, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
    });

    testWidgets('a set still being written when Finish is tapped is waited '
        'for: if it then fails, nothing is locked', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      // A slow disk holds the reps of set 1, and will then refuse them.
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '5');
      workouts.failWrites = true;
      await _tapOnPage(tester, finishWorkoutButton);

      // Finish waits for the answer: nothing is asked or locked yet, and a
      // second tap has nothing to press.
      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      expect(tester.widget<FsButton>(finishWorkoutButton).onPressed, isNull);

      workouts.release();
      await tester.pumpAndSettle();
      workouts.failWrites = false;

      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      expect(_saveFailedNotice, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(await app.savedDoneDays(tester), isEmpty);
    });

    testWidgets('a set still being written when Finish is tapped is in the '
        'check, and in the locked workout, once it is stored', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      // Set 1's reps are held by a slow disk: its weight is never typed.
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '5');
      await _tapOnPage(tester, finishWorkoutButton);
      expect(find.byType(FsDialog), findsNothing);

      // Stored. The check sees the reps the page has not yet redrawn: a
      // set with reps and no weight has to be fixed, not finished without.
      workouts.release();
      await tester.pumpAndSettle();
      expect(find.text('FIX THIS SET FIRST'), findsOneWidget);
      expect(
        find.text('• Barbell Back Squat, Set 1: add the weight'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);

      await typeNumber(tester, weightField(0, 0), '135');
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      expect(find.text('5 reps × 135 lb'), findsOneWidget);
    });

    testWidgets('the workout on screen when Finish is tapped is the one '
        'checked and locked, even if a later one becomes the day\'s while '
        'its sets are being stored (S4a slice 4, W1)', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final tapped = (await app.savedSession(tester, _monday))!;

      // Set 1 is whole once its reps are stored, and a slow disk holds them.
      await typeNumber(tester, weightField(0, 0), '135');
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '5');
      await _tapOnPage(tester, finishWorkoutButton);

      // Meanwhile a workout started later the same day arrives, from his
      // other phone: in progress, so it is now the one the day shows.
      final later = liftingEvening.add(const Duration(minutes: 1));
      final made = newSession('w-later', later, owner: tapped.ownerId);
      await tester.runAsync(
        () => workouts.storeOtherWorkout(
          WorkoutSession(
            id: made.id,
            ownerId: made.ownerId,
            day: _monday,
            program: made.program,
            planDay: made.planDay,
            planWeek: made.planWeek,
            title: made.title,
            sessionType: made.sessionType,
            minutes: made.minutes,
            startedAtUtc: later.toUtc(),
            startUtcOffset: later.timeZoneOffset,
            finishEventId: eid('${made.id}-finish'),
            exercises: made.exercises,
          ),
        ),
      );
      // The page hears of it before the held save is let through.
      await tester.pump();
      workouts.release();
      await tester.pumpAndSettle();
      // Its other sets are empty, so it asks first, and nothing is finished.
      Future<(WorkoutSession?, WorkoutSession?)> both() async =>
          (await tester.runAsync(
            () async => (
              await workouts.readSessionById(tapped.id),
              await workouts.readSessionById('w-later'),
            ),
          ))!;
      final asked = await both();
      expect(asked.$1!.finished, isFalse);
      expect(asked.$2!.finished, isFalse);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-anyway')));
      await tester.pumpAndSettle();

      // The page shows the summary of the workout he finished, not the later
      // one with its boxes.
      expect(lockedSummary, findsOneWidget);
      expect(find.text('5 reps × 135 lb'), findsOneWidget);
      expect(finishWorkoutButton, findsNothing);
      final stored = await both();
      expect(stored.$1!.finished, isTrue);
      expect(stored.$1!.exercises.first.sets.first.reps, 5);
      expect(stored.$2!.finished, isFalse);
    });

    testWidgets('Finish acts on the workout the page shows when he taps it, '
        'even when a later workout of the same day has reached the view '
        'model and the page is not yet drawn again (S4a slice 4, '
        'overnight 20\'s High)', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      // Every set of the workout on screen is logged, so Finish locks it
      // without a question.
      await tester.runAsync(() => _logEverySet(workouts, shown));
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, finishWorkoutButton);
      final lastRow = find.byKey(
        ValueKey<String>('fs-workout-row-exercise-${shown.exercises.last.id}'),
      );
      expect(lastRow, findsOneWidget);

      await _laterWorkoutReachesTheModelOnly(tester, workouts, shown.ownerId);
      // The page on screen is still the workout he started.
      expect(lastRow, findsOneWidget);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();

      // No question about the later workout's empty sets: the one on
      // screen, every set logged, was checked and locked.
      expect(find.byType(FsDialog), findsNothing);
      final stored = await tester.runAsync(
        () async => (
          await workouts.readSessionById(shown.id),
          await workouts.readSessionById('w-later'),
        ),
      );
      expect(stored!.$1!.finished, isTrue);
      expect(stored.$2!.finished, isFalse);
    });

    testWidgets('the check before the lock reads the workout he tapped '
        'Finish on, not the workout the day shows by then (S4a slice 4, '
        'W20)', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      // Set 1 of the first lift has reps and no weight: it has to be fixed
      // before this workout is locked.
      await typeNumber(tester, repsField(0, 0), '5');
      await showOnWorkoutPage(tester, finishWorkoutButton);

      await _laterWorkoutReachesTheModelOnly(tester, workouts, shown.ownerId);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();

      // The check is the tapped workout's: its set 1 needs its weight. The
      // later workout, whose sets are all empty, would have asked whether
      // to finish without them.
      expect(
        find.byKey(const ValueKey<String>('fs-finish-fix')),
        findsOneWidget,
      );
      expect(
        find.text('• ${shown.exercises.first.name}, Set 1: add the weight'),
        findsOneWidget,
      );
      // The question does not name the later workout.
      expect(
        find.descendant(
          of: find.byType(FsDialog),
          matching: find.textContaining('The later lift'),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('fs-finish-anyway')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
      await tester.pumpAndSettle();

      final stored = await tester.runAsync(
        () async => (
          await workouts.readSessionById(shown.id),
          await workouts.readSessionById('w-later'),
        ),
      );
      expect(stored!.$1!.finished, isFalse);
      expect(stored.$2!.finished, isFalse);
    });

    testWidgets('"Fix it" closes onto the workout he tapped Finish on, with '
        'the set to fix outlined, when the day shows a later workout by then '
        '(S4a slice 4, overnight 22\'s Medium)', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      // Every set is logged but one: set 1 of the first lift has reps and
      // no weight, so it has to be fixed before this workout is locked.
      await tester.runAsync(() async {
        await _logEverySet(workouts, shown);
        await workouts.setWeight(shown.exercises.first.sets.first.id, null);
      });
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      final fix = find.byKey(const ValueKey<String>('fs-finish-fix'));
      expect(fix, findsOneWidget);

      // While the check is open, a later workout of the day arrives, and its
      // own finish has failed: that is the later workout's to say.
      ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      ).read(workoutWritesProvider).failedFor('w-later', finishChange);
      await tester.runAsync(
        () => workouts.storeOtherWorkout(_laterWorkoutOfTheDay(shown.ownerId)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('The later lift', skipOffstage: false),
        findsNothing,
        reason: 'the page behind the check stays on his workout',
      );

      await tester.tap(fix);
      await tester.pumpAndSettle();

      expect(find.byType(FsDialog), findsNothing);
      expect(find.text('The later lift', skipOffstage: false), findsNothing);
      expect(
        find.text('That did not save. Try again.', skipOffstage: false),
        findsNothing,
      );
      await showOnWorkoutPage(tester, weightField(0, 0));
      expect(
        find.byKey(
          ValueKey<String>(
            'fs-workout-row-exercise-${shown.exercises.first.id}',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.widget<FsNumberField>(weightField(0, 0)).invalid, isTrue);
      expect(tester.widget<FsNumberField>(repsField(0, 0)).invalid, isFalse);

      // What he types there goes to that workout, and it then finishes. The
      // later one is as it was.
      await typeNumber(tester, weightField(0, 0), '135');
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      final stored = await tester.runAsync(
        () async => (
          await workouts.readSessionById(shown.id),
          await workouts.readSessionById('w-later'),
        ),
      );
      expect(stored!.$1!.finished, isTrue);
      expect(stored.$1!.exercises.first.sets.first.weightLb, 135);
      expect(stored.$2!.finished, isFalse);
      expect(stored.$2!.exercises.first.sets.first.weightLb, isNull);
    });

    testWidgets('after "Fix it" the page stays on the workout he is fixing '
        'when a later workout of the day arrives only then', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      await tester.runAsync(() async {
        await _logEverySet(workouts, shown);
        await workouts.setWeight(shown.exercises.first.sets.first.id, null);
      });
      await tester.pumpAndSettle();
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
      await tester.pumpAndSettle();

      // Something of the later one failed: it is that workout's to say.
      ProviderScope.containerOf(tester.element(find.byType(WorkoutPage)))
          .read(workoutWritesProvider)
          .failedFor('w-later', SetChange.reps('later-set'));
      await tester.runAsync(
        () => workouts.storeOtherWorkout(_laterWorkoutOfTheDay(shown.ownerId)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('That did not save. Try again.', skipOffstage: false),
        findsNothing,
      );
      expect(find.text('The later lift', skipOffstage: false), findsNothing);
      await showOnWorkoutPage(tester, weightField(0, 0));
      expect(tester.widget<FsNumberField>(weightField(0, 0)).invalid, isTrue);
      await typeNumber(tester, weightField(0, 0), '135');
      await _finish(tester);
      // The summary is the fixed workout's, and stays.
      expect(lockedSummary, findsOneWidget);
      final stored = await tester.runAsync(
        () async => (
          await workouts.readSessionById(shown.id),
          await workouts.readSessionById('w-later'),
        ),
      );
      expect(stored!.$1!.finished, isTrue);
      expect(stored.$2!.finished, isFalse);
    });

    testWidgets('a set that could not be stored holds Finish up, also when a '
        'later workout of the day arrives while it is on its way', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      await tester.runAsync(() => _logEverySet(workouts, shown));
      await tester.pumpAndSettle();

      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '7');
      workouts.failWrites = true;
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.runAsync(
        () => workouts.storeOtherWorkout(_laterWorkoutOfTheDay(shown.ownerId)),
      );
      await tester.pump();
      workouts.release();
      await tester.pumpAndSettle();
      workouts.failWrites = false;

      // Nothing is locked without the 7 he typed, and his page says why.
      expect(find.byType(FsDialog), findsNothing);
      expect(_saveFailedNotice, findsOneWidget);
      expect(find.text('The later lift', skipOffstage: false), findsNothing);
      final held = await tester.runAsync(
        () => workouts.readSessionById(shown.id),
      );
      expect(held!.finished, isFalse);

      // Typed again and stored, it finishes with it.
      await typeNumber(tester, repsField(0, 0), '7');
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      final stored = await tester.runAsync(
        () => workouts.readSessionById(shown.id),
      );
      expect(stored!.finished, isTrue);
      expect(stored.exercises.first.sets.first.reps, 7);
    });

    testWidgets('what he types before the page is drawn again, and cannot be '
        'stored, is kept as a failure of the workout he typed it in, not of '
        'the later one the day shows by then', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      await showOnWorkoutPage(tester, repsField(0, 0));

      await _laterWorkoutReachesTheModelOnly(tester, workouts, shown.ownerId);
      workouts.failWrites = true;
      tester.widget<FsNumberField>(repsField(0, 0)).onChanged(5);
      await tester.pumpAndSettle();
      workouts.failWrites = false;

      final writes = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      ).read(workoutWritesProvider);
      expect(writes.failed(shown.id), <String>{
        SetChange.reps(shown.exercises.first.sets.first.id),
      });
      expect(writes.failed('w-later'), isEmpty);
      expect(find.text('The later lift', skipOffstage: false), findsNothing);
    });

    testWidgets('typing goes on in the same box, keyboard and all, when a '
        'later workout of the day arrives', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      await showOnWorkoutPage(tester, weightField(0, 0));
      await tester.tap(weightField(0, 0));
      await tester.pumpAndSettle();
      final box = tester.state<EditableTextState>(
        find.descendant(
          of: weightField(0, 0),
          matching: find.byType(EditableText),
        ),
      );
      expect(box.widget.focusNode.hasFocus, isTrue);

      await tester.runAsync(
        () => workouts.storeOtherWorkout(_laterWorkoutOfTheDay(shown.ownerId)),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump();
        expect(find.text('Loading the workout…'), findsNothing);
        expect(box.mounted, isTrue);
      }
      await tester.pumpAndSettle();
      expect(box.widget.focusNode.hasFocus, isTrue);
      tester.testTextInput.enterText('140');
      await tester.pumpAndSettle();
      final stored = await tester.runAsync(
        () => workouts.readSessionById(shown.id),
      );
      expect(stored!.exercises.first.sets.first.weightLb, 140);
    });

    testWidgets('a workout that is gone takes what failed in it with it: '
        'another that takes its place on the page has nothing of it to say', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      workouts.failWrites = true;
      await _tapOnPage(tester, _rest('more', 0));
      workouts.failWrites = false;
      Future<void> toTop() async {
        tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
        await tester.pumpAndSettle();
      }

      await toTop();
      expect(_saveFailedNotice, findsOneWidget);
      // One more change of it is still waiting when it goes.
      workouts.hold();
      await _tapOnPage(tester, _rest('more', 0));

      await tester.runAsync(() async {
        await workouts.discardAheadOfHeld(
          shown,
          await workouts.seen(shown.ownerId, shown.day),
        );
        await workouts.storeOtherWorkout(_laterWorkoutOfTheDay(shown.ownerId));
      });
      await tester.pumpAndSettle();
      workouts.failWrites = true;
      workouts.release();
      await tester.pumpAndSettle();
      workouts.failWrites = false;
      await toTop();

      expect(find.text('The later lift', skipOffstage: false), findsOneWidget);
      expect(
        find.text('That did not save. Try again.', skipOffstage: false),
        findsNothing,
      );
    });

    testWidgets('a page that hears of two workouts before it is first drawn '
        'shows the first, and what failed in it', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      final router = GoRouter.of(tester.element(find.byType(WorkoutPage)));
      router.go('/train');
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      container.read(workoutWritesProvider).failedFor(shown.id, finishChange);

      router.go('/train/workout/${_monday.iso}');
      // The page is there, and still loading.
      await tester.pump();
      final model = workoutViewModelProvider(const WorkoutKey(_monday));
      for (
        var i = 0;
        i < 50 && container.read(model).value?.session == null;
        i++
      ) {
        await tester.idle();
      }
      expect(container.read(model).value?.session?.id, shown.id);
      await _laterWorkoutReachesTheModelOnly(tester, workouts, shown.ownerId);
      await tester.pumpAndSettle();

      expect(find.text('The later lift', skipOffstage: false), findsNothing);
      expect(find.text(shown.title.toUpperCase()), findsOneWidget);
      expect(_saveFailedNotice, findsOneWidget);
    });

    testWidgets('two taps on "+15" add 30 seconds, also when a later workout '
        'of the day arrives between them and the first is still on its way', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      final before = shown.exercises.first.restBaseSeconds;
      workouts.hold();
      await _tapOnPage(tester, _rest('more', 0));
      await tester.runAsync(
        () => workouts.storeOtherWorkout(_laterWorkoutOfTheDay(shown.ownerId)),
      );
      await tester.pumpAndSettle();
      await _tapOnPage(tester, _rest('more', 0));
      workouts.release();
      await tester.pumpAndSettle();

      final stored = await tester.runAsync(
        () => workouts.readSessionById(shown.id),
      );
      expect(stored!.exercises.first.restBaseSeconds, before + 30);
    });

    testWidgets(
      'a workout reload error keeps the focused set and offers retry',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        final workouts = app.store.workouts as TestWorkoutRepository;
        final container = ProviderScope.containerOf(
          tester.element(find.byType(WorkoutPage)),
        );
        final field = repsField(3, 0);
        await typeNumber(tester, field, '8');
        final focus = FocusManager.instance.primaryFocus;
        final position = tester
            .state<ScrollableState>(workoutScrollable)
            .position;
        final offset = position.pixels;
        expect(offset, greaterThan(0));

        workouts.failSessionReads = true;
        container.invalidate(sessionForDayProvider(_monday));
        await tester.pumpAndSettle();
        expect(
          container
              .read(workoutViewModelProvider(const WorkoutKey(_monday)))
              .hasError,
          isTrue,
        );
        expect(field.hitTestable(), findsOneWidget);
        expect(_typed(tester, field), '8');
        expect(FocusManager.instance.primaryFocus, same(focus));
        expect(position.pixels, offset);
        expect(tester.testTextInput.isVisible, isTrue);

        workouts.failSessionReads = false;
        final retry = find.byWidgetPredicate(
          (widget) => widget is FsButton && widget.label == 'Try again',
        );
        await showOnWorkoutPage(tester, retry);
        expect(find.text('This workout could not be loaded.'), findsOneWidget);
        await _tapOnPage(tester, retry);
        expect(retry, findsNothing);
        await showOnWorkoutPage(tester, field);
        expect(_typed(tester, field), '8');
      },
    );

    for (final action in [
      'Done',
      'store replacement',
      'Move',
      'Go to lift',
      'Find set',
    ]) {
      testWidgets('retained workout order respects $action', (tester) async {
        final clock = TestClock(liftingEvening);
        final app = await pumpApp(tester, clock: clock);
        await openTodaysWorkout(tester);
        await startWorkout(tester);
        final workouts = app.store.workouts as TestWorkoutRepository;
        final container = ProviderScope.containerOf(
          tester.element(find.byType(WorkoutPage)),
        );
        await _openReorder(tester);
        await showOnWorkoutPage(tester, _orderBlock(0));
        final down = tester
            .widget<Semantics>(_orderBlock(0))
            .properties
            .customSemanticsActions![_action('Move down')]!;
        if (action == 'Done' || action == 'store replacement') {
          if (action == 'Done') {
            await _tapOnPage(tester, _reorderDone);
          } else {
            await pumpApp(tester, store: testStore(), clock: clock);
          }
          down();
          await tester.pumpAndSettle();
          expect(await _storedOrder(tester, app), _mondayOrder);
          return;
        }

        workouts.failSessionReads = true;
        container.invalidate(sessionForDayProvider(_monday));
        await tester.pumpAndSettle();
        expect(
          container
              .read(workoutViewModelProvider(const WorkoutKey(_monday)))
              .hasError,
          isTrue,
        );
        if (action == 'Move') {
          await _tapOnPage(tester, _moveButton(0));
          expect(_moveChoice('Move down'), findsOneWidget);
          await tester.tap(_moveChoice('Move down'));
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(_orderBlock(1)).label,
            'Barbell Back Squat, 2 of 6',
          );
          return;
        }
        await _screenReader(tester, _orderBlock(0), 'Move down');
        await _tapOnPage(tester, _reorderDone);
        if (action == 'Go to lift') {
          await _tapOnPage(tester, find.byKey(const ValueKey('fs-go-to-lift')));
          final row = find.ancestor(
            of: find.text('Dumbbell Bench Press'),
            matching: find.byType(FsChevronRow),
          );
          expect(
            find.descendant(of: row, matching: find.text('Lift 1 of 7')),
            findsOneWidget,
          );
          await tapVisible(tester, find.text('CANCEL'));
          return;
        }
        workouts.failWrites = true;
        await typeNumber(tester, repsField(1, 0), '6');
        await typeNumber(tester, repsField(0, 0), '7');
        final locate = find.byKey(const ValueKey('fs-workout-find-failed-set'));
        await _tapOnPage(tester, locate);
        expect(repsField(0, 0).hitTestable(), findsOneWidget);
        expect(tester.widget<FsNumberField>(repsField(0, 0)).invalid, isTrue);
      });
    }

    testWidgets('a workout reload error keeps moves visible and rolls back '
        'a move that did not save', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      );
      final model = workoutViewModelProvider(const WorkoutKey(_monday));
      await typeNumber(tester, repsField(0, 0), '8');
      await _openReorder(tester);

      workouts.failSessionReads = true;
      container.invalidate(sessionForDayProvider(_monday));
      await tester.pumpAndSettle();
      expect(container.read(model).hasError, isTrue);

      workouts.hold();
      workouts.failNextWrite = true;
      await _screenReader(tester, _orderBlock(0), 'Move down');
      expect(
        tester.getSemantics(_orderBlock(1)).label,
        'Barbell Back Squat, 2 of 6',
      );
      workouts.release();
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(_orderBlock(0)).label,
        'Barbell Back Squat, 1 of 6',
      );
      await showOnWorkoutPage(tester, _saveFailedNotice);
      expect(_saveFailedNotice, findsOneWidget);

      await _screenReader(tester, _orderBlock(0), 'Move down');
      expect(
        tester.getSemantics(_orderBlock(1)).label,
        'Barbell Back Squat, 2 of 6',
      );
      workouts.failSessionReads = false;
      expect(await _storedOrder(tester, app), <String>[
        _mondayOrder[1],
        _mondayOrder[0],
        ..._mondayOrder.skip(2),
      ]);
      expect(container.read(model).hasError, isTrue);

      await _tapOnPage(tester, _reorderDone);
      final movedField = repsField(1, 0);
      await showOnWorkoutPage(tester, movedField);
      _expectCard(movedField, 'Barbell Back Squat');
      expect(_typed(tester, movedField), '8');

      final retry = find.byWidgetPredicate(
        (widget) => widget is FsButton && widget.label == 'Try again',
      );
      await showOnWorkoutPage(tester, retry);
      expect(find.text('This workout could not be loaded.'), findsOneWidget);
      await _tapOnPage(tester, retry);
      expect(retry, findsNothing);
      await showOnWorkoutPage(tester, movedField);
      _expectCard(movedField, 'Barbell Back Squat');
      expect(_typed(tester, movedField), '8');
    });

    testWidgets('if the workout cannot be read by its id once a later one of '
        'the day has arrived, "Try again" brings it back, with the set to fix '
        'outlined', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final shown = (await app.savedSession(tester, _monday))!;
      await tester.runAsync(() async {
        await _logEverySet(workouts, shown);
        await workouts.setWeight(shown.exercises.first.sets.first.id, null);
      });
      await tester.pumpAndSettle();
      await _tapOnPage(tester, finishWorkoutButton);
      await tester.tap(find.byKey(const ValueKey<String>('fs-finish-fix')));
      await tester.pumpAndSettle();

      workouts.failReadsById = true;
      await tester.runAsync(
        () => workouts.storeOtherWorkout(_laterWorkoutOfTheDay(shown.ownerId)),
      );
      await tester.pumpAndSettle();
      expect(find.text('This workout could not be loaded.'), findsOneWidget);
      expect(find.text('The later lift', skipOffstage: false), findsNothing);

      workouts.failReadsById = false;
      await tester.tap(
        find.byWidgetPredicate(
          (Widget w) => w is FsButton && w.label == 'Try again',
        ),
      );
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, weightField(0, 0));
      expect(tester.widget<FsNumberField>(weightField(0, 0)).invalid, isTrue);
      await typeNumber(tester, weightField(0, 0), '135');
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      final stored = await tester.runAsync(
        () async => (
          await workouts.readSessionById(shown.id),
          await workouts.readSessionById('w-later'),
        ),
      );
      expect(stored!.$1!.finished, isTrue);
      expect(stored.$2!.finished, isFalse);
    });

    testWidgets('the finish time is the moment Finish was tapped, not the '
        'moment the slow saves before it are done', (tester) async {
      final clock = TestClock(liftingEvening);
      final app = await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      await typeNumber(tester, weightField(0, 0), '135');
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '5');
      final tappedAt = liftingEvening.add(const Duration(minutes: 30));
      clock.time = tappedAt;
      await _tapOnPage(tester, finishWorkoutButton);

      // The disk takes four minutes to answer.
      clock.time = tappedAt.add(const Duration(minutes: 4));
      workouts.release();
      await tester.pumpAndSettle();
      final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
      if (anyway.evaluate().isNotEmpty) {
        await tester.tap(anyway);
        await tester.pumpAndSettle();
      }

      final session = (await app.savedSession(tester, _monday))!;
      expect(session.finished, isTrue);
      expect(session.finishedAtUtc, tappedAt.toUtc());
    });

    testWidgets('if the workout cannot be read back before it is locked, '
        'nothing is finished and the page says so', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;

      workouts.failSessionReads = true;
      await _finish(tester);

      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      expect(_saveFailedNotice, findsOneWidget);
      workouts.failSessionReads = false;
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(await app.savedDoneDays(tester), isEmpty);

      // Trying again when the store can be read finishes it.
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
      expect(await app.savedDoneDays(tester), {
        _monday: {DayItems.workout},
      });
    });
  });

  group('a personal record on the summary (choice B of the accepted '
      'record 2026-12-06-workout-personal-records)', () {
    /// A workout of the week before, finished, with one squat set at 135.
    Future<void> lastWeek(WidgetTester tester, AppHarness app) =>
        tester.runAsync(() async {
          final workouts = app.store.workouts;
          await workouts.startSession(
            newSession(
              'earlier',
              DateTime(2026, 11, 4, 18),
              owner: app.ownerId,
              exercises: <SessionExercise>[
                exercise('e-squat', position: 0, movementId: 'Back Squat'),
              ],
            ),
          );
          await workouts.setReps('e-squat-s0', 5);
          await workouts.setWeight('e-squat-s0', 135);
          await workouts.finishSession('earlier', DateTime(2026, 11, 4, 19));
        });

    final mark = find.byKey(const ValueKey<String>('fs-pr-0'));
    final line = find.byKey(const ValueKey<String>('fs-pr-line-0'));

    Future<void> squat(WidgetTester tester, String weight) async {
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), weight);
      expect(find.text('PR'), findsNothing);
      await _finish(tester);
      expect(lockedSummary, findsOneWidget);
    }

    testWidgets('more reps with less weight can beat the daily volume alone', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '6');
      await typeNumber(tester, weightField(0, 0), '120');
      await _finish(tester);
      final volume = find.byKey(const ValueKey<String>('fs-volume-pr-line-0'));
      await showOnWorkoutPage(tester, volume);
      expect(_text(tester, volume), 'Day total 720 lb, was 675 lb');
      expect(mark, findsNothing);
    });

    testWidgets('a heavier set than on any earlier day is marked PR, with '
        'the new weight and the old, and is there after closing the app', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '140');

      await showOnWorkoutPage(tester, mark);
      expect(mark, findsOneWidget);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
      expect(find.text('Volume PR'), findsOneWidget);
      expect(find.text('Day total 700 lb, was 675 lb'), findsOneWidget);
      // Beside the name, on its line.
      final name = find.text('Barbell Back Squat');
      expect(tester.getCenter(mark).dy, closeTo(tester.getCenter(name).dy, 2));
      expect(
        tester.getRect(mark).left,
        greaterThan(tester.getRect(name).right),
      );
      expect(
        find.bySemanticsLabel(
          'Barbell Back Squat\n'
          'Personal record. Heaviest set 140 lb, was 135 lb\n'
          'Volume record. Day total 700 lb, was 675 lb',
        ),
        findsOneWidget,
        reason: 'one stop: the lift, then its record in words, not "PR"',
      );
      // The other lifts have none.
      expect(find.text('PR', skipOffstage: false), findsOneWidget);

      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, mark);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
      semantics.dispose();
    });

    testWidgets('a replacement store with the same workout never borrows '
        'the first store’s records during a slow read', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '140');
      await showOnWorkoutPage(tester, mark);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
      expect(find.text('Day total 700 lb, was 675 lb'), findsOneWidget);

      // Same local owner and selected workout, but no earlier history.
      final finished = (await app.savedSession(tester, _monday))!;
      final replacement = testStore();
      final workouts = replacement.workouts as TestWorkoutRepository;
      await tester.runAsync(() => workouts.storeOtherWorkout(finished));
      final gate = workouts.historyGate = Completer<void>();
      await pumpApp(tester, store: replacement, clock: app.clock);
      expect(lockedSummary, findsOneWidget);
      expect(mark, findsNothing);
      expect(find.text('Volume PR'), findsNothing);
      expect(find.text('Heaviest set 140 lb, was 135 lb'), findsNothing);
      expect(find.text('Day total 700 lb, was 675 lb'), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      expect(mark, findsNothing);
      expect(find.text('Volume PR'), findsNothing);
    });

    testWidgets(
      'a second workout on the day does not move the record to another summary',
      (tester) async {
        final app = await pumpApp(tester, clock: TestClock(liftingEvening));
        await lastWeek(tester, app);
        await squat(tester, '140');
        await showOnWorkoutPage(tester, mark);
        final finished = (await app.savedSession(tester, _monday))!;
        final later = finished.finishedAtUtc!.add(const Duration(minutes: 1));
        final other = newSession(
          'other',
          later.toLocal(),
          owner: app.ownerId,
          exercises: [
            exercise(
              'other-squat',
              position: 0,
              movementId: 'Back Squat',
            ).withSets(const [
              SessionSet(
                id: 'other-squat-s0',
                position: 0,
                target: '5',
                reps: 5,
                weightLb: 150,
              ),
            ]),
          ],
        );
        final workouts = app.store.workouts as TestWorkoutRepository;
        final gate = workouts.historyGate = Completer<void>();
        await tester.runAsync(
          () => workouts.storeOtherWorkout(
            WorkoutSession(
              id: other.id,
              ownerId: app.ownerId,
              day: _monday,
              program: other.program,
              planDay: other.planDay,
              planWeek: other.planWeek,
              title: 'Other workout',
              sessionType: other.sessionType,
              minutes: other.minutes,
              startedAtUtc: later,
              startUtcOffset: finished.startUtcOffset,
              finishedAtUtc: later.add(const Duration(minutes: 10)),
              finishUtcOffset: finished.finishUtcOffset,
              finishEventId: other.finishEventId,
              exercises: other.exercises,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect((await app.savedSession(tester, _monday))!.id, other.id);
        expect(lockedSummary, findsOneWidget);
        expect(find.text('Day total 700 lb, was 675 lb'), findsNothing);
        gate.complete();
        await tester.pumpAndSettle();
        expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
        final volume = find.byKey(
          const ValueKey<String>('fs-volume-pr-line-0'),
        );
        expect(_text(tester, volume), 'Day total 1450 lb, was 675 lb');
        final container = ProviderScope.containerOf(
          tester.element(find.byType(WorkoutPage)),
        );
        final selected = personalRecordsProvider(
          const WorkoutKey(_monday, 'other'),
        );
        final reading = container.listen(selected, (_, _) {});
        addTearDown(reading.close);
        await tester.pumpAndSettle();
        final otherRecords = await container.read(selected.future);
        expect(otherRecords['other-squat']?.weight, (
          now: 150.0,
          before: 135.0,
        ));
        expect(otherRecords['other-squat']?.volume, (
          now: 1450.0,
          before: 675.0,
        ));
        final first = personalRecordsProvider(WorkoutKey(_monday, finished.id));
        container.invalidate(first);
        container.invalidate(selected);
        await tester.pumpAndSettle();
        final firstRecords = await container.read(first.future);
        final reopenedOther = await container.read(selected.future);
        expect(firstRecords.values.single.weight, (now: 140.0, before: 135.0));
        expect(firstRecords.values.single.volume, (now: 1450.0, before: 675.0));
        expect(reopenedOther['other-squat']?.weight, (
          now: 150.0,
          before: 135.0,
        ));
        expect(reopenedOther['other-squat']?.volume, (
          now: 1450.0,
          before: 675.0,
        ));
        final router = GoRouter.of(tester.element(find.byType(WorkoutPage)));
        for (final id in [finished.id, other.id]) {
          router.go('/train/workout/2026-11-09?session=$id');
          await tester.pumpAndSettle();
          await showOnWorkoutPage(tester, volume);
          expect(_text(tester, volume), 'Day total 1450 lb, was 675 lb');
          expect(
            _text(tester, line),
            'Heaviest set ${id == finished.id ? 140 : 150} lb, was 135 lb',
          );
        }
      },
    );

    testWidgets('a failed day-session read does not leave a record displayed', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '140');
      await showOnWorkoutPage(tester, mark);
      final session = (await app.savedSession(tester, _monday))!;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      );
      final records = personalRecordsProvider(WorkoutKey(_monday, session.id));
      (app.store.workouts as TestWorkoutRepository).failSessionReads = true;
      container.invalidate(sessionsOnDayProvider(_monday));
      await tester.pumpAndSettle();
      await expectLater(container.read(records.future), throwsStateError);
      expect(find.text('PR', skipOffstage: false), findsNothing);
      await showOnWorkoutPage(tester, find.text(personalRecordsNotChecked));
      expect(find.text(personalRecordsNotChecked), findsOneWidget);
    });

    final retryRecords = find.byKey(
      const ValueKey<String>('fs-pr-check-again'),
    );

    Future<(AppHarness, VoidCallback)> failedCheck(WidgetTester tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '140');
      (app.store.workouts as TestWorkoutRepository).failHistoryReads = true;
      ProviderScope.containerOf(
        tester.element(lockedSummary),
        listen: false,
      ).invalidate(personalRecordsProvider);
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, retryRecords);
      return (app, tester.widget<FsButton>(retryRecords).onPressed!);
    }

    testWidgets('a retained record retry cannot reload a recovered summary', (
      tester,
    ) async {
      final (app, stale) = await failedCheck(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failHistoryReads = false;
      await _tapOnPage(tester, retryRecords);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
      workouts.failHistoryReads = true;
      stale();
      await tester.pumpAndSettle();
      expect(retryRecords, findsNothing);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
    });

    testWidgets('a retained record retry cannot retry another failure', (
      tester,
    ) async {
      final (app, stale) = await failedCheck(tester);
      await _tapOnPage(tester, retryRecords);
      expect(retryRecords, findsOneWidget);
      (app.store.workouts as TestWorkoutRepository).failHistoryReads = false;
      stale();
      await tester.pumpAndSettle();
      expect(retryRecords, findsOneWidget);
      await _tapOnPage(tester, retryRecords);
      expect(retryRecords, findsNothing);
    });

    testWidgets('a retained record retry cannot refresh a covered workout', (
      tester,
    ) async {
      final (app, stale) = await failedCheck(tester);
      unawaited(
        showDialog<void>(
          context: tester.element(lockedSummary),
          builder: (_) => const AlertDialog(title: Text('Covering dialog')),
        ),
      );
      await tester.pumpAndSettle();
      (app.store.workouts as TestWorkoutRepository).failHistoryReads = false;
      stale();
      await tester.pumpAndSettle();
      expect(find.text('Covering dialog'), findsOneWidget);
      await systemBack(tester);
      expect(retryRecords, findsOneWidget);
      await _tapOnPage(tester, retryRecords);
      expect(retryRecords, findsNothing);
    });

    testWidgets('a retained record retry ignores a disposed page', (
      tester,
    ) async {
      final (_, stale) = await failedCheck(tester);
      await systemBack(tester);
      expect(find.byType(WorkoutPage, skipOffstage: false), findsNothing);
      expect(stale, returnsNormally);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a retained record retry cannot invalidate matching IDs in a '
        'new store before redraw', (tester) async {
      final (app, stale) = await failedCheck(tester);
      final session = (await app.savedSession(tester, _monday))!;
      final next = testStore();
      await tester.runAsync(() => next.workouts.storeOtherWorkout(session));
      final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
      final container = ProviderScope.containerOf(
        tester.element(lockedSummary),
        listen: false,
      );
      container.updateOverrides([
        localStoreProvider.overrideWithValue(next),
        ...scope.overrides.skip(1),
      ]);
      // Resolve the replacement's reads before a frame disposes the old row.
      final day = sessionsOnDayProvider(_monday);
      final records = personalRecordsProvider(WorkoutKey(_monday, session.id));
      container.read(day);
      container.read(records);
      await tester.idle();
      expect(container.read(day).value?.single.id, session.id);
      expect(container.read(records).value, isEmpty);
      expect(retryRecords, findsOneWidget);
      stale();
      expect(container.read(day).isLoading, isFalse);
      expect(container.read(records).isLoading, isFalse);
      await tester.pumpAndSettle();
      expect(retryRecords, findsNothing);
      expect(mark, findsNothing);
    });

    testWidgets('check again recovers a failed day-session read', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '140');
      await showOnWorkoutPage(tester, mark);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failSessionReads = true;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      );
      container.invalidate(sessionsOnDayProvider(_monday));
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      await showOnWorkoutPage(tester, find.text(personalRecordsNotChecked));
      expect(find.text(personalRecordsNotChecked), findsOneWidget);
      workouts.failSessionReads = false;
      await _tapOnPage(
        tester,
        find.byKey(const ValueKey<String>('fs-pr-check-again')),
      );
      expect(find.text(personalRecordsNotChecked), findsNothing);
      expect(lockedSummary, findsOneWidget);
      await showOnWorkoutPage(tester, mark);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
      expect(find.text('Day total 700 lb, was 675 lb'), findsOneWidget);
      final finished = (await app.savedSession(tester, _monday))!;
      final later = finished.finishedAtUtc!.add(const Duration(minutes: 1));
      final other = newSession(
        'retry-other',
        later.toLocal(),
        owner: app.ownerId,
        exercises: [
          exercise(
            'retry-squat',
            position: 0,
            movementId: 'Back Squat',
          ).withSets(const [
            SessionSet(
              id: 'retry-set',
              position: 0,
              target: '5',
              reps: 5,
              weightLb: 150,
            ),
          ]),
        ],
      );
      await tester.runAsync(
        () => workouts.storeOtherWorkout(
          WorkoutSession(
            id: other.id,
            ownerId: app.ownerId,
            day: _monday,
            program: other.program,
            planDay: other.planDay,
            planWeek: other.planWeek,
            title: other.title,
            sessionType: other.sessionType,
            minutes: other.minutes,
            startedAtUtc: later,
            startUtcOffset: finished.startUtcOffset,
            finishedAtUtc: later.add(const Duration(minutes: 10)),
            finishUtcOffset: finished.finishUtcOffset,
            finishEventId: other.finishEventId,
            exercises: other.exercises,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Day total 1450 lb, was 675 lb'), findsOneWidget);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
    });

    testWidgets('the same weight again is not marked', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '135');
      expect(find.text('PR', skipOffstage: false), findsNothing);
      expect(line, findsNothing);
    });

    testWidgets('the first time he does a lift is not marked', (tester) async {
      await pumpApp(tester, clock: TestClock(liftingEvening));
      await squat(tester, '135');
      expect(find.text('PR', skipOffstage: false), findsNothing);
      expect(line, findsNothing);
    });

    testWidgets('if the earlier workouts cannot be read, the summary opens, '
        'says the records were not checked, and checks again when asked', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '140');
      // Opened again after the app was closed, with the history unreadable.
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.failHistoryReads = true;
      await relaunchApp(tester, app);
      await openTodaysWorkout(tester);

      expect(lockedSummary, findsOneWidget);
      expect(find.text('PR', skipOffstage: false), findsNothing);
      expect(find.text(personalRecordsNotChecked), findsOneWidget);

      final again = find.byKey(const ValueKey<String>('fs-pr-check-again'));
      final semantics = tester.ensureSemantics();
      await showOnWorkoutPage(tester, again);
      expect(
        tester.getSemantics(again),
        isSemantics(label: 'Check again for personal records', isButton: true),
      );
      semantics.dispose();
      workouts.failHistoryReads = false;
      await _tapOnPage(tester, again);
      expect(find.text(personalRecordsNotChecked), findsNothing);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
    });

    testWidgets('a mark goes when a later look at the earlier workouts '
        'fails', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      await squat(tester, '140');
      await showOnWorkoutPage(tester, mark);
      expect(mark, findsOneWidget);

      (app.store.workouts as TestWorkoutRepository).failHistoryReads = true;
      ProviderScope.containerOf(
        tester.element(find.byType(WorkoutPage)),
      ).invalidate(personalRecordsProvider);
      await tester.pumpAndSettle();
      expect(find.text('PR', skipOffstage: false), findsNothing);
      await showOnWorkoutPage(tester, find.text(personalRecordsNotChecked));
      expect(find.text(personalRecordsNotChecked), findsOneWidget);
    });

    testWidgets('the summary does not wait for the earlier workouts', (
      tester,
    ) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await lastWeek(tester, app);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final gate = workouts.historyGate = Completer<void>();
      await squat(tester, '140');
      expect(lockedSummary, findsOneWidget);
      expect(find.text('PR', skipOffstage: false), findsNothing);
      expect(find.text(personalRecordsNotChecked), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, mark);
      expect(_text(tester, line), 'Heaviest set 140 lb, was 135 lb');
    });

    testWidgets('at the largest text size on the smallest iPhone the words '
        'of the mark are whole', (tester) async {
      final app = await pumpApp(
        tester,
        clock: TestClock(liftingEvening),
        size: const Size(375, 667),
        textScale: 3.12,
      );
      await lastWeek(tester, app);
      final workouts = app.store.workouts;
      await openTodaysWorkout(tester);
      await tester.scrollUntilVisible(
        startWorkoutButton,
        100,
        scrollable: workoutScrollable,
      );
      await startWorkout(tester);
      // Logged and finished in the store: the summary is what is looked at.
      await tester.runAsync(() async {
        final session = (await workouts.readSession(app.ownerId, _monday))!;
        final set = session.exercises.first.sets.first.id;
        await workouts.setReps(set, 5);
        await workouts.setWeight(set, 137.5);
        await workouts.finishSession(
          session.id,
          liftingEvening.add(const Duration(minutes: 30)),
        );
      });
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(line, 100, scrollable: workoutScrollable);
      await tester.pumpAndSettle();

      for (final finder in <Finder>[mark, line]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: finder, matching: find.byType(RichText)),
        );
        final text = paragraph.text.toPlainText();
        for (final word in RegExp(r'\S+').allMatches(text)) {
          final boxes = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end),
          );
          expect(
            boxes.map((TextBox box) => box.top.round()).toSet(),
            hasLength(1),
            reason: '"${word[0]}" of "$text" is on one line',
          );
        }
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('the locked summary of a timed set', () {
    testWidgets('shows the weight he entered with it, in the form a set of '
        'reps has', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      // Today's workout, finished: a loaded carry, a hold with weight
      // added, and a hold with none.
      await tester.runAsync(() async {
        final workouts = app.store.workouts;
        await workouts.seedSession(
          newSession(
            'timed',
            liftingEvening,
            owner: app.ownerId,
            exercises: <SessionExercise>[
              exercise(
                't-carry',
                position: 0,
                movementId: 'Suitcase Carry',
                prescription: '2 x 30 sec',
                measure: SetMeasure.seconds,
                weightMode: WeightMode.required,
                sets: 2,
              ),
              exercise(
                't-plank',
                position: 1,
                movementId: 'Plank',
                prescription: '2 x 25 sec',
                measure: SetMeasure.seconds,
                weightMode: WeightMode.optional,
                sets: 2,
              ),
            ],
          ),
        );
        await workouts.setReps('t-carry-s0', 30);
        await workouts.setWeight('t-carry-s0', 40);
        // The second carry: seconds, and no weight typed.
        await workouts.setReps('t-carry-s1', 28);
        await workouts.setReps('t-plank-s0', 25);
        await workouts.setWeight('t-plank-s0', 10);
        await workouts.setReps('t-plank-s1', 20);
        await workouts.finishSession(
          'timed',
          liftingEvening.add(const Duration(minutes: 30)),
        );
      });

      await openTodaysWorkout(tester);

      expect(lockedSummary, findsOneWidget);
      expect(find.text('30 sec × 40 lb'), findsOneWidget);
      expect(find.text('25 sec (bodyweight + 10 lb)'), findsOneWidget);
      // With no weight entered the line is as it was.
      expect(find.text('28 sec'), findsOneWidget);
      expect(find.text('20 sec'), findsOneWidget);
    });
  });

  group('an earlier day\'s unfinished workout', () {
    testWidgets('stays on Train after today\'s workout is started, also '
        'once its day has left the week shown', (tester) async {
      Future<void> backToTrain() async {
        await tester.drag(workoutScrollable, const Offset(0, 3000));
        await tester.pumpAndSettle();
        await tester.tap(find.text('‹ BACK'));
        await tester.pumpAndSettle();
      }

      final carried = find.byKey(
        const ValueKey<String>('fs-train-carried-over'),
      );

      // Friday of the plan's first week: started, one set, not finished.
      final clock = TestClock(DateTime(2026, 11, 13, 18));
      await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');

      // Monday of the next week: Friday is no longer in the week shown.
      clock.time = DateTime(2026, 11, 16, 18);
      await backgroundAndResume(tester);
      await backToTrain();
      expect(find.text('MONDAY, NOVEMBER 16'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('fs-week-2026-11-13')),
        findsNothing,
      );
      expect(
        tester.widget<FsChevronRow>(carried).title,
        'Full Body C: Bench Press',
      );

      // He starts Monday's workout as well.
      await tester.ensureVisible(trainTodayRow);
      await tester.pumpAndSettle();
      await tester.tap(trainTodayRow);
      await tester.pumpAndSettle();
      await startWorkout(tester);
      await backToTrain();

      // Friday's is still on Train, and still opens Friday's workout.
      expect(find.text('WORKOUT IN PROGRESS'), findsOneWidget);
      expect(
        tester.widget<FsChevronRow>(carried).title,
        'Full Body C: Bench Press',
      );
      await tester.ensureVisible(carried);
      await tester.pumpAndSettle();
      await tester.tap(carried);
      await tester.pumpAndSettle();
      expect(find.text('FRIDAY, NOVEMBER 13'), findsOneWidget);
      expect(repsField(0, 0), findsOneWidget);
    });
  });

  group('a session started at 23:50 can be finished at 00:10 '
      '(P07 acceptance 3, review finding U2)', () {
    testWidgets('it stays open past midnight and checks the box of the day '
        'it started on', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 9, 23, 50));
      final app = await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');

      // Midnight passes with the page open.
      clock.time = DateTime(2026, 11, 10, 0, 10);
      await backgroundAndResume(tester);

      // The page is still Monday's workout, still open for logging.
      expect(find.text('MONDAY, NOVEMBER 9'), findsOneWidget);
      expect(_text(tester, workoutClock), '20:00');
      await typeNumber(tester, repsField(0, 1), '4');
      await typeNumber(tester, weightField(0, 1), '140');
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[1].reps,
        4,
      );

      // Train, now on Tuesday, shows the way back into it.
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(find.text('TUESDAY, NOVEMBER 10'), findsOneWidget);
      expect(find.text('WORKOUT IN PROGRESS'), findsOneWidget);
      final carried = find.byKey(
        const ValueKey<String>('fs-train-carried-over'),
      );
      expect(
        tester.widget<FsChevronRow>(carried).title,
        'Full Body A: Back Squat',
      );
      await tester.tap(carried);
      await tester.pumpAndSettle();
      expect(find.text('MONDAY, NOVEMBER 9'), findsOneWidget);

      await _finish(tester);

      expect(lockedSummary, findsOneWidget);
      expect(_text(tester, workoutClock), '20:00');
      expect(find.text('Finished at 12:10 AM. Locked.'), findsOneWidget);
      final session = (await app.savedSession(tester, _monday))!;
      expect(session.day, _monday);
      expect(session.finished, isTrue);
      // Monday's box, not Tuesday's.
      expect(await app.savedDoneDays(tester), {
        _monday: {DayItems.workout},
      });
      expect(
        await app.savedSession(tester, const LocalDate(2026, 11, 10)),
        isNull,
      );

      // Train: nothing in progress any more; Monday is checked in the
      // week; Tuesday's own session is still there to do.
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(find.text('WORKOUT IN PROGRESS'), findsNothing);
      expect(_trainStatus(tester), 'READY TO TRAIN');
      expect(
        tester
            .widget<FsChevronRow>(
              find.byKey(const ValueKey<String>('fs-week-2026-11-09')),
            )
            .mark,
        FsRowMark.check,
      );
      // Today (Tuesday) does not show a finished workout.
      await openTab(tester, 'Today');
      await showBox(tester, 't_workout');
      expect(tester.widget<FsBoxRow>(box('t_workout')).checked, isFalse);
    });

    testWidgets('a workout cannot be started for a day that has ended', (
      tester,
    ) async {
      final clock = TestClock(DateTime(2026, 11, 9, 23, 59));
      final app = await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);
      await tester.tap(startWorkoutButton);
      await tester.pumpAndSettle();

      // He reads the prayer past midnight, then says Amen.
      clock.time = DateTime(2026, 11, 10, 0, 1);
      await tester.tap(prayerAmenButton);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('fs-workout-new-day')),
        findsOneWidget,
      );
      expect(find.text(workoutNewDayNotice), findsOneWidget);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(
        await app.savedSession(tester, const LocalDate(2026, 11, 10)),
        isNull,
      );
      // Monday's page no longer offers Start: Monday is over.
      expect(startWorkoutButton, findsNothing);
    });
  });

  group('midnight passes while the page is open, before Start '
      '(FNS-004: "Midnight passes between opening the page and Amen")', () {
    final Finder newDayNotice = find.byKey(
      const ValueKey<String>('fs-workout-new-day'),
    );

    testWidgets('the page says it is a new day, and nothing is started', (
      tester,
    ) async {
      final clock = TestClock(DateTime(2026, 11, 9, 23, 59));
      final app = await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);
      expect(startWorkoutButton, findsOneWidget);
      expect(newDayNotice, findsNothing);

      // He has not tapped "Pray, then train" when the day ends.
      clock.time = DateTime(2026, 11, 10, 0, 0, 5);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();

      expect(newDayNotice, findsOneWidget);
      expect(
        find.descendant(
          of: newDayNotice,
          matching: find.text(workoutNewDayNotice),
        ),
        findsOneWidget,
      );
      expect(startWorkoutButton, findsNothing);
      // The new-day line says what to do; the line for a day gone by,
      // which would contradict it, is not shown with it.
      expect(find.text('No workout was logged on this day.'), findsNothing);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(
        await app.savedSession(tester, const LocalDate(2026, 11, 10)),
        isNull,
      );
    });

    testWidgets('"Not now" after midnight starts nothing, and the page says '
        'it is a new day', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 9, 23, 59));
      final app = await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);
      await tester.tap(startWorkoutButton);
      await tester.pumpAndSettle();
      expect(prayerNotNowButton, findsOneWidget);

      // Midnight comes while the prayer is open; he closes it.
      clock.time = DateTime(2026, 11, 10, 0, 0, 5);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();
      await tester.tap(prayerNotNowButton);
      await tester.pumpAndSettle();

      expect(prayerNotNowButton, findsNothing);
      expect(newDayNotice, findsOneWidget);
      expect(startWorkoutButton, findsNothing);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(
        await app.savedSession(tester, const LocalDate(2026, 11, 10)),
        isNull,
      );
    });

    testWidgets('a day gone by, opened after it ended, does not say it is a '
        'new day', (tester) async {
      // Tuesday morning; he opens Monday's page from the week.
      await pumpApp(tester, clock: TestClock(DateTime(2026, 11, 10, 9)));
      await openTab(tester, 'Train');
      final monday = find.byKey(const ValueKey<String>('fs-week-2026-11-09'));
      await tester.ensureVisible(monday);
      await tester.pumpAndSettle();
      await tester.tap(monday);
      await tester.pumpAndSettle();

      expect(find.text('MONDAY, NOVEMBER 9'), findsOneWidget);
      expect(newDayNotice, findsNothing);
      expect(find.text('No workout was logged on this day.'), findsOneWidget);
    });

    testWidgets('a clock set back to the day before does not make it a new '
        'day', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 9, 23, 59));
      await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);

      // As after a change of time zone, to Sunday evening.
      clock.time = DateTime(2026, 11, 8, 23, 30);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();

      expect(find.text('MONDAY, NOVEMBER 9'), findsOneWidget);
      expect(newDayNotice, findsNothing);
      expect(startWorkoutButton, findsNothing);
      expect(
        find.text('You can start this workout on its day.'),
        findsOneWidget,
      );
    });

    testWidgets('a workout already started does not say it is a new day', (
      tester,
    ) async {
      final clock = TestClock(DateTime(2026, 11, 9, 23, 59));
      final app = await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);
      await startWorkout(tester);

      clock.time = DateTime(2026, 11, 10, 0, 0, 5);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();

      // It stays open past midnight (review finding U2), and is not
      // called over.
      expect(newDayNotice, findsNothing);
      expect(repsField(0, 0), findsOneWidget);
      expect(await app.savedSession(tester, _monday), isNotNull);
    });

    testWidgets('the clock set back to the day offers Start again, and the '
        'notice goes', (tester) async {
      final clock = TestClock(DateTime(2026, 11, 9, 23, 59));
      await pumpApp(tester, clock: clock);
      await openTodaysWorkout(tester);

      clock.time = DateTime(2026, 11, 10, 0, 0, 5);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();
      expect(newDayNotice, findsOneWidget);

      // As after a change of time zone: no midnight timer fires on the way
      // back; the app's own clock check re-reads the clock.
      clock.time = DateTime(2026, 11, 9, 23, 30);
      await tester.pump(clockCheckInterval);
      await tester.pumpAndSettle();
      expect(newDayNotice, findsNothing);
      expect(startWorkoutButton, findsOneWidget);
    });
  });

  group('changing the plan afterwards (P07 acceptance 4)', () {
    testWidgets('does not alter the finished session', (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await typeNumber(tester, repsField(0, 0), '5');
      await typeNumber(tester, weightField(0, 0), '135');
      await _finish(tester);
      final before = (await app.savedSession(tester, _monday))!;

      // The plan changes under it: dumbbells only, and a start that makes
      // this Monday a different plan day.
      await tester.runAsync(() async {
        final plan = (await app.store.workouts.watchPlan(app.ownerId).first)!;
        await app.store.workouts.savePlan(
          app.ownerId,
          plan.copyWith(
            equipment: 'Dumbbells Only',
            start: const LocalDate(2026, 11, 2),
            fourthDay: true,
          ),
        );
      });
      await tester.pumpAndSettle();

      // The finished workout reads as it did.
      expect(lockedSummary, findsOneWidget);
      expect(find.text('WEEK 1 · DAY 1 · 45 MIN'), findsOneWidget);
      expect(find.text('FULL BODY A: BACK SQUAT'), findsOneWidget);
      expect(find.text('Barbell Back Squat'), findsOneWidget);
      expect(find.text('Dumbbell Goblet Squat'), findsNothing);
      expect(find.text('5 reps × 135 lb'), findsOneWidget);
      final after = (await app.savedSession(tester, _monday))!;
      expect(after.title, before.title);
      expect(after.planDay, before.planDay);
      expect(
        after.exercises.map((e) => (e.movementId, e.name, e.prescription)),
        before.exercises.map((e) => (e.movementId, e.name, e.prescription)),
      );
      expect(after.finishedAtUtc, before.finishedAtUtc);
      expect(after.totals.volumeLb, 675);

      // Train does follow the new plan: this Monday is now week 2, and
      // the day still counts as done.
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(find.byType(TrainPage), findsOneWidget);
      expect(_trainStatus(tester), 'WORKOUT COMPLETE');
      // Today's row names the workout it opens, not the new plan's.
      final today = tester.widget<FsChevronRow>(trainTodayRow);
      expect(today.title, before.title);
      expect(
        today.subtitle,
        '${before.sessionType} · ${before.minutes} min · Finished · '
        'Tap to view',
      );
      final friday = tester.widget<FsChevronRow>(
        find.byKey(const ValueKey<String>('fs-week-2026-11-13')),
      );
      expect(friday.title, library.days[11].title);
      // And a later day of the new plan shows the new equipment's names.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('fs-week-2026-11-11')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('fs-week-2026-11-11')),
      );
      await tester.pumpAndSettle();
      expect(find.text('WEEK 2 · DAY 10 · 45 MIN'), findsOneWidget);
      expect(find.text('Barbell Back Squat'), findsNothing);
    });
  });

  group('the page fits', () {
    for (final (name, size, scale) in <(String, Size, double)>[
      ('at 1.3 times the text size', phone, 1.3),
      ('at 2.0 times the text size', phone, 2.0),
      (
        'on a small phone at 1.3 times the text size',
        const Size(320, 568),
        1.3,
      ),
    ]) {
      testWidgets('nothing overflows $name', (tester) async {
        await pumpApp(
          tester,
          size: size,
          textScale: scale,
          clock: TestClock(liftingEvening),
        );
        await openTodaysWorkout(tester);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(startWorkoutButton);
        await tester.pumpAndSettle();
        await tester.tap(startWorkoutButton);
        await tester.pumpAndSettle();
        await tester.ensureVisible(prayerAmenButton);
        await tester.pumpAndSettle();
        await tester.tap(prayerAmenButton);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // The live page from top to bottom.
        await typeNumber(tester, repsField(0, 0), '5');
        await typeNumber(tester, weightField(0, 0), '135');
        await showOnWorkoutPage(tester, finishWorkoutButton);
        expect(tester.takeException(), isNull);

        // The blank-sets dialog, then the locked summary.
        await tester.tap(finishWorkoutButton);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final anyway = find.byKey(const ValueKey<String>('fs-finish-anyway'));
        await tester.ensureVisible(anyway);
        await tester.pumpAndSettle();
        await tester.tap(anyway);
        await tester.pumpAndSettle();
        expect(lockedSummary, findsOneWidget);
        final position = tester
            .state<ScrollableState>(workoutScrollable)
            .position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
