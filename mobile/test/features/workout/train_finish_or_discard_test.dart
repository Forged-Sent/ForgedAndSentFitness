import 'dart:async';
import 'dart:io';

import 'dart:ui' show BoxHeightStyle;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_card.dart';
import 'package:forged_and_sent/src/design/fs_chevron_row.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_view_model.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';
import 'package:go_router/go_router.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart' show AskedOfAWeek, newSession;

// "Finish now" and "Discard" on Train's "Workout in progress" card: the
// maintainer's decision of 2026-12-12, record
// `2026-12-05-workout-never-finished`, choice A. "Finish now" finishes it
// as finishing does today and counts it on the day he started; "Discard"
// deletes it with its sets after he confirms; if he taps neither, the card
// stays.

/// Monday, the day the workout was started and left in progress.
const LocalDate _monday = LocalDate(2026, 11, 9);

/// Tuesday morning, when he opens Train and finds it.
DateTime get _tuesdayMorning => DateTime(2026, 11, 10, 7, 30);

final Finder _card = find.byKey(
  const ValueKey<String>('fs-train-carried-over'),
);
final Finder _finishNow = find.byKey(
  const ValueKey<String>('fs-train-finish-now'),
);
final Finder _discard = find.byKey(const ValueKey<String>('fs-train-discard'));
final Finder _confirm = find.byKey(
  const ValueKey<String>('fs-discard-confirm'),
);
final Finder _keep = find.byKey(const ValueKey<String>('fs-discard-keep'));
final Finder _finishAnyway = find.byKey(
  const ValueKey<String>('fs-finish-anyway'),
);

/// The card that holds the "Workout in progress" row.
Finder get _carriedCard =>
    find.ancestor(of: _card, matching: find.byType(FsCard)).first;

const String _discardFailed =
    'That did not discard. Your workout is still here. Try again.';

/// The app on Tuesday morning, Train open, with Monday evening's workout
/// left in progress. [log] enters what he logged on Monday.
Future<AppHarness> _withMondayLeftOpen(
  WidgetTester tester, {
  Size size = phone,
  double textScale = 1,
  TestClock? clock,
  Future<void> Function(WorkoutRepository workouts)? log,
  FakeRestAlerts? restAlerts,
}) async {
  final app = await pumpApp(
    tester,
    size: size,
    textScale: textScale,
    clock: clock ?? TestClock(_tuesdayMorning),
    restAlerts: restAlerts,
  );
  await tester.runAsync(() async {
    await app.store.workouts.seedSession(
      newSession('mon', liftingEvening, owner: app.ownerId),
    );
    await log?.call(app.store.workouts);
  });
  await tester.pumpAndSettle();
  await openTab(tester, 'Train');
  expect(_card, findsOneWidget);
  return app;
}

/// Every set of Monday's workout logged in full.
Future<void> _everySet(WorkoutRepository workouts) async {
  for (var i = 0; i < 3; i++) {
    await workouts.setReps('mon-squat-s$i', 5);
    await workouts.setWeight('mon-squat-s$i', 135);
  }
  await workouts.setReps('mon-plank-s0', 25);
  await workouts.setReps('mon-plank-s1', 25);
}

/// One set logged, the others left blank.
Future<void> _oneSet(WorkoutRepository workouts) async {
  await workouts.setReps('mon-squat-s0', 5);
  await workouts.setWeight('mon-squat-s0', 135);
}

/// Every set of a session as (reps, weight, tick), exercise by exercise.
List<(int?, double?, bool)> _setsOf(WorkoutSession session) =>
    <(int?, double?, bool)>[
      for (final exercise in session.exercises)
        for (final set in exercise.sets) (set.reps, set.weightLb, set.ticked),
    ];

/// The whole of Monday's workout as it was stored before a step that must
/// change nothing: every set, still in progress, and no box checked.
Future<void> _expectUntouched(
  WidgetTester tester,
  AppHarness app,
  WorkoutSession before,
) async {
  final now = (await app.savedSession(tester, _monday))!;
  expect(now.id, before.id);
  expect(now.finished, isFalse);
  expect(now.startedAtUtc, before.startedAtUtc);
  expect(
    now.exercises.map((e) => (e.id, e.sets.length)),
    before.exercises.map((e) => (e.id, e.sets.length)),
  );
  expect(_setsOf(now), _setsOf(before));
  expect(await app.savedDoneDays(tester), isEmpty);
}

/// Leaves the workout page by its "‹ Back" at the top.
Future<void> _backToTrain(WidgetTester tester) async {
  await tester.drag(workoutScrollable, const Offset(0, 3000));
  await tester.pumpAndSettle();
  await tester.tap(find.text('‹ BACK'));
  await tester.pumpAndSettle();
  expect(find.byType(TrainPage), findsOneWidget);
}

FsChevronRow _mondayRow(WidgetTester tester) => tester.widget<FsChevronRow>(
  find.byKey(ValueKey<String>('fs-week-${_monday.iso}')),
);

/// No word of any text under [within] is broken across two lines, every
/// word is drawn inside [within]'s sides, and nothing is cut off.
void _expectEveryWordWhole(WidgetTester tester, Finder within) {
  final room = tester.getRect(within);
  final paragraphs = tester
      .renderObjectList<RenderParagraph>(
        find.descendant(of: within, matching: find.byType(RichText)),
      )
      .toList();
  expect(paragraphs, isNotEmpty);
  for (final paragraph in paragraphs) {
    final text = paragraph.text.toPlainText();
    expect(paragraph.didExceedMaxLines, isFalse, reason: '"$text" is cut');
    for (final match in RegExp(r'\S+').allMatches(text)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: match.start, extentOffset: match.end),
        boxHeightStyle: BoxHeightStyle.max,
      );
      final lines = boxes.map((b) => b.top.round()).toSet();
      expect(
        lines,
        hasLength(1),
        reason: '"${match.group(0)}" of "$text" is broken across lines',
      );
      for (final box in boxes) {
        final left = paragraph.localToGlobal(Offset(box.left, box.top)).dx;
        final right = paragraph.localToGlobal(Offset(box.right, box.top)).dx;
        expect(
          left >= room.left - 0.5 && right <= room.right + 0.5,
          isTrue,
          reason:
              '"${match.group(0)}" of "$text" runs from $left to $right, '
              'outside $room',
        );
      }
    }
  }
}

class _IdentityWorkouts extends TestWorkoutRepository {
  _IdentityWorkouts(super.days);

  Completer<void>? personalRead;

  @override
  Future<WorkoutSession?> readSessionById(String sessionId) async {
    if (sessionId == 'list') await personalRead?.future;
    return super.readSessionById(sessionId);
  }

  Completer<void>? openRead;
  bool refuseOpenRead = false;

  @override
  Stream<WorkoutSession?> watchOpenSession(
    String ownerId, {
    LocalDate? before,
    bool preferPlanned = false,
  }) async* {
    await openRead?.future;
    if (refuseOpenRead) throw StateError('The test refused the workout read.');
    yield* super.watchOpenSession(
      ownerId,
      before: before,
      preferPlanned: preferPlanned,
    );
  }
}

LocalStore _identityStore(String owner) {
  final fixture = testStore();
  final days = fixture.days as TestDayRepository;
  return LocalStore(
    ownerId: owner,
    days: days,
    journal: fixture.journal,
    settings: fixture.settings,
    workouts: _IdentityWorkouts(days),
    close: fixture.close,
  );
}

Future<void> _seedIdentityWorkout(LocalStore store, String title) async {
  final sample = newSession('mon', liftingEvening, owner: store.ownerId);
  await store.workouts.seedSession(
    NewSession(
      id: sample.id,
      ownerId: sample.ownerId,
      program: sample.program,
      planDay: sample.planDay,
      planWeek: sample.planWeek,
      seen: sample.seen,
      title: title,
      sessionType: sample.sessionType,
      minutes: sample.minutes,
      startedAt: liftingEvening,
      finishEventId: sample.finishEventId,
      exercises: sample.exercises,
    ),
  );
  await _everySet(store.workouts);
}

void main() {
  setUpAll(loadAppFonts);

  for (final sameOwner in [false, true]) {
    testWidgets(
      'Train hides the previous workout and discard question on replacement ($sameOwner)',
      (tester) async {
        final first = _identityStore('store-a');
        final second = _identityStore(sameOwner ? 'store-a' : 'store-b');
        final next = second.workouts as _IdentityWorkouts;
        final clock = TestClock(_tuesdayMorning);
        await tester.runAsync(() async {
          await _seedIdentityWorkout(first, 'First store workout');
          await _seedIdentityWorkout(second, 'Second store workout');
        });
        await pumpApp(tester, store: first, clock: clock);
        await openTab(tester, 'Train');
        expect(find.text('First store workout'), findsWidgets);
        final oldFinish = tester.widget<FsButton>(_finishNow).onPressed!;
        await tapVisible(tester, _discard);
        final oldConfirm = tester.widget<FsButton>(_confirm).onPressed!;
        final read = next.openRead = Completer<void>();
        next.refuseOpenRead = sameOwner;
        try {
          if (!sameOwner) {
            await tester.tap(_keep);
            await tester.pump(const Duration(milliseconds: 10));
          }
          final scope = tester.widget<ProviderScope>(
            find.byType(ProviderScope),
          );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                localStoreProvider.overrideWithValue(second),
                ...scope.overrides.skip(1),
              ],
              child: scope.child,
            ),
          );
          final oldTitle = find.textContaining(
            'First store workout',
            skipOffstage: false,
          );
          expect(oldTitle, findsNothing);
          await tester.pump(const Duration(milliseconds: 50));
          expect(oldTitle, findsNothing);
          final app = await pumpApp(tester, store: second, clock: clock);
          expect(oldTitle, findsNothing);
          expect(_confirm, findsNothing);
          expect(_card, findsNothing);
          oldConfirm();
          oldFinish();
          await tester.pumpAndSettle();
          expect(find.byType(TrainPage), findsOneWidget);
          expect(find.byType(WorkoutPage), findsNothing);

          read.complete();
          await tester.pumpAndSettle();
          if (sameOwner) {
            expect(find.text('Your plan could not be loaded.'), findsOneWidget);
            expect(find.textContaining('First store workout'), findsNothing);
            next.refuseOpenRead = false;
            await tapVisible(tester, find.text('TRY AGAIN'));
          }

          expect(find.text('Second store workout'), findsWidgets);
          expect((await app.savedSession(tester, _monday))!.finished, isFalse);
          await tapVisible(tester, _discard);
          await tapVisible(tester, _confirm);
          expect(await app.savedSession(tester, _monday), isNull);

          final firstAgain = await pumpApp(tester, store: first, clock: clock);
          expect(
            (await firstAgain.savedSession(tester, _monday))!.title,
            'First store workout',
          );
          expect(
            (await firstAgain.savedSession(tester, _monday))!.finished,
            isFalse,
          );
          final secondAgain = await pumpApp(
            tester,
            store: second,
            clock: clock,
          );
          expect(await secondAgain.savedSession(tester, _monday), isNull);
        } finally {
          if (!read.isCompleted) read.complete();
        }
      },
    );
  }

  testWidgets(
    'a routed Finish now request cannot finish a matching ID in a replacement store',
    (tester) async {
      final first = _identityStore('same-owner');
      final second = _identityStore('same-owner');
      final clock = TestClock(_tuesdayMorning);
      await tester.runAsync(() async {
        await _seedIdentityWorkout(first, 'First store workout');
        await _seedIdentityWorkout(second, 'Second store workout');
      });
      await pumpApp(tester, store: first, clock: clock);
      await openTab(tester, 'Train');
      final oldRequest = FinishNowRequest.issue(
        store: first,
        day: _monday,
        sessionId: 'mon',
        tappedAt: _tuesdayMorning,
      );
      final app = await pumpApp(tester, store: second, clock: clock);
      final router = GoRouter.of(tester.element(find.byType(TrainPage)));
      router.go(
        ShellDestinations.workoutPath(_monday.iso, sessionId: 'mon'),
        extra: oldRequest,
      );
      await tester.pumpAndSettle();

      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(await app.savedDoneDays(tester), isEmpty);
      await _backToTrain(tester);
      await tapVisible(tester, _finishNow);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
    },
  );

  testWidgets('a later current request for the same route gets its own turn', (
    tester,
  ) async {
    final first = _identityStore('same-owner');
    final second = _identityStore('same-owner');
    await tester.runAsync(() => _seedIdentityWorkout(second, 'Active workout'));
    final app = await pumpApp(
      tester,
      store: second,
      clock: TestClock(_tuesdayMorning),
    );
    await openTab(tester, 'Train');
    final router = GoRouter.of(tester.element(find.byType(TrainPage)));
    void request(LocalStore store) => router.go(
      ShellDestinations.workoutPath(_monday.iso, sessionId: 'mon'),
      extra: FinishNowRequest.issue(
        store: store,
        day: _monday,
        sessionId: 'mon',
        tappedAt: _tuesdayMorning,
      ),
    );
    request(first);
    await tester.pumpAndSettle();
    expect((await app.savedSession(tester, _monday))!.finished, isFalse);
    request(second);
    await tester.pumpAndSettle();
    expect((await app.savedSession(tester, _monday))!.finished, isTrue);
  });

  testWidgets('a week move dialog and captured choice expire on replacement', (
    tester,
  ) async {
    final first = _identityStore('first');
    final second = _identityStore('second');
    final clock = TestClock(_tuesdayMorning);
    final move = find.byKey(const ValueKey<String>('fs-move-2026-11-11'));
    final friday = find.byKey(const ValueKey<String>('fs-move-to-2026-11-13'));
    await pumpApp(tester, store: first, clock: clock);
    await openTab(tester, 'Train');
    await tapVisible(tester, move);
    final oldTrade = tester.widget<FsChevronRow>(friday).onTap!;

    await pumpApp(tester, store: second, clock: clock);
    expect(find.byType(FsDialog), findsNothing);
    oldTrade();
    await tester.pumpAndSettle();
    expect(
      await tester.runAsync(
        () => second.workouts.watchWeekOrder(second.ownerId, _monday).first,
      ),
      isNull,
    );

    await tapVisible(tester, move);
    await tapVisible(tester, friday);
    expect(
      await tester.runAsync(
        () => second.workouts.watchWeekOrder(second.ownerId, _monday).first,
      ),
      isNotNull,
    );
    expect(
      await tester.runAsync(
        () => first.workouts.watchWeekOrder(first.ownerId, _monday).first,
      ),
      isNull,
    );
  });

  testWidgets(
    'a held reset response and its captured tap stay with the original store',
    (tester) async {
      final first = _identityStore('same-id');
      final second = _identityStore('same-id');
      final clock = TestClock(_tuesdayMorning);
      final writes = first.workouts as _IdentityWorkouts;
      final move = find.byKey(const ValueKey<String>('fs-move-2026-11-11'));
      final friday = find.byKey(
        const ValueKey<String>('fs-move-to-2026-11-13'),
      );
      final reset = find.byKey(const ValueKey<String>('fs-reset-week'));

      Future<void> trade() async {
        await tapVisible(tester, move);
        await tapVisible(tester, friday);
      }

      await pumpApp(tester, store: first, clock: clock);
      await openTab(tester, 'Train');
      await trade();
      final oldReset = tester.widget<FsButton>(reset).onPressed!;
      writes.hold();
      try {
        await tapVisible(tester, reset);
        expect(tester.widget<FsButton>(reset).onPressed, isNull);

        await pumpApp(tester, store: second, clock: clock);
        await trade();
        oldReset();
        writes.failWeekOrderWrites = true;
        writes.release();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('fs-reset-problem')),
          findsNothing,
        );
        expect(tester.widget<FsButton>(reset).onPressed, isNotNull);

        await tapVisible(tester, reset);
        expect(reset, findsNothing);
        await pumpApp(tester, store: first, clock: clock);
        expect(reset, findsOneWidget);
      } finally {
        writes.release();
      }
    },
  );

  testWidgets('replacement removes a covered Train dialog only', (
    tester,
  ) async {
    final first = _identityStore('first');
    final second = _identityStore('second');
    final clock = TestClock(_tuesdayMorning);
    await tester.runAsync(
      () => _seedIdentityWorkout(first, 'First store workout'),
    );
    await pumpApp(tester, store: first, clock: clock);
    await openTab(tester, 'Train');
    final context = tester.element(find.byType(TrainPage));
    final navigator = Navigator.of(context, rootNavigator: true);
    final couldPop = navigator.canPop();
    await tapVisible(tester, _discard);
    final staleRoute = ModalRoute.of(tester.element(_confirm))!;
    const unrelated = 'An unrelated dialog';
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(title: Text(unrelated)),
      ),
    );
    await tester.pumpAndSettle();

    await pumpApp(tester, store: second, clock: clock);
    expect(find.text(unrelated).hitTestable(), findsOneWidget);
    expect(staleRoute.isActive, isFalse);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(navigator.canPop(), couldPop);
    expect(find.byType(FsDialog), findsNothing);
  });

  test('both local workout files reopen with only their own changes', () async {
    // The stores are intentionally open at once, each in its own file.
    final previousWarningSetting =
        driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases =
          previousWarningSetting;
    });
    final directory = await Directory.systemTemp.createTemp('train-identity-');
    addTearDown(() => directory.delete(recursive: true));
    final firstFolder = await directory.createTemp('first-');
    final secondFolder = await directory.createTemp('second-');
    final first = await openLocalStoreIn(firstFolder, background: false);
    final second = await openLocalStoreIn(secondFolder, background: false);
    final shared = [
      clockProvider.overrideWithValue(TestClock(_tuesdayMorning)),
      workoutLibraryProvider.overrideWith((ref) => loadBundledWorkoutLibrary()),
    ];
    final container = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(first), ...shared],
    );
    try {
      await _seedIdentityWorkout(first, 'First saved workout');
      await _seedIdentityWorkout(second, 'Second saved workout');
      final train = container.listen(trainViewModelProvider, (_, _) {});
      final old = await container
          .read(trainViewModelProvider.future)
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () =>
                throw StateError('The first Train view did not load.'),
          );
      expect(old.carriedOver?.title, 'First saved workout');

      container.updateOverrides([
        localStoreProvider.overrideWithValue(second),
        ...shared,
      ]);
      final model = container.read(trainViewModelProvider.notifier);
      expect(
        await model.discard(old.store, old.carriedOver!, old.carriedOverSeen),
        DiscardResult.failed,
      );
      final current = await container
          .read(trainViewModelProvider.future)
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () =>
                throw StateError('The replacement Train view did not load.'),
          );
      expect(current.carriedOver?.title, 'Second saved workout');
      expect(
        await model.discard(
          current.store,
          current.carriedOver!,
          current.carriedOverSeen,
        ),
        DiscardResult.discarded,
      );
      train.close();
    } finally {
      container.dispose();
      await first.close();
      await second.close();
    }

    final firstAgain = await openLocalStoreIn(firstFolder, background: false);
    final secondAgain = await openLocalStoreIn(secondFolder, background: false);
    try {
      final saved = await firstAgain.workouts.readSessionById('mon');
      expect(saved?.title, 'First saved workout');
      expect(saved?.finished, isFalse);
      expect(saved?.exercises.first.sets.first.reps, 5);
      expect(await secondAgain.workouts.readSessionById('mon'), isNull);
    } finally {
      await firstAgain.close();
      await secondAgain.close();
    }
  });

  group('the card', () {
    testWidgets('a newer personal workout leaves Finish now and Discard '
        'on the planned workout until it is gone', (tester) async {
      final app = await _withMondayLeftOpen(tester);
      await tester.runAsync(
        () => app.store.workouts.startSession(
          NewSession.own(
            id: 'garage',
            ownerId: app.ownerId,
            name: 'Garage session',
            startedAt: liftingEvening.add(const Duration(minutes: 15)),
            finishEventId: eid('garage-finish'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<FsChevronRow>(_card).title,
        'Full Body A: Back Squat',
      );
      expect(_finishNow, findsOneWidget);
      expect(find.byKey(const ValueKey('fs-own-garage')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('fs-own-discard-garage')),
        findsOneWidget,
      );
      await tapVisible(tester, _discard);
      expect(find.textContaining('Back Squat, started on'), findsOneWidget);
      await tapVisible(tester, _confirm);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(tester.widget<FsChevronRow>(_card).title, 'Garage session');
      expect(find.text('Garage session'), findsOneWidget);
      expect(_finishNow, findsOneWidget);
    });

    testWidgets('has "Finish now" and "Discard" under the way back into the '
        'workout, and a screen reader hears what each does', (tester) async {
      final handle = tester.ensureSemantics();
      await _withMondayLeftOpen(tester);

      expect(find.text('WORKOUT IN PROGRESS'), findsOneWidget);
      expect(
        find.text(
          'You started this on Monday, November 9 and have not finished it.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<FsChevronRow>(_card).onTap, isNotNull);
      expect(
        find.descendant(of: _finishNow, matching: find.text('FINISH NOW')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _discard, matching: find.text('DISCARD')),
        findsOneWidget,
      );
      // Both on the card, under the row.
      for (final button in <Finder>[_finishNow, _discard]) {
        expect(
          find.descendant(of: _carriedCard, matching: button),
          findsOneWidget,
        );
        expect(
          tester.getRect(button).top,
          greaterThan(tester.getRect(_card).bottom),
        );
      }
      expect(
        tester.getSemantics(_finishNow),
        isSemantics(
          label: 'Finish this workout now',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(_discard),
        isSemantics(
          label: 'Discard this workout',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('if he taps neither, the card stays, also after the app is '
        'closed and opened again', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);

      final reopened = await relaunchApp(tester, app);
      await openTab(tester, 'Train');

      expect(_card, findsOneWidget);
      expect(_finishNow, findsOneWidget);
      expect(_discard, findsOneWidget);
      expect((await reopened.savedSession(tester, _monday))!.finished, isFalse);
    });
  });

  group('Discard', () {
    testWidgets('a confirmed personal discard owns the slow lookup', (
      tester,
    ) async {
      final store = _identityStore('test-owner');
      final workouts = store.workouts as _IdentityWorkouts;
      await tester.runAsync(() async {
        await _seedIdentityWorkout(store, 'Earlier workout');
        await workouts.startSession(
          NewSession.own(
            id: 'list',
            ownerId: store.ownerId,
            name: 'Listed workout',
            startedAt: _tuesdayMorning,
            finishEventId: eid('list-finish'),
          ),
        );
      });
      await pumpApp(tester, store: store, clock: TestClock(_tuesdayMorning));
      await openTab(tester, 'Train');
      expect(tester.widget<FsButton>(_discard).onPressed, isNotNull);
      final listed = find.byKey(const ValueKey('fs-own-discard-list'));
      await tapVisible(tester, listed);
      final held = workouts.personalRead = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      await tapVisible(tester, _confirm);
      expect(tester.widget<FsButton>(_discard).onPressed, isNull);
      held.complete();
      await tester.pumpAndSettle();
      expect(listed, findsNothing);
      expect(tester.widget<FsButton>(_discard).onPressed, isNotNull);
      expect(
        find.descendant(
          of: _carriedCard,
          matching: find.text('Earlier workout'),
        ),
        findsOneWidget,
      );
      expect(
        (await tester.runAsync(
          () => workouts.readSessionById('mon'),
        ))!.finished,
        isFalse,
      );
      expect(
        await tester.runAsync(() => workouts.readSessionById('list')),
        isNull,
      );
    });

    testWidgets(
      'a failed personal discard has one notice until retry succeeds',
      (tester) async {
        final store = testStore();
        final workouts = store.workouts as TestWorkoutRepository;
        await tester.runAsync(
          () => workouts.startSession(
            NewSession.own(
              id: 'list',
              ownerId: store.ownerId,
              name: 'Listed workout',
              startedAt: _tuesdayMorning,
              finishEventId: eid('list-finish'),
            ),
          ),
        );
        await pumpApp(tester, store: store, clock: TestClock(_tuesdayMorning));
        await openTab(tester, 'Train');
        final discard = find.byKey(const ValueKey('fs-own-discard-list'));
        final notice = find.textContaining('did not discard');
        workouts.failWrites = true;
        await tapVisible(tester, discard);
        await tapVisible(tester, _confirm);
        expect(notice, findsOneWidget);
        expect(find.text(trainDiscardFailedNotice), findsOneWidget);
        expect(find.text('Listed workout'), findsOneWidget);
        workouts.failWrites = false;
        await tapVisible(tester, discard);
        await tapVisible(tester, _confirm);
        expect(notice, findsNothing);
        expect(find.text('Listed workout'), findsNothing);
      },
    );

    for (final carried in [true, false]) {
      testWidgets('a store change hides the ${carried ? "carried" : "listed"} '
          'personal discard dialog and cached Train titles', (tester) async {
        final store = testStore();
        final clock = TestClock(_tuesdayMorning);
        await tester.runAsync(() async {
          for (final (id, start) in [
            ('old', liftingEvening.subtract(const Duration(days: 7))),
            ('week', liftingEvening),
            ('card', liftingEvening.add(const Duration(minutes: 15))),
            ('list', _tuesdayMorning),
          ]) {
            await store.workouts.startSession(
              NewSession.own(
                id: id,
                ownerId: store.ownerId,
                name: 'Private $id',
                startedAt: start,
                finishEventId: eid('$id-finish'),
              ),
            );
            if (id == 'old' || id == 'week') {
              await store.workouts.finishSession(
                id,
                start.add(const Duration(minutes: 5)),
              );
            }
          }
        });
        await pumpApp(tester, store: store, clock: clock);
        await openTab(tester, 'Train');
        for (final id in ['old', 'week', 'card', 'list']) {
          expect(find.text('Private $id'), findsOneWidget);
        }
        final id = carried ? 'card' : 'list';
        await tapVisible(
          tester,
          carried
              ? _discard
              : find.byKey(const ValueKey('fs-own-discard-list')),
        );
        expect(find.textContaining('Private $id, started on'), findsOneWidget);
        unawaited(
          showDialog<void>(
            context: tester.element(_confirm),
            builder: (_) => const AlertDialog(title: Text('Covering dialog')),
          ),
        );
        await tester.pumpAndSettle();

        // Even a replacement with the same local owner id has its own data.
        final next = testStore();
        final workouts = next.workouts as TestWorkoutRepository;
        workouts.holdSessions();
        addTearDown(workouts.releaseSessions);
        await pumpApp(tester, store: next, clock: clock);
        expect(find.text('Covering dialog'), findsOneWidget);
        expect(
          find.textContaining('Private ', skipOffstage: false),
          findsNothing,
        );
        Navigator.of(tester.element(find.text('Covering dialog'))).pop();
        await tester.pumpAndSettle();
        expect(_confirm, findsNothing);
        expect(find.text('Loading your plan…'), findsOneWidget);
        workouts.failSessionsOnRefresh = true;
        workouts.releaseSessions();
        await tester.pumpAndSettle();
        expect(find.text('Your plan could not be loaded.'), findsOneWidget);
        expect(
          find.textContaining('Private ', skipOffstage: false),
          findsNothing,
        );
        expect(
          await tester.runAsync(() => store.workouts.readSessionById(id)),
          isNotNull,
        );
      });
    }

    testWidgets('asks first; "Keep it" and Android back keep the workout', (
      tester,
    ) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);

      await tapVisible(tester, _discard);
      expect(find.byType(FsDialog), findsOneWidget);
      expect(find.text('DISCARD THIS WORKOUT?'), findsOneWidget);
      expect(
        find.text('Full Body A: Back Squat, started on Monday, November 9.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Every set you logged in it is deleted from this phone and cannot '
          'be brought back. Nothing of it is counted.',
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _keep, matching: find.text('KEEP IT')),
        findsOne,
      );
      expect(
        find.descendant(of: _confirm, matching: find.text('DISCARD')),
        findsOne,
      );

      final before = (await app.savedSession(tester, _monday))!;
      expect(_setsOf(before).first, (5, 135.0, false));

      await tapVisible(tester, _keep);
      expect(find.byType(FsDialog), findsNothing);
      expect(_card, findsOneWidget);
      await _expectUntouched(tester, app, before);

      await tapVisible(tester, _discard);
      expect(find.byType(FsDialog), findsOneWidget);
      await systemBack(tester);
      expect(find.byType(FsDialog), findsNothing);
      expect(find.byType(TrainPage), findsOneWidget);
      expect(_card, findsOneWidget);
      await _expectUntouched(tester, app, before);
    });

    testWidgets('once he confirms, deletes the workout with its sets and '
        'checks nothing; it is still gone after the app is closed and '
        'opened again', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);

      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);

      expect(find.byType(FsDialog), findsNothing);
      expect(_card, findsNothing);
      expect(find.text('WORKOUT IN PROGRESS'), findsNothing);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(await app.savedDoneDays(tester), isEmpty);
      expect(_mondayRow(tester).mark, FsRowMark.chevron);
      // Today's own card is there as before.
      expect(trainTodayRow, findsOneWidget);

      final reopened = await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      expect(_card, findsNothing);
      expect(await reopened.savedSession(tester, _monday), isNull);
      expect(await reopened.savedDoneDays(tester), isEmpty);
      // What he logged on Monday is no "last time" for anything.
      final last = await tester.runAsync(
        () => reopened.store.workouts.lastTimes(
          reopened.ownerId,
          before: const LocalDate(2026, 11, 16),
          movementIds: <String>['Back Squat'],
        ),
      );
      expect(last, isEmpty);
    });

    testWidgets('a screen reader can discard it, through the buttons\' own '
        'nodes', (tester) async {
      final handle = tester.ensureSemantics();
      final app = await _withMondayLeftOpen(tester);

      await tester.ensureVisible(_discard);
      await tester.pumpAndSettle();
      await semanticsTap(tester, _discard);
      expect(find.byType(FsDialog), findsOneWidget);
      await semanticsTap(tester, _confirm);

      expect(_card, findsNothing);
      expect(await app.savedSession(tester, _monday), isNull);
      handle.dispose();
    });

    testWidgets('if it cannot be stored, the card stays and says so; once '
        'storage works it discards', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final before = (await app.savedSession(tester, _monday))!;
      workouts.failWrites = true;

      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);

      expect(_card, findsOneWidget);
      expect(find.text(_discardFailed), findsOneWidget);
      expect(
        find.descendant(of: _carriedCard, matching: find.text(_discardFailed)),
        findsOneWidget,
      );
      await _expectUntouched(tester, app, before);

      workouts.failWrites = false;
      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);
      expect(_card, findsNothing);
      expect(find.text(_discardFailed), findsNothing);
      expect(await app.savedSession(tester, _monday), isNull);
    });

    testWidgets('while it is on its way, neither button takes a tap', (
      tester,
    ) async {
      final app = await _withMondayLeftOpen(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();

      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);
      expect(_card, findsOneWidget);
      expect(tester.widget<FsButton>(_finishNow).onPressed, isNull);
      expect(tester.widget<FsButton>(_discard).onPressed, isNull);
      // Nor the row: the workout about to be deleted cannot be opened.
      expect(tester.widget<FsChevronRow>(_card).onTap, isNull);
      await tester.tap(_card, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsNothing);
      expect(find.byType(TrainPage), findsOneWidget);
      // Nor its day in "Your week".
      expect(_mondayRow(tester).onTap, isNull);
      final mondayInTheWeek = find.byKey(
        ValueKey<String>('fs-week-${_monday.iso}'),
      );
      await tester.ensureVisible(mondayInTheWeek);
      await tester.pumpAndSettle();
      await tester.tap(mondayInTheWeek, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsNothing);

      workouts.release();
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(await app.savedSession(tester, _monday), isNull);
    });

    testWidgets('while its Finish is on its way to the store, the card takes '
        'neither "Discard" nor "Finish now": a workout he finished is not '
        'offered for discarding', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pump();
      await _backToTrain(tester);

      expect(_card, findsOneWidget);
      expect(tester.widget<FsButton>(_discard).onPressed, isNull);
      expect(tester.widget<FsButton>(_finishNow).onPressed, isNull);
      await tester.tap(_discard, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsNothing);

      workouts.release();
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
      expect(await app.savedDoneDays(tester), isNotEmpty);
    });

    testWidgets('a Finish that could not be stored gives both buttons back', (
      tester,
    ) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final days = app.store.days as TestDayRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      days.failWrites = true;
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pump();
      await _backToTrain(tester);
      expect(tester.widget<FsButton>(_discard).onPressed, isNull);

      workouts.release();
      await tester.pumpAndSettle();
      days.failWrites = false;
      expect(_card, findsOneWidget);
      expect(tester.widget<FsButton>(_discard).onPressed, isNotNull);
      expect(tester.widget<FsButton>(_finishNow).onPressed, isNotNull);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
    });

    testWidgets('once it is stored, and until the page is drawn again '
        'without the workout, the day\'s row in "Your week" does not open '
        'it', (tester) async {
      final app = await _withMondayLeftOpen(tester);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      FsChevronRow mondayRow() => tester.widget<FsChevronRow>(
        find.byKey(ValueKey<String>('fs-week-${_monday.iso}')),
      );
      expect(mondayRow().onTap, isNotNull);
      workouts.holdSessions();
      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);
      await tester.pumpAndSettle();
      // Deleted, but Monday's row is still the one drawn with it.
      expect(container.read(workoutBeingDiscardedProvider), 'mon');
      expect(mondayRow().onTap, isNull);

      workouts.releaseSessions();
      await tester.pumpAndSettle();
      expect(container.read(workoutBeingDiscardedProvider), isNull);
      expect(await app.savedSession(tester, _monday), isNull);
      expect(mondayRow().onTap, isNotNull);
    });

    testWidgets('once it is deleted and the day cannot be read again, the '
        'workout is not shown from what was read before: its page says it '
        'could not be loaded, takes nothing, and "Try again" shows the day '
        'without it', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      // His workout's page is open in Today's tab, under Train.
      final live = container.listen(
        workoutViewModelProvider(const WorkoutKey(_monday)),
        (_, _) {},
        onError: (_, _) {},
      );
      addTearDown(live.close);
      await tester.pumpAndSettle();
      expect(live.read().value?.session?.id, 'mon');

      workouts.failSessionRefresh = true;
      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);
      await tester.pumpAndSettle();
      // The reading after the deletion has failed; nothing reads again
      // until he asks.
      workouts.failSessionRefresh = false;
      expect(live.read().hasError, isTrue);
      expect(await app.savedSession(tester, _monday), isNull);
      // The day is not held closed for good by a reading that failed.
      expect(container.read(workoutBeingDiscardedProvider), isNull);
      expect(container.read(discardedSessionsProvider), contains('mon'));
      expect(_card, findsNothing);

      await tapVisible(
        tester,
        find.byKey(ValueKey<String>('fs-week-${_monday.iso}')),
      );
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.text('This workout could not be loaded.'), findsOneWidget);
      expect(repsField(0, 0), findsNothing);
      expect(finishWorkoutButton, findsNothing);
      final sent = workouts.repsSent;

      await tapVisible(tester, find.text('TRY AGAIN'));
      await tester.pumpAndSettle();
      expect(find.text('This workout could not be loaded.'), findsNothing);
      expect(repsField(0, 0), findsNothing);
      expect(workouts.repsSent, sent);
      expect(await app.savedSession(tester, _monday), isNull);
    });

    testWidgets('a failed Train refresh cannot show a discarded workout card', (
      tester,
    ) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      );
      workouts.failSessionsOnRefresh = true;
      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);

      expect(await app.savedSession(tester, _monday), isNull);
      expect(container.read(workoutBeingDiscardedProvider), isNull);
      expect(container.read(discardedSessionsProvider), contains('mon'));
      final train = container.read(trainViewModelProvider);
      expect(train.hasError, isTrue);
      expect(train.value?.carriedOver?.id, 'mon');
      expect(
        find.ancestor(of: _card, matching: find.byType(FsCard)),
        findsNothing,
      );
      expect(_card, findsNothing);
      expect(_finishNow, findsNothing);
      expect(_discard, findsNothing);
    });

    testWidgets('while it is on its way and the phone\'s date goes back to '
        'the workout\'s day, Train\'s row for today does not open it', (
      tester,
    ) async {
      final clock = TestClock(_tuesdayMorning);
      final app = await _withMondayLeftOpen(tester, clock: clock);
      final workouts = app.store.workouts as TestWorkoutRepository;
      workouts.hold();
      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);
      clock.time = DateTime(2026, 11, 9, 20);
      await backgroundAndResume(tester);
      final today = find.byKey(const ValueKey<String>('fs-train-today'));
      expect(today, findsOneWidget);
      expect(tester.widget<FsChevronRow>(today).onTap, isNull);
      await tester.tap(today, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPage), findsNothing);

      workouts.release();
      await tester.pumpAndSettle();
      expect(await app.savedSession(tester, _monday), isNull);
    });

    testWidgets('a rest left running in it is gone with it, and so is its '
        'alert', (tester) async {
      final alerts = FakeRestAlerts(permitted: true);
      await _withMondayLeftOpen(
        tester,
        restAlerts: alerts,
        log: (workouts) => workouts.setRest(
          'mon-squat',
          baseSeconds: 120,
          endsAtUtc: _tuesdayMorning.toUtc().add(const Duration(minutes: 1)),
        ),
      );
      // The phone holds the alert for the running rest.
      await backgroundAndResume(tester);
      expect(alerts.waitingAt, hasLength(1));

      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);
      await tester.pumpAndSettle();

      expect(_card, findsNothing);
      expect(alerts.waitingAt, isEmpty);
    });
  });

  group('Finish now', () {
    testWidgets('goes through the workout page\'s own Finish: blank sets are '
        'asked about first, "Finish anyway" finishes it, counted on the day '
        'he started; after a close and reopen it is still finished and the '
        'card is gone', (tester) async {
      final clock = TestClock(_tuesdayMorning);
      final app = await _withMondayLeftOpen(tester, clock: clock, log: _oneSet);

      await tapVisible(tester, _finishNow);

      // Monday's page, and the question its own Finish button asks.
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(tester.widget<WorkoutPage>(find.byType(WorkoutPage)).day, _monday);
      expect(find.text('SOME SETS ARE BLANK'), findsOneWidget);
      expect(_finishAnyway, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);

      // He reads the question for five minutes. The workout is finished at
      // the moment he tapped "Finish now" on Train.
      clock.time = _tuesdayMorning.add(const Duration(minutes: 5));
      await tapVisible(tester, _finishAnyway);

      expect(lockedSummary, findsOneWidget);
      expect(find.text('Finished at 7:30 AM. Locked.'), findsOneWidget);
      expect(find.text('5 reps × 135 lb'), findsOneWidget);
      final finished = (await app.savedSession(tester, _monday))!;
      expect(finished.finished, isTrue);
      expect(finished.finishedAtUtc, _tuesdayMorning.toUtc());
      // Monday's box, not Tuesday's.
      expect(await app.savedDoneDays(tester), <LocalDate, Set<String>>{
        _monday: <String>{DayItems.workout},
      });
      expect(
        await app.savedEvents(tester, _monday, DayItems.workout),
        hasLength(1),
      );

      // Back on Train the card is gone, and Monday is checked in the week.
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(find.byType(TrainPage), findsOneWidget);
      expect(_card, findsNothing);
      expect(_mondayRow(tester).mark, FsRowMark.check);

      final reopened = await relaunchApp(tester, app);
      await openTab(tester, 'Train');
      expect(_card, findsNothing);
      expect((await reopened.savedSession(tester, _monday))!.finished, isTrue);
      expect(await reopened.savedDoneDays(tester), <LocalDate, Set<String>>{
        _monday: <String>{DayItems.workout},
      });
    });

    testWidgets('with every set filled in, finishes it at once, with no '
        'question', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);

      await tapVisible(tester, _finishNow);

      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
      expect(await app.savedDoneDays(tester), <LocalDate, Set<String>>{
        _monday: <String>{DayItems.workout},
      });
    });

    testWidgets('a set that must be fixed first finishes nothing: the page '
        'asks for the fix, and the card is still on Train', (tester) async {
      final app = await _withMondayLeftOpen(
        tester,
        // Reps on a lift that needs a weight, and no weight.
        log: (workouts) => workouts.setReps('mon-squat-s0', 5),
      );

      await tapVisible(tester, _finishNow);

      expect(find.text('FIX THIS SET FIRST'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-finish-fix')),
      );
      expect(find.byType(FsDialog), findsNothing);
      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(weightField(0, 0).hitTestable(), findsOneWidget);
      expect(lockedSummary, findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(await app.savedDoneDays(tester), isEmpty);

      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(_card, findsOneWidget);
    });

    testWidgets('"Go back" in the question leaves it in progress, on its page, '
        'and asks nothing more', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);

      await tapVisible(tester, _finishNow);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-finish-back')),
      );

      expect(find.byType(FsDialog), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      await showOnWorkoutPage(tester, repsField(0, 1));
      expect(repsField(0, 1), findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
    });

    testWidgets('the workout page opened from its row is not finished by '
        'itself', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);

      await tapVisible(tester, _card);

      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
    });
  });

  group('a request to finish now', () {
    testWidgets('for another workout than the one the page loads finishes '
        'nothing', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final before = (await app.savedSession(tester, _monday))!;

      GoRouter.of(tester.element(find.byType(TrainPage))).go(
        ShellDestinations.workoutPath(_monday.iso),
        extra: FinishNowRequest.issue(
          store: app.store,
          day: _monday,
          sessionId: 'a-workout-that-is-gone',
          tappedAt: _tuesdayMorning,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      await _expectUntouched(tester, app, before);
    });

    testWidgets('acts once: the same request again does nothing', (
      tester,
    ) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);
      await tapVisible(tester, _finishNow);
      final request = tester
          .widget<WorkoutPage>(find.byType(WorkoutPage))
          .finishNow!;
      expect(request.sessionId, 'mon');
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-finish-back')),
      );
      await _backToTrain(tester);
      final before = (await app.savedSession(tester, _monday))!;

      // As browser history would give it back: the same address, the same
      // request.
      GoRouter.of(
        tester.element(find.byType(TrainPage)),
      ).go(ShellDestinations.workoutPath(_monday.iso), extra: request);
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      await _expectUntouched(tester, app, before);
    });

    testWidgets('a screen reader can finish it now, through the button\'s own '
        'node', (tester) async {
      final handle = tester.ensureSemantics();
      final app = await _withMondayLeftOpen(tester, log: _everySet);

      await tester.ensureVisible(_finishNow);
      await tester.pumpAndSettle();
      await semanticsTap(tester, _finishNow);

      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(lockedSummary, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
      expect(await app.savedDoneDays(tester), <LocalDate, Set<String>>{
        _monday: <String>{DayItems.workout},
      });
      handle.dispose();
    });
  });

  group('a change that did not save after he left the page', () {
    // Monday's page, opened from the row, with storage slow: he types 9 in
    // the first set's reps and goes back to Train before it is stored, and
    // then it fails. He was never told.
    Future<TestWorkoutRepository> typeThenLeaveThenFail(
      WidgetTester tester,
      AppHarness app,
    ) async {
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '9');
      await _backToTrain(tester);
      workouts.failWrites = true;
      workouts.release();
      await tester.pumpAndSettle();
      workouts.failWrites = false;
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        5,
      );
      return workouts;
    }

    testWidgets('"Finish now" locks nothing: the page says it did not save, '
        'and Finish works once it is typed again and stored', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      await typeThenLeaveThenFail(tester, app);

      await tapVisible(tester, _finishNow);

      expect(find.byType(WorkoutPage), findsOneWidget);
      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(await app.savedDoneDays(tester), isEmpty);

      await typeNumber(tester, repsField(0, 0), '9');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsNothing);
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      final finished = (await app.savedSession(tester, _monday))!;
      expect(finished.finished, isTrue);
      expect(finished.exercises.first.sets[0].reps, 9);
    });

    testWidgets('the page opened again from the row says so at once, and its '
        'own Finish locks nothing', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      await typeThenLeaveThenFail(tester, app);

      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);

      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(find.byType(FsDialog), findsNothing);
      expect(lockedSummary, findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
    });

    testWidgets('one that fails after he tapped Back, before the page is '
        'gone and before it could be drawn, was never said to him: the next '
        'opening says so', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '9');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ BACK'));
      // No frame yet: the page is still there, and draws nothing more.
      workouts.failWrites = true;
      workouts.release();
      await tester.idle();
      expect(find.byType(WorkoutPage), findsOneWidget);
      await tester.pumpAndSettle();
      workouts.failWrites = false;
      expect(find.byType(WorkoutPage), findsNothing);

      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(lockedSummary, findsNothing);
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
    });

    testWidgets('one that failed far down the page, its notice at the top '
        'never on the screen, was never said to him: the next opening says '
        'so', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      // The last set of the last exercise: the top of the page is far off.
      workouts.failWrites = true;
      await typeNumber(tester, repsField(1, 1), '9');
      workouts.failWrites = false;
      expect(
        tester.state<ScrollableState>(workoutScrollable).position.pixels,
        greaterThan(150),
      );
      await systemBack(tester);
      expect(find.byType(WorkoutPage), findsNothing);

      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
    });

    testWidgets('one box fails and he is told; typed again, it fails again '
        'after he tapped Back: the second was never said, and the next '
        'opening says so', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 0), '9');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      workouts.failWrites = false;
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '8');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ BACK'));
      workouts.failWrites = true;
      workouts.release();
      await tester.idle();
      await tester.pumpAndSettle();
      workouts.failWrites = false;

      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
    });

    testWidgets('a Finish that fails while he is on Train is said on the '
        'page he opens next', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final days = app.store.days as TestDayRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      days.failWrites = true;
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pump();
      await _backToTrain(tester);
      workouts.release();
      await tester.pumpAndSettle();
      days.failWrites = false;
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);

      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      // Finish again, and it is stored: nothing is said any more.
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      expect(find.text(workoutSaveFailedNotice), findsNothing);
    });

    testWidgets('typed twice in one box, the first fails after he left and '
        'the page is opened again before the second is stored: once it is, '
        'the page stops saying so and Finish works', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '9');
      await typeNumber(tester, repsField(0, 0), '8');
      await _backToTrain(tester);
      // The first is refused; the second then waits at the store.
      workouts.failNextWrite = true;
      workouts.release();
      workouts.hold();
      await tester.pumpAndSettle();
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        5,
      );

      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);

      workouts.release();
      await tester.pumpAndSettle();
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets[0].reps,
        8,
      );
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsNothing);
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
    });

    testWidgets('one that fails in the moment he taps Back was never seen: '
        '"Finish now" locks nothing', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '9');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      // The write fails after the tap and before the next frame: the page
      // is still there to hear of it, and is gone before it could say so.
      await tester.tap(find.text('‹ BACK'));
      workouts.failNextWrite = true;
      workouts.release();
      await tester.idle();
      expect(find.byType(WorkoutPage, skipOffstage: false), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(TrainPage), findsOneWidget);

      await tapVisible(tester, _finishNow);
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
    });

    testWidgets('a page opened again while the finish is still on its way '
        'takes no change, which the finished workout would drop; if the '
        'finish fails it takes them again', (tester) async {
      for (final fails in <bool>[false, true]) {
        final app = await _withMondayLeftOpen(tester, log: _everySet);
        final workouts = app.store.workouts as TestWorkoutRepository;
        workouts.hold();
        await tapVisible(tester, _finishNow);
        await tester.pump();
        await _backToTrain(tester);
        await tapVisible(tester, _card);
        await showOnWorkoutPage(tester, repsField(0, 0));
        final before = (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.sets.first.reps;
        await tester.tap(repsField(0, 0), warnIfMissed: false);
        await tester.pump();
        expect(tester.testTextInput.isVisible, isFalse);

        if (fails) (app.store.days as TestDayRepository).failWrites = true;
        workouts.release();
        await tester.pumpAndSettle();
        final stored = (await app.savedSession(tester, _monday))!;
        expect(stored.finished, !fails);
        expect(stored.exercises.first.sets.first.reps, before);
        if (fails) {
          await typeNumber(tester, repsField(0, 0), '9');
          expect(
            (await app.savedSession(
              tester,
              _monday,
            ))!.exercises.first.sets.first.reps,
            9,
          );
        } else {
          expect(lockedSummary, findsOneWidget);
        }
      }
    });

    testWidgets('two changes of one box made before he left, the first failed '
        'and the second stored: nothing holds Finish up', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      final writes = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      ).read(workoutWritesProvider);
      final set = (await app.savedSession(
        tester,
        _monday,
      ))!.exercises.first.sets.first;
      final second = Completer<void>();
      unawaited(
        writes.add(
          _monday,
          () => Future<void>.error(StateError('refused')),
          change: SetChange.reps(set.id),
          sessionId: 'mon',
        ),
      );
      unawaited(
        writes.add(
          _monday,
          () async {
            await second.future;
            await workouts.setReps(set.id, 9);
          },
          change: SetChange.reps(set.id),
          sessionId: 'mon',
        ),
      );
      await tester.pump();
      // Opened between the two answers: it takes the failure of the first.
      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      second.complete();
      await tester.pumpAndSettle();

      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsNothing);
      final stored = (await app.savedSession(tester, _monday))!;
      expect(stored.finished, isTrue);
      expect(stored.exercises.first.sets.first.reps, 9);
    });

    testWidgets('one that fails while the line about it is scrolled out of '
        'sight was never seen: "Finish now" locks nothing', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      await showOnWorkoutPage(tester, repsField(1, 1));
      await tester.drag(workoutScrollable, const Offset(0, -3000));
      await tester.pumpAndSettle();
      workouts.failNextWrite = true;
      await typeNumber(tester, repsField(1, 1), '40');
      await tester.pumpAndSettle();
      // The line is at the head of the list, above what is on the screen.
      expect(find.text(workoutSaveFailedNotice).hitTestable(), findsNothing);
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();
      expect(find.byType(TrainPage), findsOneWidget);

      await tapVisible(tester, _finishNow);
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
    });

    testWidgets('one he was told about, tried again, and failing again in the '
        'moment he taps Back: he never heard of the second, and "Finish now" '
        'locks nothing', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.failNextWrite = true;
      await typeNumber(tester, repsField(0, 0), '9');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice).hitTestable(), findsOneWidget);

      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '8');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ BACK'));
      workouts.failNextWrite = true;
      workouts.release();
      await tester.idle();
      expect(find.byType(WorkoutPage, skipOffstage: false), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(TrainPage), findsOneWidget);

      await tapVisible(tester, _finishNow);
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
    });

    testWidgets('one the reopened page took from an earlier opening, stored '
        'since by a later try: the line goes, and Remove is back, with no '
        'tap of his', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      await tapVisible(tester, _card);
      await showOnWorkoutPage(tester, addSetButton(0));
      await tester.tap(addSetButton(0));
      await tester.pumpAndSettle();
      final added = (await app.savedSession(
        tester,
        _monday,
      ))!.exercises.first.sets.last;
      await _backToTrain(tester);
      final writes = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      ).read(workoutWritesProvider);
      final second = Completer<void>();
      for (final write in <Future<void> Function()>[
        () => Future<void>.error(StateError('refused')),
        () => second.future,
      ]) {
        unawaited(
          writes.add(
            _monday,
            write,
            change: SetChange.reps(added.id),
            sessionId: 'mon',
          ),
        );
      }
      await tester.pump();
      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);

      second.complete();
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsNothing);
      await showOnWorkoutPage(tester, removeSetButton(0, 3));
      expect(removeSetButton(0, 3), findsOneWidget);
    });

    testWidgets('one that fails while he is on another tab was never seen, '
        'though its line stands at the head of the page there', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '9');
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await openTab(tester, 'Today');
      workouts.failNextWrite = true;
      workouts.release();
      await tester.pumpAndSettle();

      // Back to Train by Today's Workout box, not to the page.
      await showBox(tester, 't_workout');
      await tester.tap(box('t_workout'));
      await tester.pumpAndSettle();
      expect(find.byType(TrainPage), findsOneWidget);
      await tapVisible(tester, _finishNow);
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
    });

    testWidgets('a second try from the earlier opening that fails while he '
        'looks at the line is one he was told about: it holds nothing up '
        'afterwards', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final writes = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      ).read(workoutWritesProvider);
      final set = (await app.savedSession(
        tester,
        _monday,
      ))!.exercises.first.sets.first;
      final second = Completer<void>();
      for (final write in <Future<void> Function()>[
        () => Future<void>.error(StateError('refused')),
        () => second.future,
      ]) {
        unawaited(
          writes.add(
            _monday,
            write,
            change: SetChange.reps(set.id),
            sessionId: 'mon',
          ),
        );
      }
      await tester.pump();
      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      second.completeError(StateError('refused'));
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      await tester.tap(find.text('‹ BACK'));
      await tester.pumpAndSettle();

      await tapVisible(tester, _finishNow);
      await tester.pumpAndSettle();
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
    });

    testWidgets('a finish that fails after he left the page: the page he has '
        'opened again says so, and so does the next one he opens', (
      tester,
    ) async {
      for (final reopened in <bool>[true, false]) {
        final app = await _withMondayLeftOpen(tester, log: _everySet);
        final workouts = app.store.workouts as TestWorkoutRepository;
        workouts.hold();
        await tapVisible(tester, _finishNow);
        await tester.pump();
        await _backToTrain(tester);
        if (reopened) await tapVisible(tester, _card);
        (app.store.days as TestDayRepository).failWrites = true;
        workouts.release();
        await tester.pumpAndSettle();
        (app.store.days as TestDayRepository).failWrites = false;
        if (!reopened) await tapVisible(tester, _card);
        expect((await app.savedSession(tester, _monday))!.finished, isFalse);
        expect(find.text(workoutSaveFailedNotice), findsOneWidget);

        // Nothing he entered is missing, so Finish goes on.
        await showOnWorkoutPage(tester, finishWorkoutButton);
        await tester.tap(finishWorkoutButton);
        await tester.pumpAndSettle();
        expect(lockedSummary, findsOneWidget);
        expect(find.text(workoutSaveFailedNotice), findsNothing);
      }
    });

    testWidgets('a finish given up after he left, because the workout could '
        'not be read, is said on the next page he opens', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '9');
      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pump();
      await _backToTrain(tester);
      workouts.failSingleSessionReads = true;
      workouts.release();
      await tester.pumpAndSettle();
      workouts.failSingleSessionReads = false;
      expect((await app.savedSession(tester, _monday))!.finished, isFalse);
      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
    });

    testWidgets('once the workout is finished after all, from another opening, '
        'the page no longer says that it did not save', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final writes = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      ).read(workoutWritesProvider);
      final retry = Completer<void>();
      for (final write in <Future<void> Function()>[
        () => Future<void>.error(StateError('refused')),
        () async {
          await retry.future;
          await app.store.workouts.finishSession('mon', _tuesdayMorning);
        },
      ]) {
        unawaited(
          writes.add(_monday, write, change: finishChange, sessionId: 'mon'),
        );
      }
      await tester.pump();
      await tapVisible(tester, _card);
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      retry.complete();
      await tester.pumpAndSettle();
      expect(lockedSummary, findsOneWidget);
      expect(find.text(workoutSaveFailedNotice), findsNothing);
    });

    testWidgets('one he was told about on the page is forgotten when he '
        'leaves it, as before: the page then shows and finishes what is '
        'stored', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      workouts.failWrites = true;
      await typeNumber(tester, repsField(0, 0), '9');
      workouts.failWrites = false;
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      await _backToTrain(tester);

      await tapVisible(tester, _finishNow);

      expect(find.text(workoutSaveFailedNotice), findsNothing);
      expect(lockedSummary, findsOneWidget);
      final finished = (await app.savedSession(tester, _monday))!;
      expect(finished.finished, isTrue);
      expect(finished.exercises.first.sets[0].reps, 5);
    });
  });

  group('what a failed change leaves behind', () {
    testWidgets('a change that failed in a workout he then discarded does not '
        'hold up the workout he starts in its place on the same day', (
      tester,
    ) async {
      final clock = TestClock(_tuesdayMorning);
      final app = await _withMondayLeftOpen(
        tester,
        clock: clock,
        log: _everySet,
      );
      final workouts = app.store.workouts as TestWorkoutRepository;
      // A change to Monday's first set fails after he left its page.
      await tapVisible(tester, _card);
      workouts.hold();
      await typeNumber(tester, repsField(0, 0), '9');
      await _backToTrain(tester);
      workouts.failWrites = true;
      workouts.release();
      await tester.pumpAndSettle();
      workouts.failWrites = false;
      // He discards Monday's workout.
      await tapVisible(tester, _discard);
      await tapVisible(tester, _confirm);
      expect(_card, findsNothing);

      // A change of time zone makes it Monday again, and he starts
      // Monday's workout anew.
      clock.time = DateTime(2026, 11, 9, 20);
      await backgroundAndResume(tester);
      await tapVisible(tester, trainTodayRow);
      await startWorkout(tester);
      expect(find.text(workoutSaveFailedNotice), findsNothing);

      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsNothing);
      await tapVisible(tester, _finishAnyway);
      expect(lockedSummary, findsOneWidget);
      final replacement = (await app.savedSession(tester, _monday))!;
      expect(replacement.id, isNot('mon'));
      expect(replacement.finished, isTrue);
    });

    testWidgets('Remove on a reopened page waits for what he typed in the row '
        'on the earlier opening: if that fails, the row stays and the page '
        'says so', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _oneSet);
      final workouts = app.store.workouts as TestWorkoutRepository;
      await tapVisible(tester, _card);
      await showOnWorkoutPage(tester, addSetButton(0));
      await tester.tap(addSetButton(0));
      await tester.pumpAndSettle();
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets,
        hasLength(4),
      );

      // He types in the new row while storage is slow, and leaves.
      workouts.hold();
      await typeNumber(tester, repsField(0, 3), '6');
      await _backToTrain(tester);
      // He opens it again before the write has failed: the store still
      // holds the row empty, so Remove is offered.
      await tapVisible(tester, _card);
      await showOnWorkoutPage(tester, removeSetButton(0, 3));
      workouts.failNextWrite = true;
      await tester.tap(removeSetButton(0, 3));
      await tester.pump();
      workouts.release();
      await tester.pumpAndSettle();

      // The row stays, for him to type in again, and the page says so.
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets,
        hasLength(4),
      );
      await tester.drag(workoutScrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsOneWidget);
      await typeNumber(tester, repsField(0, 3), '6');
      expect(
        (await app.savedSession(
          tester,
          _monday,
        ))!.exercises.first.sets.last.reps,
        6,
      );
    });

    testWidgets('a failure kept for an added row that is then removed holds '
        'nothing up: Finish goes on', (tester) async {
      final app = await _withMondayLeftOpen(tester, log: _everySet);
      await tapVisible(tester, _card);
      await showOnWorkoutPage(tester, addSetButton(0));
      await tester.tap(addSetButton(0));
      await tester.pumpAndSettle();
      final added = (await app.savedSession(
        tester,
        _monday,
      ))!.exercises.first.sets.last;
      await _backToTrain(tester);
      // As an earlier opening of the page leaves it: a change to the
      // added row that could not be stored, one Remove does not wait on.
      final writes = ProviderScope.containerOf(
        tester.element(find.byType(TrainPage)),
      ).read(workoutWritesProvider);
      await tester.runAsync(
        () => writes.add(
          _monday,
          () => Future<void>.error(StateError('refused')),
          change: SetChange.tick(added.id),
          sessionId: 'mon',
        ),
      );

      await tapVisible(tester, _card);
      await showOnWorkoutPage(tester, removeSetButton(0, 3));
      await tester.tap(removeSetButton(0, 3));
      await tester.pumpAndSettle();
      expect(
        (await app.savedSession(tester, _monday))!.exercises.first.sets,
        hasLength(3),
      );

      await showOnWorkoutPage(tester, finishWorkoutButton);
      await tester.tap(finishWorkoutButton);
      await tester.pumpAndSettle();
      expect(find.text(workoutSaveFailedNotice), findsNothing);
      expect(lockedSummary, findsOneWidget);
      expect((await app.savedSession(tester, _monday))!.finished, isTrue);
    });
  });

  group('text size', () {
    testWidgets('at 3.12 times on an iPhone SE every word on the card and in '
        'the question before Discard is whole', (tester) async {
      await _withMondayLeftOpen(
        tester,
        size: const Size(375, 667),
        textScale: 3.12,
      );

      expect(tester.takeException(), isNull);
      _expectEveryWordWhole(tester, _carriedCard);
      // The two buttons, one under the other, each as wide as the card.
      final finish = tester.getRect(_finishNow);
      final discard = tester.getRect(_discard);
      expect(discard.top, greaterThan(finish.bottom));
      expect(finish.width, moreOrLessEquals(discard.width));

      await tapVisible(tester, _discard);
      expect(find.byType(FsDialog), findsOneWidget);
      final box = find.descendant(
        of: find.byType(FsDialog),
        matching: find.byType(Material),
      );
      _expectEveryWordWhole(tester, box.first);
      await tester.ensureVisible(_keep);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    for (final (name, size, scale) in <(String, Size, double)>[
      ('at 1.3 times the text size', phone, 1.3),
      ('at 2.0 times the text size', phone, 2.0),
      (
        'on a small phone at 1.3 times the text size',
        const Size(320, 568),
        1.3,
      ),
    ]) {
      testWidgets('nothing on Train overflows with the card $name', (
        tester,
      ) async {
        await _withMondayLeftOpen(tester, size: size, textScale: scale);
        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byType(TrainPage),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        _expectEveryWordWhole(tester, _carriedCard);
      });
    }

    testWidgets('at the default size the buttons take their own room under '
        'the row, and nothing else on Train moves', (tester) async {
      Rect at(Finder finder) => tester.getRect(finder);
      final header = find.text('TRAIN').first;
      final below = <String, Finder>{
        'status': find.byKey(const ValueKey<String>('fs-train-status')),
        'today': trainTodayRow,
        'your week': find.text('Your week'),
        'Monday': find.byKey(ValueKey<String>('fs-week-${_monday.iso}')),
      };

      // Train with no workout left open.
      await pumpApp(tester, clock: TestClock(_tuesdayMorning));
      await openTab(tester, 'Train');
      final headerWithout = at(header);
      final without = <String, Rect>{
        for (final entry in below.entries) entry.key: at(entry.value),
      };
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await _withMondayLeftOpen(tester);
      // Where the card's own lines and row stood on main before the
      // buttons, at 620937b8, measured on this screen: they have not moved.
      for (final (what, finder, before) in <(String, Finder, Rect)>[
        (
          'label',
          find.text('WORKOUT IN PROGRESS'),
          const Rect.fromLTRB(30, 189.5, 360, 209.5),
        ),
        (
          'line',
          find.textContaining('You started this on'),
          const Rect.fromLTRB(30, 213.5, 360, 253.5),
        ),
        ('row', _card, const Rect.fromLTRB(30, 265.5, 360, 329.5)),
      ]) {
        final now = at(finder);
        for (final (edge, a, b) in <(String, double, double)>[
          ('left', now.left, before.left),
          ('top', now.top, before.top),
          ('right', now.right, before.right),
          ('bottom', now.bottom, before.bottom),
        ]) {
          expect(a, moreOrLessEquals(b, epsilon: 0.5), reason: '$what $edge');
        }
      }
      expect(at(header), headerWithout);

      // The buttons: side by side, 12 under the row, one button high.
      final row = at(_card);
      final finish = at(_finishNow);
      final discard = at(_discard);
      expect(finish.top, moreOrLessEquals(row.bottom + 12));
      expect(discard.top, finish.top);
      expect(finish.height, 48);
      expect(discard.height, 48);
      expect(finish.left, row.left);
      expect(discard.right, row.right);
      expect(discard.left, greaterThan(finish.right));
      final card = at(_carriedCard);
      expect(card.bottom, moreOrLessEquals(finish.bottom + 14));
      final room = finish.bottom - row.bottom;
      expect(room, moreOrLessEquals(60));

      // On main the card moved what is under it down by 190 points: its
      // height, 168, and the space after it. Now by the buttons' room more,
      // and every line under it keeps its size.
      for (final entry in below.entries) {
        final now = at(entry.value);
        final before = without[entry.key]!;
        expect(now.size, before.size, reason: entry.key);
        expect(now.left, before.left, reason: entry.key);
        expect(
          now.top - before.top,
          moreOrLessEquals(190 + room),
          reason: entry.key,
        );
      }
    });
  });
}
