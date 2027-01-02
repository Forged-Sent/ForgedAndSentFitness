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
  String? expected,
}) => workouts.saveLiftNote(
  owner,
  sessionId: session,
  exerciseId: '$session-squat',
  movementId: movement,
  changeId: eid(change),
  expectedChangeId: expected == null ? null : eid(expected),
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

// Another movement's save can make the database watch repeat an empty
// result while this lift's Add button is already on screen.
class _RepeatingEmptyNotes extends TestWorkoutRepository {
  _RepeatingEmptyNotes(super.days);

  final refresh = StreamController<void>.broadcast(sync: true);

  @override
  Stream<LiftNote?> watchLiftNoteRevision(
    String ownerId,
    String movementId,
  ) async* {
    yield null;
    yield* refresh.stream.map<LiftNote?>((_) => null);
  }
}

class _RefusingNotes extends TestWorkoutRepository {
  _RefusingNotes(super.days);

  bool refuse = true;
  bool unexpectedFailure = false;
  Completer<void>? saveGate;
  bool startedSaving = false;

  @override
  Future<bool> saveLiftNote(
    String ownerId, {
    required String sessionId,
    required String exerciseId,
    required String movementId,
    required String changeId,
    required String? expectedChangeId,
    required String text,
  }) async {
    startedSaving = true;
    await saveGate?.future;
    if (unexpectedFailure) throw StateError('private save details');
    if (refuse) throw const LiftNoteStoreFailure();
    return super.saveLiftNote(
      ownerId,
      sessionId: sessionId,
      exerciseId: exerciseId,
      movementId: movementId,
      changeId: changeId,
      expectedChangeId: expectedChangeId,
      text: text,
    );
  }
}

class _FailingOrderNotes extends TestWorkoutRepository {
  _FailingOrderNotes(super.days);

  bool failOrderReads = true;
  int orderReads = 0;

  @override
  Future<int?> readLiftNoteOrder(String ownerId, String sessionId) async {
    orderReads++;
    if (failOrderReads) throw const LiftNoteStoreFailure();
    return super.readLiftNoteOrder(ownerId, sessionId);
  }
}

/// Stores the note and then, while [loseReply] is set, reports a failure.
class _LostReplyNotes extends TestWorkoutRepository {
  _LostReplyNotes(super.days);

  bool loseReply = true;
  final changeIds = <String>[];
  final expectedChangeIds = <String?>[];

  @override
  Future<bool> saveLiftNote(
    String ownerId, {
    required String sessionId,
    required String exerciseId,
    required String movementId,
    required String changeId,
    required String? expectedChangeId,
    required String text,
  }) async {
    changeIds.add(changeId);
    expectedChangeIds.add(expectedChangeId);
    final saved = await super.saveLiftNote(
      ownerId,
      sessionId: sessionId,
      exerciseId: exerciseId,
      movementId: movementId,
      changeId: changeId,
      expectedChangeId: expectedChangeId,
      text: text,
    );
    if (saved && loseReply) {
      loseReply = false;
      throw const LiftNoteStoreFailure();
    }
    return saved;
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

Future<LocalStore> _openExistingNote(WidgetTester tester) async {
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
  return store;
}

LocalStore _failedNoteStore() {
  final days = TestDayRepository();
  final base = testStore(days: days);
  return LocalStore(
    ownerId: base.ownerId,
    days: days,
    journal: base.journal,
    settings: base.settings,
    workouts: _FailingOrderNotes(days),
    close: base.close,
  );
}

void main() {
  testWidgets(
    'a repeated empty note read keeps the visible Add button usable',
    (tester) async {
      final days = TestDayRepository();
      final workouts = _RepeatingEmptyNotes(days);
      addTearDown(workouts.refresh.close);
      final base = testStore(days: days);
      await pumpApp(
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
      final button = _noteButton(1);
      await showOnWorkoutPage(tester, button);
      expect(tester.widget<FsButton>(button).onPressed, isNotNull);
      expect(workouts.refresh.hasListener, isTrue);
      workouts.refresh.add(null);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(_field, findsOneWidget);
      expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
    },
  );

  for (final updated in ['', 'Updated reminder']) {
    testWidgets('retired note action cannot reopen stale words after a '
        '${updated.isEmpty ? 'clear' : 'replacement'} on the same row', (
      tester,
    ) async {
      final store = await _openExistingNote(tester);
      final stale = tester.widget<FsButton>(_noteButton(0)).onPressed!;
      expect(
        await tester.runAsync(
          () => _save(
            store.workouts,
            updated,
            owner: store.ownerId,
            change: 'changed',
            expected: 'note-one',
          ),
        ),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(_noteButton(0), findsOneWidget);
      stale();
      await tester.pumpAndSettle();
      expect(find.byKey(_fieldKey, skipOffstage: false), findsNothing);
      await _openEditor(tester, 0);
      expect(tester.widget<TextField>(_field).controller!.text, updated);
    });
  }

  for (final event in ['page removal', 'finish', 'discard']) {
    testWidgets('the note editor retires on $event without a stale save', (
      tester,
    ) async {
      final store = await _openExistingNote(tester);
      final nested = Navigator.of(tester.element(_noteButton(0)));
      await _openEditor(tester, 0);
      await tester.enterText(_field, 'Do not store this draft');
      await tester.pumpAndSettle();
      final save = tester.widget<FsButton>(find.byKey(_saveKey)).onPressed!;
      switch (event) {
        case 'page removal':
          nested.pop();
        case 'finish':
          await tester.runAsync(
            () => store.workouts.finishSession(
              'first',
              liftingEvening.add(const Duration(minutes: 20)),
            ),
          );
        case 'discard':
          await tester.runAsync(() async {
            expect(
              await store.workouts.discardSession(
                'first',
                seen: await store.workouts.seen(
                  store.ownerId,
                  LocalDate.of(liftingEvening),
                ),
              ),
              DiscardOutcome.discarded,
            );
          });
      }
      await tester.pumpAndSettle();
      save();
      await tester.pumpAndSettle();
      expect(find.byKey(_fieldKey, skipOffstage: false), findsNothing);
      final saved = await tester.runAsync(
        () => store.workouts.watchLiftNote(store.ownerId, _movement).first,
      );
      expect(saved?.body.value, _reminder);
    });
  }

  testWidgets('a retained note retry cannot reload a covered, newer, '
      'recovered or disposed row', (tester) async {
    final store = _failedNoteStore();
    final workouts = store.workouts as _FailingOrderNotes;
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    final retry = find.widgetWithText(FsButton, 'RETRY NOTE').first;
    await showOnWorkoutPage(tester, retry);
    final stale = tester.widget<FsButton>(retry).onPressed!;
    final reads = workouts.orderReads;
    final cover = _coverEditor(tester);
    await tester.pumpAndSettle();
    stale();
    await tester.pumpAndSettle();
    expect(workouts.orderReads, reads);
    await tester.tap(find.text('CLOSE COVER'));
    await tester.pumpAndSettle();
    await cover;
    await tapVisible(tester, retry);
    await tester.pumpAndSettle();
    expect(workouts.orderReads, reads + 1);
    stale();
    await tester.pumpAndSettle();
    expect(workouts.orderReads, reads + 1);
    workouts.failOrderReads = false;
    final second = tester.widget<FsButton>(retry).onPressed!;
    await tapVisible(tester, retry);
    await tester.pumpAndSettle();
    expect(_noteButton(0), findsOneWidget);
    second();
    await tester.pumpAndSettle();
    expect(workouts.orderReads, reads + 2);
    await systemBack(tester);
    expect(second, returnsNormally);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a retained note retry cannot reload a replacement store '
      'with the same owner and workout', (tester) async {
    final original = _failedNoteStore();
    final replacement = _failedNoteStore();
    final next = replacement.workouts as _FailingOrderNotes;
    await tester.runAsync(() async {
      for (final store in [original, replacement]) {
        await store.workouts.storeOtherWorkout(
          _otherSession('first', liftingEvening, store.ownerId),
        );
      }
    });
    await pumpApp(tester, store: original, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    final retry = find.widgetWithText(FsButton, 'RETRY NOTE').first;
    await showOnWorkoutPage(tester, retry);
    final retired = tester.widget<FsButton>(retry).onPressed!;
    await _replaceStore(tester, replacement);
    await showOnWorkoutPage(tester, retry);
    final reads = next.orderReads;
    expect(reads, greaterThan(0));
    next.failOrderReads = false;
    retired();
    await tester.pumpAndSettle();
    expect(next.orderReads, reads);
    await tapVisible(tester, retry);
    await tester.pumpAndSettle();
    expect(_noteButton(0), findsOneWidget);
  });

  testWidgets('an unexpected note save failure keeps an editable draft', (
    tester,
  ) async {
    final days = TestDayRepository();
    final workouts = _RefusingNotes(days)
      ..refuse = false
      ..unexpectedFailure = true;
    final base = testStore(days: days);
    await pumpApp(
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
    expect(tester.takeException(), isNull);
    expect(tester.widget<TextField>(_field).controller!.text, _reminder);
    expect(find.textContaining('Could not confirm the note'), findsOneWidget);
    expect(find.textContaining('private save details'), findsNothing);
    workouts.unexpectedFailure = false;
    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
  });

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
        expect(
          await _save(
            workouts,
            'stale',
            change: 'older-write',
            expected: 'note-one',
          ),
          isFalse,
        );
        expect(
          await _save(
            workouts,
            ' ',
            change: 'older-clear',
            expected: 'note-one',
          ),
          isFalse,
        );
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
        expect(
          await _save(workouts, 'stale', change: 'stale', expected: 'note-one'),
          isFalse,
        );
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          _reminder,
        );
        expect(
          await _save(workouts, ' ', change: 'clear', expected: 'note-one'),
          isFalse,
        );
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
        expect(
          await _save(workouts, 'stale', change: 'stale', expected: 'note-one'),
          isFalse,
        );
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          _reminder,
        );
      },
    );
  }
  for (final useSqlite in [false, true]) {
    test(
      'a cleared note keeps its revision and cannot be resurrected (sqlite: $useSqlite)',
      () async {
        final db = useSqlite ? AppDatabase(NativeDatabase.memory()) : null;
        if (db != null) addTearDown(db.close);
        final WorkoutRepository workouts = db == null
            ? TestWorkoutRepository(TestDayRepository())
            : DriftWorkoutRepository(db, DriftDayRepository(db));
        final at = DateTime(2026, 11, 12, 18);
        final laterAt = at.add(const Duration(days: 1));
        await workouts.startSession(newSession('first', at));
        await workouts.storeOtherWorkout(
          _otherSession('later', laterAt, ownerA),
        );
        Future<void> expectCleared() async {
          expect(await workouts.watchLiftNote(ownerA, _movement).first, isNull);
          final revision = (await workouts
              .watchLiftNoteRevision(ownerA, _movement)
              .first)!;
          expect(revision.ownerId, ownerA);
          expect(revision.movementId, _movement);
          expect(revision.sessionId, 'later');
          expect(
            revision.sessionStartedAtUtcMs,
            laterAt.millisecondsSinceEpoch,
          );
          expect(revision.changeId, eid('clear'));
          expect(revision.cleared, isTrue);
          expect(revision.body.value, isEmpty);
        }

        expect(await _save(workouts, _reminder, session: 'later'), isTrue);
        expect(
          await _save(
            workouts,
            ' ',
            session: 'later',
            change: 'clear',
            expected: 'note-one',
          ),
          isTrue,
        );
        await expectCleared();
        if (db != null) {
          final rows = await db.select(db.liftNotes).get();
          expect(rows, hasLength(1));
          expect(rows.single.body.value, isEmpty);
        }

        // The first save, replayed after the clear.
        expect(await _save(workouts, _reminder, session: 'later'), isFalse);
        // The older workout, whichever revision it says it saw.
        for (final seen in [null, 'note-one', 'clear']) {
          for (final text in ['stale', ' ']) {
            expect(
              await _save(
                workouts,
                text,
                change: 'older-write',
                expected: seen,
              ),
              isFalse,
            );
          }
        }
        // The clear itself, replayed while it is the current revision.
        expect(
          await _save(
            workouts,
            ' ',
            session: 'later',
            change: 'clear',
            expected: 'note-one',
          ),
          isTrue,
        );
        await expectCleared();
        expect(
          await workouts.watchLiftNoteRevision(ownerB, _movement).first,
          isNull,
        );

        // The same workout can add a note again, and no earlier write of its
        // own can then replace or clear it.
        expect(
          await _save(
            workouts,
            'Added again',
            session: 'later',
            change: 're-add',
            expected: 'clear',
          ),
          isTrue,
        );
        expect(await _save(workouts, _reminder, session: 'later'), isFalse);
        expect(
          await _save(
            workouts,
            ' ',
            session: 'later',
            change: 'clear',
            expected: 'note-one',
          ),
          isFalse,
        );
        final note = await workouts.watchLiftNote(ownerA, _movement).first;
        expect(note?.body.value, 'Added again');
        expect(note?.changeId, eid('re-add'));
      },
    );
    test(
      'a newer workout can write after a clear (sqlite: $useSqlite)',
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
        expect(await _save(workouts, _reminder), isTrue);
        expect(
          await _save(workouts, ' ', change: 'clear', expected: 'note-one'),
          isTrue,
        );

        // An empty edit leaves another workout's revision as it is.
        expect(
          await _save(
            workouts,
            ' ',
            session: 'later',
            change: 'empty-edit',
            expected: 'clear',
          ),
          isTrue,
        );
        final revision = await workouts
            .watchLiftNoteRevision(ownerA, _movement)
            .first;
        expect(revision?.sessionId, 'first');
        expect(revision?.changeId, eid('clear'));

        expect(
          await _save(
            workouts,
            'From the newer workout',
            session: 'later',
            change: 'newer-note',
            expected: 'clear',
          ),
          isTrue,
        );
        expect(
          await _save(
            workouts,
            'stale',
            change: 'older-write',
            expected: 'newer-note',
          ),
          isFalse,
        );
        final note = await workouts.watchLiftNote(ownerA, _movement).first;
        expect(note?.sessionId, 'later');
        expect(note?.body.value, 'From the newer workout');
      },
    );
    test(
      'only one of two edits of the same revision is kept (sqlite: $useSqlite)',
      () async {
        final db = useSqlite ? AppDatabase(NativeDatabase.memory()) : null;
        if (db != null) addTearDown(db.close);
        final WorkoutRepository workouts = db == null
            ? TestWorkoutRepository(TestDayRepository())
            : DriftWorkoutRepository(db, DriftDayRepository(db));
        await workouts.startSession(
          newSession('first', DateTime(2026, 11, 12, 18)),
        );
        expect(await _save(workouts, _reminder), isTrue);
        final results = await Future.wait([
          _save(workouts, 'Edit A', change: 'edit-a', expected: 'note-one'),
          _save(workouts, 'Edit B', change: 'edit-b', expected: 'note-one'),
        ]);
        expect(results.where((saved) => saved), hasLength(1));
        expect(
          (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
          results.first ? 'Edit A' : 'Edit B',
        );
      },
    );
  }

  for (final useSqlite in [false, true]) {
    for (final clear in [false, true]) {
      test(
        'a workout started after the clock went back can write, and an '
        'older open one cannot (sqlite: $useSqlite, clear: $clear)',
        () async {
          File? file;
          if (useSqlite) {
            final folder = await Directory.systemTemp.createTemp('fs-clock-');
            addTearDown(() => folder.delete(recursive: true));
            file = File('${folder.path}/store.sqlite');
          }
          AppDatabase? db;
          addTearDown(() async => db?.close());
          WorkoutRepository open() {
            if (file == null) return TestWorkoutRepository(TestDayRepository());
            final opened = AppDatabase(NativeDatabase(file));
            db = opened;
            return DriftWorkoutRepository(opened, DriftDayRepository(opened));
          }

          var workouts = open();
          // Just after midnight, so an hour back is another day, and the older
          // workout's start is after the new one's.
          final at = DateTime(2026, 11, 13, 0, 30);
          final back = DateTime(2026, 11, 12, 23, 30);
          await workouts.startSession(newSession('first', at));
          expect(await _save(workouts, _reminder), isTrue);
          var current = 'note-one';
          if (clear) {
            expect(
              await _save(workouts, ' ', change: 'clear', expected: current),
              isTrue,
            );
            current = 'clear';
          }
          expect(
            await workouts.discardSession(
              'first',
              seen: await workouts.seen(ownerA, LocalDate.of(at)),
            ),
            DiscardOutcome.discarded,
          );
          await workouts.storeOtherWorkout(
            _otherSession('older', DateTime(2026, 11, 13, 0, 10), ownerA),
          );
          await workouts.startSession(
            newSession(
              'second',
              back,
              seen: await workouts.seen(ownerA, LocalDate.of(back)),
            ),
          );

          if (useSqlite) {
            await db!.close();
            workouts = open();
          }
          final second = (await workouts.readSessionById('second'))!;
          expect(second.startedAtUtc, back.toUtc());
          final revision = (await workouts
              .watchLiftNoteRevision(ownerA, _movement)
              .first)!;
          expect(revision.sessionId, 'first');
          expect(
            await workouts.readLiftNoteOrder(ownerA, 'second'),
            greaterThan(revision.sessionStartedAtUtcMs),
          );
          expect(await workouts.readLiftNoteOrder(ownerB, 'second'), isNull);

          Future<void> expectOlderLocked() async {
            for (final text in ['stale', ' ']) {
              expect(
                await _save(
                  workouts,
                  text,
                  session: 'older',
                  change: 'older-write',
                  expected: current,
                ),
                isFalse,
              );
            }
          }

          await expectOlderLocked();
          expect(
            await _save(
              workouts,
              'After the clock change',
              session: 'second',
              change: 'second-note',
              expected: current,
            ),
            isTrue,
          );
          current = 'second-note';
          await expectOlderLocked();
          final lastText = clear ? ' ' : 'Edited again';
          expect(
            await _save(
              workouts,
              lastText,
              session: 'second',
              change: 'second-edit',
              expected: current,
            ),
            isTrue,
          );
          current = 'second-edit';
          await expectOlderLocked();
          // The first save, replayed.
          expect(await _save(workouts, _reminder, session: 'second'), isFalse);

          if (clear) {
            await workouts.finishSession(
              'second',
              back.add(const Duration(minutes: 20)),
            );
          } else {
            expect(
              await workouts.discardSession(
                'second',
                seen: await workouts.seen(ownerA, LocalDate.of(back)),
              ),
              DiscardOutcome.discarded,
            );
          }
          await expectOlderLocked();
          final last = (await workouts
              .watchLiftNoteRevision(ownerA, _movement)
              .first)!;
          expect(last.changeId, eid('second-edit'));
          expect(last.body.value, lastText.trim());
          if (useSqlite) {
            final settings = await db!.select(db!.appSettings).get();
            expect(
              settings.where(
                (row) => row.key.startsWith('workout_lift_note_order:'),
              ),
              isEmpty,
            );
          }
        },
      );
    }
  }

  for (final clear in [false, true]) {
    testWidgets('the note button is there after the clock went back, and an '
        'older open workout stays without it (clear: $clear)', (tester) async {
      final store = testStore();
      final ahead = liftingEvening.add(const Duration(hours: 1));
      final olderAt = liftingEvening.add(const Duration(days: 7));
      await tester.runAsync(() async {
        final workouts = store.workouts;
        await workouts.storeOtherWorkout(
          _otherSession('first', ahead, store.ownerId),
        );
        expect(await _save(workouts, _reminder, owner: store.ownerId), isTrue);
        if (clear) {
          expect(
            await _save(
              workouts,
              ' ',
              owner: store.ownerId,
              change: 'clear',
              expected: 'note-one',
            ),
            isTrue,
          );
        }
        expect(
          await workouts.discardSession(
            'first',
            seen: await workouts.seen(store.ownerId, LocalDate.of(ahead)),
          ),
          DiscardOutcome.discarded,
        );
        // Open already when today's workout starts, with a later start.
        await workouts.storeOtherWorkout(
          _otherSession('older', olderAt, store.ownerId),
        );
      });
      await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
      await openTodaysWorkout(tester);
      await startWorkout(tester);
      await showOnWorkoutPage(tester, _noteButton(0));
      expect(_noteButton(0), findsOneWidget);
      expect(find.text(_reminder), clear ? findsNothing : findsOneWidget);

      await _openEditor(tester, 0);
      expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
      await tester.enterText(_field, 'After the clock change');
      await tapVisible(tester, find.byKey(_saveKey));
      await tester.pumpAndSettle();
      expect(_field, findsNothing);
      final saved = (await tester.runAsync(
        () => store.workouts.watchLiftNote(store.ownerId, _movement).first,
      ))!;
      expect(saved.body.value, 'After the clock change');

      await showOnWorkoutPage(tester, _noteButton(0));
      expect(
        find.descendant(
          of: _noteButton(0),
          matching: find.text('EDIT NOTE FOR NEXT TIME'),
        ),
        findsOneWidget,
      );
      final router = GoRouter.of(tester.element(find.byType(WorkoutPage)));
      router.go('/train/workout/${LocalDate.of(olderAt).iso}?session=older');
      await tester.pumpAndSettle();
      final olderCard = find.byKey(
        const ValueKey<String>('fs-workout-row-exercise-older-squat'),
      );
      await showOnWorkoutPage(tester, olderCard);
      expect(olderCard, findsOneWidget);
      expect(_noteButton(0), findsNothing);
      expect(find.text('After the clock change'), findsNothing);
      final olderSaved = await tester.runAsync(
        () => store.workouts.saveLiftNote(
          store.ownerId,
          sessionId: 'older',
          exerciseId: 'older-squat',
          movementId: _movement,
          changeId: eid('older-write'),
          expectedChangeId: saved.changeId,
          text: 'stale',
        ),
      );
      expect(olderSaved, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('after a newer note is cleared, an existing draft cannot write '
      'and an old action cannot reopen the editor', (tester) async {
    final store = testStore();
    await tester.runAsync(
      () => store.workouts.storeOtherWorkout(
        _otherSession('first', liftingEvening, store.ownerId),
      ),
    );
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await showOnWorkoutPage(tester, _noteButton(0));
    expect(_noteButton(0), findsOneWidget);
    final staleOpen = tester.widget<FsButton>(_noteButton(0)).onPressed!;
    await _openEditor(tester, 0);
    await tester.enterText(_field, 'Stale draft');

    await tester.runAsync(() async {
      await store.workouts.storeOtherWorkout(
        _otherSession(
          'later',
          liftingEvening.add(const Duration(days: 7)),
          store.ownerId,
        ),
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
    await tester.pumpAndSettle();
    expect(_noteButton(0), findsNothing);

    await tester.runAsync(() async {
      expect(
        await _save(
          store.workouts,
          ' ',
          owner: store.ownerId,
          session: 'later',
          change: 'clear',
          expected: 'note-one',
        ),
        isTrue,
      );
    });
    await tester.pumpAndSettle();
    expect(_noteButton(0), findsNothing);
    expect(find.text(_reminder), findsNothing);

    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Could not confirm the note. Try again or reopen it to check for changes.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(_field).controller!.text, 'Stale draft');
    final revision = await tester.runAsync(
      () =>
          store.workouts.watchLiftNoteRevision(store.ownerId, _movement).first,
    );
    expect(revision?.sessionId, 'later');
    expect(revision?.changeId, eid('clear'));
    expect(revision?.cleared, isTrue);
    await tapVisible(tester, find.text('CANCEL'));
    await tester.pumpAndSettle();
    expect(_noteButton(0), findsNothing);
    staleOpen();
    await tester.pumpAndSettle();
    expect(find.byKey(_fieldKey, skipOffstage: false), findsNothing);
  });

  testWidgets('the current workout can clear its note and add one again', (
    tester,
  ) async {
    final app = await pumpApp(tester, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await startWorkout(tester);
    Finder label(String text) =>
        find.descendant(of: _noteButton(0), matching: find.text(text));

    await _openEditor(tester, 0);
    await tester.enterText(_field, _reminder);
    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    expect(label('EDIT NOTE FOR NEXT TIME'), findsOneWidget);

    await _openEditor(tester, 0);
    expect(tester.widget<TextField>(_field).controller!.text, _reminder);
    await tester.enterText(_field, '');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    expect(label('ADD A NOTE FOR NEXT TIME'), findsOneWidget);
    expect(
      await tester.runAsync(
        () => app.store.workouts.watchLiftNote(app.ownerId, _movement).first,
      ),
      isNull,
    );

    await _openEditor(tester, 0);
    expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
    await tester.enterText(_field, 'Added again');
    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    expect(label('EDIT NOTE FOR NEXT TIME'), findsOneWidget);
    expect(
      (await tester.runAsync(
        () => app.store.workouts.watchLiftNote(app.ownerId, _movement).first,
      ))?.body.value,
      'Added again',
    );
  });

  testWidgets('a newer workout shows no cleared note and can add its own', (
    tester,
  ) async {
    final store = testStore();
    final firstAt = liftingEvening.subtract(const Duration(days: 7));
    await tester.runAsync(() async {
      final workouts = store.workouts;
      await workouts.storeOtherWorkout(
        _otherSession('first', firstAt, store.ownerId),
      );
      expect(await _save(workouts, _reminder, owner: store.ownerId), isTrue);
      expect(
        await _save(
          workouts,
          ' ',
          owner: store.ownerId,
          change: 'clear',
          expected: 'note-one',
        ),
        isTrue,
      );
      await workouts.finishSession(
        'first',
        firstAt.add(const Duration(minutes: 20)),
      );
      await workouts.storeOtherWorkout(
        _otherSession('later', liftingEvening, store.ownerId),
      );
    });
    await pumpApp(tester, store: store, clock: TestClock(liftingEvening));
    await openTodaysWorkout(tester);
    await showOnWorkoutPage(tester, _noteButton(0));
    expect(find.text('NOTE FOR NEXT TIME'), findsNothing);
    expect(find.text(_reminder), findsNothing);
    await _openEditor(tester, 0);
    expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
    await tester.enterText(_field, 'From the newer workout');
    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    final note = await tester.runAsync(
      () => store.workouts.watchLiftNote(store.ownerId, _movement).first,
    );
    expect(note?.sessionId, 'later');
    expect(note?.body.value, 'From the newer workout');
  });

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
      expect(
        find.text(
          'Could not confirm the note. Try again or reopen it to check for changes.',
        ),
        findsOneWidget,
      );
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

  test('an idle SQLite reminder watch cancels without another write', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final workouts = DriftWorkoutRepository(db, DriftDayRepository(db));
    final ready = Completer<void>();
    final subscription = workouts
        .watchLiftNoteRevision(ownerA, _movement)
        .listen((note) {
          if (!ready.isCompleted) ready.complete();
        });
    await ready.future.timeout(const Duration(seconds: 8));
    // Let the watcher return to waiting for the next database update.
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel().timeout(const Duration(seconds: 3));
  });

  test(
    'a clear survives closing the store, stale edits and a replay',
    () async {
      final folder = await Directory.systemTemp.createTemp('fs-cleared-note-');
      addTearDown(() => folder.delete(recursive: true));
      final first = await openLocalStoreIn(folder, background: false);
      final owner = first.ownerId;
      final later = liftingEvening.add(const Duration(days: 7));
      try {
        await first.workouts.startSession(
          newSession('first', liftingEvening, owner: owner),
        );
        await first.workouts.storeOtherWorkout(
          _otherSession('later', later, owner),
        );
        expect(
          await _save(
            first.workouts,
            _reminder,
            owner: owner,
            session: 'later',
          ),
          isTrue,
        );
        expect(
          await _save(
            first.workouts,
            '',
            owner: owner,
            session: 'later',
            change: 'clear',
            expected: 'note-one',
          ),
          isTrue,
        );
      } finally {
        await first.close();
      }

      final second = await openLocalStoreIn(folder, background: false);
      addTearDown(second.close);
      expect(second.ownerId, owner);
      final workouts = second.workouts;
      expect(await workouts.watchLiftNote(owner, _movement).first, isNull);
      final revision = (await workouts
          .watchLiftNoteRevision(owner, _movement)
          .first)!;
      expect(revision.body.value, isEmpty);
      expect(revision.changeId, eid('clear'));
      expect(
        await _save(
          workouts,
          'older draft',
          owner: owner,
          change: 'older',
          expected: 'clear',
        ),
        isFalse,
      );
      expect(
        await _save(workouts, _reminder, owner: owner, session: 'later'),
        isFalse,
      );
      expect(await workouts.watchLiftNote(owner, _movement).first, isNull);
      expect(
        await _save(
          workouts,
          'New reminder',
          owner: owner,
          session: 'later',
          change: 'new',
          expected: 'clear',
        ),
        isTrue,
      );
      expect(
        (await workouts.watchLiftNote(owner, _movement).first)?.body.value,
        'New reminder',
      );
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
    expect(
      find.text(
        'Could not confirm the note. Try again or reopen it to check for changes.',
      ),
      findsOneWidget,
    );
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

  testWidgets(
    'each failed lift note load names its lift and retry restores it',
    (tester) async {
      final days = TestDayRepository();
      final workouts = _FailingOrderNotes(days);
      final base = testStore(days: days);
      final semantics = tester.ensureSemantics();
      try {
        await pumpApp(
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
        await showOnWorkoutPage(
          tester,
          find.text('The lift note could not be loaded.').first,
        );
        const name = 'Barbell Back Squat';
        const errorLabel = 'The lift note could not be loaded for $name.';
        const retryLabel = 'Retry note for $name';
        expect(find.bySemanticsLabel(errorLabel), findsOneWidget);
        await showOnWorkoutPage(tester, find.text('RETRY NOTE').first);
        expect(find.bySemanticsLabel(retryLabel), findsOneWidget);
        expect(find.text('The lift note could not be loaded.'), findsWidgets);
        expect(_noteButton(0), findsNothing);
        expect(tester.takeException(), isNull);

        workouts.failOrderReads = false;
        await tapVisible(tester, find.bySemanticsLabel(retryLabel));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(errorLabel), findsNothing);
        expect(find.bySemanticsLabel(retryLabel), findsNothing);
        expect(_noteButton(0), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('retrying a stored lift note whose reply was lost repeats the '
      'change and overwrites nothing', (tester) async {
    final days = TestDayRepository();
    final workouts = _LostReplyNotes(days);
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
    Future<LiftNote?> stored() => tester.runAsync<LiftNote?>(
      () => workouts.watchLiftNote(app.ownerId, _movement).first,
    );
    Future<void> submit(String text) async {
      await tester.enterText(_field, text);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(_saveKey));
      await tester.pumpAndSettle();
    }

    final failure = find.text(
      'Could not confirm the note. Try again or reopen it to check for changes.',
    );

    await _openEditor(tester, 0);
    await submit(_reminder);
    expect(failure, findsOneWidget);
    expect((await stored())?.body.value, _reminder);

    await tapVisible(tester, find.byKey(_saveKey));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    final first = workouts.changeIds.first;
    expect(workouts.changeIds, <String>[first, first]);
    expect(workouts.expectedChangeIds, <String?>[null, null]);
    expect((await stored())?.changeId, first);

    // A new editor: a stored save with a lost reply, then another draft.
    await _openEditor(tester, 0);
    workouts.loseReply = true;
    await submit('Second reminder');
    expect(failure, findsOneWidget);
    final second = workouts.changeIds.last;
    expect(second, isNot(first));
    await submit('Different draft');
    expect(failure, findsOneWidget);
    final different = workouts.changeIds.last;
    expect(different, isNot(second));
    expect(different, isNot(first));
    expect(workouts.expectedChangeIds.sublist(2), <String?>[first, first]);
    expect((await stored())?.body.value, 'Second reminder');
    expect((await stored())?.changeId, second);

    // A later change must survive a retry of the earlier draft.
    final session = (await app.savedSession(
      tester,
      LocalDate.of(liftingEvening),
    ))!;
    workouts.loseReply = false;
    final laterSaved = await tester.runAsync(
      () => workouts.saveLiftNote(
        app.ownerId,
        sessionId: session.id,
        exerciseId: session.exercises
            .firstWhere((exercise) => exercise.movementId == _movement)
            .id,
        movementId: _movement,
        changeId: eid('later-note'),
        expectedChangeId: second,
        text: 'Later reminder',
      ),
    );
    expect(laterSaved, isTrue);
    await tester.pumpAndSettle();
    await submit('Second reminder');
    expect(failure, findsOneWidget);
    expect(workouts.changeIds.last, second);
    expect(workouts.expectedChangeIds.last, first);
    expect((await stored())?.body.value, 'Later reminder');
    expect((await stored())?.changeId, eid('later-note'));

    // Whitespace alone must reuse the previous operation, including when
    // an intervening revision prevents the retry from succeeding.
    await submit('  Second reminder ');
    expect(failure, findsOneWidget);
    expect(workouts.changeIds.last, second);
    expect((await stored())?.changeId, eid('later-note'));

    await tapVisible(tester, find.text('CANCEL'));
    await tester.pumpAndSettle();
    await _openEditor(tester, 0);
    workouts.loseReply = true;
    await submit('Third reminder');
    expect(failure, findsOneWidget);
    final third = workouts.changeIds.last;
    await submit(' Third reminder ');
    expect(_field, findsNothing);
    expect(workouts.changeIds.last, third);
    expect((await stored())?.body.value, 'Third reminder');
    expect((await stored())?.changeId, third);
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
        await _save(
          workouts,
          'No edit after finish',
          change: 'too-late',
          expected: 'note-one',
        ),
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
        _save(
          workouts,
          refused,
          change: 'second-attempt',
          expected: 'note-one',
        ),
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
      expect(
        await _save(
          workouts,
          refused,
          change: 'second-attempt',
          expected: 'note-one',
        ),
        isTrue,
      );
      expect(
        (await workouts.watchLiftNote(ownerA, _movement).first)?.body.value,
        refused,
      );
      expect(
        await _save(workouts, ' ', change: 'clear', expected: 'second-attempt'),
        isTrue,
      );
      expect(await workouts.watchLiftNote(ownerA, _movement).first, isNull);
    },
  );
}
