import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/features/today/data/drift_day_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/drift_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/domain/lift_note.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

import '../../support/event_ids.dart';
import '../../support/fs_test_support.dart';
import 'workout_repository_contract.dart'
    show AskedOfAWeek, exercise, newSession, ownerA, ownerB;

const _reminder = 'Set the rack one notch lower';
const _movement = 'Back Squat';
const _fieldKey = ValueKey<String>('fs-lift-note-text');
const _saveKey = ValueKey<String>('fs-save-lift-note');

Finder _noteButton(int position) =>
    find.byKey(ValueKey<String>('fs-workout-lift-note-$position'));

Finder get _field => find.descendant(
  of: find.byKey(_fieldKey),
  matching: find.byType(TextField),
);

Future<void> _openEditor(WidgetTester tester, int position) async {
  final button = _noteButton(position);
  await showOnWorkoutPage(tester, button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<bool> _save(
  WorkoutRepository workouts,
  String text, {
  String owner = ownerA,
  String session = 'first',
  String movement = _movement,
  String change = 'note-one',
}) => workouts.saveLiftNote(
  owner,
  sessionId: session,
  exerciseId: '$session-squat',
  movementId: movement,
  changeId: eid(change),
  text: text,
);

WorkoutSession _otherSession(String id, DateTime at, String owner) {
  final made = newSession(id, at, owner: owner);
  return WorkoutSession(
    id: id,
    ownerId: owner,
    day: LocalDate.of(at),
    program: made.program,
    planDay: made.planDay,
    planWeek: made.planWeek,
    title: made.title,
    sessionType: made.sessionType,
    minutes: made.minutes,
    startedAtUtc: at.toUtc(),
    startUtcOffset: at.timeZoneOffset,
    finishEventId: made.finishEventId,
    exercises: made.exercises,
  );
}

class _RefusingNotes extends TestWorkoutRepository {
  _RefusingNotes(super.days);

  bool refuse = true;
  Completer<void>? saveGate;
  bool startedSaving = false;

  @override
  Future<bool> saveLiftNote(
    String ownerId, {
    required String sessionId,
    required String exerciseId,
    required String movementId,
    required String changeId,
    required String text,
  }) async {
    startedSaving = true;
    await saveGate?.future;
    if (refuse) throw const LiftNoteStoreFailure();
    return super.saveLiftNote(
      ownerId,
      sessionId: sessionId,
      exerciseId: exerciseId,
      movementId: movementId,
      changeId: changeId,
      text: text,
    );
  }
}

Future<void> _coverEditor(WidgetTester tester) => showFsDialog<void>(
  tester.element(find.byType(WorkoutPage)),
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

Future<void> _replaceStore(WidgetTester tester, LocalStore store) async {
  final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        ...scope.overrides.skip(1),
      ],
      child: scope.child,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final switchTab in [true, false]) {
    testWidgets('a retained lift-note opener only works on the visible '
        'workout (switch tab: $switchTab)', (tester) async {
      final store = testStore();
      await tester.runAsync(() async {
        await store.workouts.storeOtherWorkout(
          _otherSession('first', liftingEvening, store.ownerId),
        );
        expect(
          await _save(store.workouts, _reminder, owner: store.ownerId),
          isTrue,
        );
      });
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, _noteButton(0));
      final open = tester.widget<FsButton>(_noteButton(0)).onPressed!;
      final source = tester.element(_noteButton(0));
      final nested = Navigator.of(source);
      final walk = find.byKey(const ValueKey<String>('fs-tab-walk'));
      final train = find.byKey(const ValueKey<String>('fs-tab-train'));
      Future<void>? covering;
      if (switchTab) {
        await tester.tap(walk);
      } else {
        covering = nested.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Covering workout page')),
          ),
        );
      }
      await tester.pumpAndSettle();
      expect(source.mounted, isTrue);
      expect(ModalRoute.of(source)?.isCurrent, switchTab);
      if (switchTab) {
        expect(TickerMode.valuesOf(source).enabled, isFalse);
      } else {
        expect(find.text('Covering workout page'), findsOneWidget);
      }

      open();
      await tester.pumpAndSettle();
      expect(find.byKey(_fieldKey, skipOffstage: false), findsNothing);

      if (switchTab) {
        await tester.tap(train);
      } else {
        nested.pop();
      }
      await tester.pumpAndSettle();
      await covering;
      await _openEditor(tester, 0);
      expect(tester.widget<TextField>(_field).controller!.text, _reminder);
    });
  }

  testWidgets('a store replacement scrubs a covered lift-note editor and '
      'its stale callbacks cannot write or reopen it with matching IDs', (
    tester,
  ) async {
    final original = testStore();
    final replacement = testStore();
    expect(replacement.ownerId, original.ownerId);
    await tester.runAsync(() async {
      for (final store in [original, replacement]) {
        await store.workouts.storeOtherWorkout(
          _otherSession('first', liftingEvening, store.ownerId),
        );
      }
      expect(
        await _save(original.workouts, _reminder, owner: original.ownerId),
        isTrue,
      );
    });

    await pumpApp(tester, store: original, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await showOnWorkoutPage(tester, _noteButton(0));
    final staleOpen = tester.widget<FsButton>(_noteButton(0)).onPressed!;
    await _openEditor(tester, 0);
    expect(tester.widget<TextField>(_field).controller!.text, _reminder);
    await tester.enterText(_field, 'Draft from the first store');
    await tester.pumpAndSettle();
    final staleSave = tester.widget<FsButton>(find.byKey(_saveKey)).onPressed!;
    final staleCancel = tester
        .widget<FsButton>(find.widgetWithText(FsButton, 'CANCEL'))
        .onPressed!;
    final cover = _coverEditor(tester);
    await tester.pumpAndSettle();

    await _replaceStore(tester, replacement);
    expect(find.byKey(_fieldKey, skipOffstage: false), findsNothing);
    staleSave();
    staleCancel();
    await tester.pumpAndSettle();
    expect(find.text('CLOSE COVER'), findsOneWidget);
    await tester.tap(find.text('CLOSE COVER'));
    await tester.pumpAndSettle();
    await cover;
    staleOpen();
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    expect(find.text(_reminder, skipOffstage: false), findsNothing);
    expect(
      find.text('Draft from the first store', skipOffstage: false),
      findsNothing,
    );
    final notes = (await tester.runAsync(
      () async => (
        await original.workouts
            .watchLiftNote(original.ownerId, _movement)
            .first,
        await replacement.workouts
            .watchLiftNote(replacement.ownerId, _movement)
            .first,
      ),
    ))!;
    expect(notes.$1?.body.value, _reminder);
    expect(notes.$2, isNull);
    await _openEditor(tester, 0);
    expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
  });

  testWidgets('a retained lift-note Save cannot write to a replacement '
      'store before the editor rebuilds', (tester) async {
    final original = testStore();
    final replacement = testStore();
    await tester.runAsync(() async {
      for (final store in [original, replacement]) {
        await store.workouts.storeOtherWorkout(
          _otherSession('first', liftingEvening, store.ownerId),
        );
      }
    });
    await pumpApp(tester, store: original, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await _openEditor(tester, 0);
    await tester.enterText(_field, _reminder);
    await tester.pumpAndSettle();
    final save = tester.widget<FsButton>(find.byKey(_saveKey)).onPressed!;
    final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
    final container = ProviderScope.containerOf(tester.element(_field));
    container.updateOverrides([
      localStoreProvider.overrideWithValue(replacement),
      ...scope.overrides.skip(1),
    ]);
    expect(container.read(localStoreProvider), same(replacement));
    save();
    await tester.pumpAndSettle();
    for (final store in [original, replacement]) {
      final note = await tester.runAsync(
        () => store.workouts.watchLiftNote(store.ownerId, _movement).first,
      );
      expect(note, isNull);
    }
    expect(_field, findsNothing);
  });

  for (final switchStore in [false, true]) {
    testWidgets('a delayed successful lift-note save preserves its covering '
        'dialog and store (replace store: $switchStore)', (tester) async {
      final days = TestDayRepository();
      final workouts = _RefusingNotes(days)
        ..refuse = false
        ..saveGate = Completer<void>();
      final base = testStore(days: days);
      final app = await pumpApp(
        tester,
        store: LocalStore(
          ownerId: base.ownerId,
          days: days,
          journal: base.journal,
          settings: base.settings,
          workouts: workouts,
          close: base.close,
        ),
        clock: TestClock(liftingEvening),
      );
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openEditor(tester, 0);
      await tester.enterText(_field, _reminder);
      await tapVisible(tester, find.byKey(_saveKey));
      await tester.pumpAndSettle();
      expect(workouts.startedSaving, isTrue);
      final cover = _coverEditor(tester);
      await tester.pumpAndSettle();

      final replacement = testStore();
      if (switchStore) {
        final began = (await app.savedSession(
          tester,
          LocalDate.of(liftingEvening),
        ))!;
        await tester.runAsync(
          () => replacement.workouts.storeOtherWorkout(began),
        );
        await _replaceStore(tester, replacement);
        expect(find.byKey(_fieldKey, skipOffstage: false), findsNothing);
      }

      workouts.saveGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('CLOSE COVER'), findsOneWidget);
      expect(find.byKey(_fieldKey, skipOffstage: false), findsNothing);
      expect(
        (await tester.runAsync(
          () => workouts.watchLiftNote(app.ownerId, _movement).first,
        ))?.body.value,
        _reminder,
      );
      if (switchStore) {
        expect(
          await tester.runAsync(
            () => replacement.workouts
                .watchLiftNote(replacement.ownerId, _movement)
                .first,
          ),
          isNull,
        );
      }
      await tester.tap(find.text('CLOSE COVER'));
      await tester.pumpAndSettle();
      await cover;
      expect(_field, findsNothing);
    });
  }

  for (final useSqlite in [false, true]) {
    test(
      'discarding the source keeps its owner’s reminder for a later workout (sqlite: $useSqlite)',
      () async {
        final db = useSqlite ? AppDatabase(NativeDatabase.memory()) : null;
        if (db != null) addTearDown(db.close);
        final WorkoutRepository workouts = db == null
            ? TestWorkoutRepository(TestDayRepository())
            : DriftWorkoutRepository(db, DriftDayRepository(db));
        final at = DateTime(2026, 11, 12, 18);
        await workouts.startSession(newSession('first', at));
        expect(await _save(workouts, _reminder), isTrue);
        expect(
          await workouts.discardSession(
            'first',
            seen: await workouts.seen(ownerA, LocalDate.of(at)),
          ),
          DiscardOutcome.discarded,
        );
        expect(await workouts.readSessionById('first'), isNull);
        final later = at.add(const Duration(days: 7));
        await workouts.startSession(
          newSession(
            'later',
            later,
            seen: await workouts.seen(ownerA, LocalDate.of(later)),
          ),
        );
        final note = await workouts.watchLiftNote(ownerA, _movement).first;
        expect(note?.ownerId, ownerA);
        expect(note?.sessionId, 'first');
        expect(note?.body.value, _reminder);
        expect(await workouts.watchLiftNote(ownerB, _movement).first, isNull);
      },
    );
    test(
      'an older session cannot replace or clear the later note (sqlite: $useSqlite)',
      () async {
        final db = useSqlite ? AppDatabase(NativeDatabase.memory()) : null;
        if (db != null) addTearDown(db.close);
        final WorkoutRepository workouts = db == null
            ? TestWorkoutRepository(TestDayRepository())
            : DriftWorkoutRepository(db, DriftDayRepository(db));
        final at = DateTime(2026, 11, 12, 18);
        await workouts.startSession(newSession('first', at));
        await workouts.storeOtherWorkout(
          _otherSession('later', at.add(const Duration(days: 1)), ownerA),
        );
        expect(await _save(workouts, _reminder, session: 'later'), isTrue);
        expect(await _save(workouts, 'stale', change: 'older-write'), isFalse);
        expect(await _save(workouts, ' ', change: 'older-clear'), isFalse);
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          _reminder,
        );
      },
    );
    test(
      'equal start times cannot overwrite another session (sqlite: $useSqlite)',
      () async {
        final db = useSqlite ? AppDatabase(NativeDatabase.memory()) : null;
        if (db != null) addTearDown(db.close);
        final WorkoutRepository workouts = db == null
            ? TestWorkoutRepository(TestDayRepository())
            : DriftWorkoutRepository(db, DriftDayRepository(db));
        final at = DateTime(2026, 11, 12, 18);
        await workouts.startSession(newSession('first', at));
        await workouts.storeOtherWorkout(_otherSession('later', at, ownerA));
        expect(await _save(workouts, _reminder, session: 'later'), isTrue);
        expect(await _save(workouts, 'stale', change: 'stale'), isFalse);
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          _reminder,
        );
        expect(await _save(workouts, ' ', change: 'clear'), isFalse);
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          _reminder,
        );
      },
    );
    test(
      'later notes and replayed clears are protected (sqlite: $useSqlite)',
      () async {
        final db = useSqlite ? AppDatabase(NativeDatabase.memory()) : null;
        if (db != null) addTearDown(db.close);
        final WorkoutRepository workouts = db == null
            ? TestWorkoutRepository(TestDayRepository())
            : DriftWorkoutRepository(db, DriftDayRepository(db));
        final at = DateTime(2026, 11, 12, 18);
        await workouts.startSession(newSession('first', at));
        final later = at.add(const Duration(days: 1));
        await workouts.startSession(
          newSession(
            'later',
            later,
            seen: await workouts.seen(ownerA, LocalDate.of(later)),
          ),
        );
        expect(await _save(workouts, _reminder, session: 'later'), isTrue);
        expect(await _save(workouts, ' ', session: 'later'), isTrue);
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          _reminder,
        );
        expect(await _save(workouts, 'stale', change: 'stale'), isFalse);
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          _reminder,
        );
      },
    );
  }
  testWidgets('an older session hides its editor when a newer note exists', (
    tester,
  ) async {
    final store = testStore();
    final laterAt = liftingEvening.add(const Duration(days: 7));
    await tester.runAsync(() async {
      await store.workouts.storeOtherWorkout(
        _otherSession('first', liftingEvening, store.ownerId),
      );
      await store.workouts.storeOtherWorkout(
        _otherSession('later', laterAt, store.ownerId),
      );
      expect(
        await _save(
          store.workouts,
          _reminder,
          owner: store.ownerId,
          session: 'later',
        ),
        isTrue,
      );
    });
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    expect(find.text(_reminder), findsNothing);
    expect(_noteButton(0), findsNothing);
  });

  testWidgets(
    'an older open editor cannot replace a newer note; the next session sees it',
    (tester) async {
      final app = await pumpApp(tester, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await _openEditor(tester, 0);
      await tester.enterText(_field, 'Older draft');
      final laterAt = liftingEvening.add(const Duration(days: 7));
      await tester.runAsync(() async {
        await app.store.workouts.storeOtherWorkout(
          _otherSession('later', laterAt, app.ownerId),
        );
        expect(
          await _save(
            app.store.workouts,
            _reminder,
            owner: app.ownerId,
            session: 'later',
          ),
          isTrue,
        );
      });
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(_saveKey));
      await tester.pumpAndSettle();
      expect(find.text('The note did not save. Try again.'), findsOneWidget);
      expect(
        (await tester.runAsync(
          () => app.store.workouts.watchLiftNote(app.ownerId, _movement).first,
        ))?.body.value,
        _reminder,
      );
      await tapVisible(tester, find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(_noteButton(0), findsNothing);
      final thirdAt = laterAt.add(const Duration(days: 7));
      await tester.runAsync(
        () => app.store.workouts.storeOtherWorkout(
          _otherSession('third', thirdAt, app.ownerId),
        ),
      );
      final router = GoRouter.of(tester.element(find.byType(WorkoutPage)));
      router.go('/train/workout/${LocalDate.of(thirdAt).iso}?session=third');
      await tester.pumpAndSettle();
      await showOnWorkoutPage(tester, find.text(_reminder));
      expect(find.text(_reminder), findsOneWidget);
    },
  );

  testWidgets(
    'a later note has its own heading after an older dated working set',
    (tester) async {
      final store = testStore();
      final firstAt = liftingEvening.subtract(const Duration(days: 14));
      final noteAt = liftingEvening.subtract(const Duration(days: 7));
      await tester.runAsync(() async {
        final workouts = store.workouts;
        await workouts.storeOtherWorkout(
          _otherSession('first', firstAt, store.ownerId),
        );
        await workouts.setReps('first-squat-s0', 5);
        await workouts.setWeight('first-squat-s0', 135);
        await workouts.finishSession(
          'first',
          firstAt.add(const Duration(minutes: 20)),
        );
        await workouts.storeOtherWorkout(
          _otherSession('later', noteAt, store.ownerId),
        );
        expect(
          await _save(
            workouts,
            _reminder,
            owner: store.ownerId,
            session: 'later',
          ),
          isTrue,
        );
        await workouts.finishSession(
          'later',
          noteAt.add(const Duration(minutes: 20)),
        );
        await workouts.storeOtherWorkout(
          _otherSession('third', liftingEvening, store.ownerId),
        );
      });
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, find.text(_reminder));
      expect(find.text('LAST TIME · OCT 26'), findsOneWidget);
      expect(
        find.text('135 lb × 5 reps on your last working set'),
        findsOneWidget,
      );
      expect(find.text('NOTE FOR NEXT TIME'), findsOneWidget);
      expect(find.text(_reminder), findsOneWidget);
    },
  );

  testWidgets(
    'a saved reminder appears on the matching lift after reopening SQLite',
    (tester) async {
      final folder = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('fs-lift-notes-'),
      ))!;
      addTearDown(() => folder.delete(recursive: true));
      final first = (await tester.runAsync(
        () => openLocalStoreIn(folder, background: false),
      ))!;
      var firstClosed = false;
      addTearDown(() async {
        if (!firstClosed) await first.close();
      });
      await pumpApp(tester, store: first, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      expect(_noteButton(0), findsNothing);
      await startWorkout(tester);
      await _openEditor(tester, 0);
      await tester.enterText(_field, _reminder);
      await tapVisible(tester, find.byKey(_saveKey));
      await tester.pumpAndSettle();
      expect(find.text('EDIT NOTE FOR NEXT TIME'), findsOneWidget);
      expect(find.text(_reminder), findsNothing);

      final began = (await first.workouts.readSession(
        first.ownerId,
        LocalDate.of(liftingEvening),
      ))!;
      final movement = began.exercises.first.movementId;
      await first.workouts.finishSession(
        began.id,
        liftingEvening.add(const Duration(minutes: 20)),
      );
      await tester.pumpAndSettle();
      expect(_noteButton(0), findsNothing);
      expect(find.text(_reminder), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.runAsync(first.close);
      firstClosed = true;

      final nextDay = liftingEvening.add(const Duration(days: 7));
      final reopened = (await tester.runAsync(() async {
        final store = await openLocalStoreIn(folder, background: false);
        // A different workout puts the same movement on the second row.
        await store.workouts.startSession(
          newSession(
            'next-workout',
            nextDay,
            owner: store.ownerId,
            seen: await store.workouts.seen(
              store.ownerId,
              LocalDate.of(nextDay),
            ),
            exercises: [
              exercise('next-press', position: 0, movementId: 'Bench Press'),
              exercise('next-squat', position: 1, movementId: movement),
            ],
          ),
        );
        return store;
      }))!;
      addTearDown(reopened.close);
      await pumpApp(tester, store: reopened, clock: TestClock(nextDay));
      await openTodaysWorkout(tester);
      await showOnWorkoutPage(tester, find.text(_reminder));
      final squatCard = find.byKey(
        const ValueKey<String>('fs-workout-row-exercise-next-squat'),
      );
      expect(
        find.descendant(of: squatCard, matching: find.text(_reminder)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: squatCard, matching: find.text('LAST TIME')),
        findsOneWidget,
      );
      expect(find.text(_reminder), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('the editor keeps 280 characters and retries a failed save', (
    tester,
  ) async {
    final days = TestDayRepository();
    final workouts = _RefusingNotes(days);
    final base = testStore(days: days);
    final app = await pumpApp(
      tester,
      store: LocalStore(
        ownerId: base.ownerId,
        days: days,
        journal: base.journal,
        settings: base.settings,
        workouts: workouts,
        close: base.close,
      ),
      size: const Size(320, 568),
      textScale: 1.3,
      clock: TestClock(liftingEvening),
    );
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    await _openEditor(tester, 0);
    final field = tester.widget<TextField>(_field);
    expect(
      field.decoration?.hintText,
      'A reminder for the next time you do this lift.',
    );
    expect(field.enableIMEPersonalizedLearning, isFalse);
    tester.view.viewInsets = const FakeViewPadding(bottom: 215);
    await tester.pumpAndSettle();
    final text = 'a' * maxLiftNoteLength;
    await tester.enterText(_field, '${text}b');
    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(find.text('The note did not save. Try again.'), findsOneWidget);
    expect(field.controller!.text, text);
    expect(
      await tester.runAsync(
        () => workouts.watchLiftNote(app.ownerId, _movement).first,
      ),
      isNull,
    );
    expect(tester.takeException(), isNull);

    workouts.refuse = false;
    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    final saved = await tester.runAsync(
      () => workouts.watchLiftNote(app.ownerId, _movement).first,
    );
    expect(saved?.body.value, text);
    expect(tester.takeException(), isNull);
  });

  test(
    'only the owner and movement can read a note and workout rows stay clean',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final workouts = DriftWorkoutRepository(
        database,
        DriftDayRepository(database),
      );
      final at = DateTime(2026, 11, 12, 18, 10);
      await workouts.startSession(newSession('first', at));
      await workouts.startSession(newSession('second', at, owner: ownerB));

      expect(await _save(workouts, _reminder, owner: ownerB), isFalse);
      expect(await _save(workouts, _reminder, movement: 'Plank'), isFalse);
      expect(await _save(workouts, 'x' * (maxLiftNoteLength + 1)), isFalse);
      expect(await workouts.watchLiftNote(ownerA, _movement).first, isNull);
      expect(await _save(workouts, _reminder), isTrue);
      expect(await _save(workouts, 'Replay cannot replace the body'), isTrue);
      expect(await workouts.watchLiftNote(ownerB, _movement).first, isNull);
      expect(await workouts.watchLiftNote(ownerA, 'Plank').first, isNull);
      expect(
        await _save(
          workouts,
          'A separate reminder',
          owner: ownerB,
          session: 'second',
        ),
        isTrue,
      );
      final saved = (await workouts.watchLiftNote(ownerA, _movement).first)!;
      expect(saved.body.value, _reminder);
      expect(saved.toString(), isNot(contains(_reminder)));
      expect(
        LiftNotesCompanion(body: Value(saved.body)).toString(),
        isNot(contains(_reminder)),
      );

      await workouts.finishSession(
        'first',
        at.add(const Duration(minutes: 30)),
      );
      expect(
        await _save(workouts, 'No edit after finish', change: 'too-late'),
        isFalse,
      );
      expect(
        (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
        _reminder,
      );
      for (final table in database.allTables.where(
        (table) => table != database.liftNotes,
      )) {
        final rows = await database
            .customSelect('SELECT * FROM "${table.actualTableName}"')
            .get();
        expect(
          rows.map((row) => row.data).toString(),
          isNot(contains(_reminder)),
        );
      }
    },
  );

  test(
    'a failed SQLite edit exposes no words and preserves the previous note',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final workouts = DriftWorkoutRepository(
        database,
        DriftDayRepository(database),
      );
      await workouts.startSession(
        newSession('first', DateTime(2026, 11, 12, 18)),
      );
      expect(await _save(workouts, _reminder), isTrue);
      await database.customStatement(
        'CREATE TRIGGER refuse_lift_note BEFORE INSERT ON lift_notes '
        "BEGIN SELECT RAISE(ABORT, 'test refused write'); END",
      );
      const refused = 'Synthetic private draft';
      await expectLater(
        _save(workouts, refused, change: 'second-attempt'),
        throwsA(
          isA<LiftNoteStoreFailure>().having(
            (error) => error.toString(),
            'message',
            isNot(contains(refused)),
          ),
        ),
      );
      expect(
        (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
        _reminder,
      );
      await database.customStatement('DROP TRIGGER refuse_lift_note');
      expect(await _save(workouts, refused, change: 'second-attempt'), isTrue);
      expect(
        (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
        refused,
      );
      expect(await _save(workouts, ' ', change: 'clear'), isTrue);
      expect(await workouts.watchLiftNote(ownerA, _movement).first, isNull);
    },
  );
}
