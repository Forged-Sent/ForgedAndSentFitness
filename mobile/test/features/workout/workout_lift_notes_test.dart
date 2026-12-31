import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/data/drift_day_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/drift_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/domain/lift_note.dart';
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

class _RefusingNotes extends TestWorkoutRepository {
  _RefusingNotes(super.days);

  bool refuse = true;

  @override
  Future<bool> saveLiftNote(
    String ownerId, {
    required String sessionId,
    required String exerciseId,
    required String movementId,
    required String changeId,
    required String text,
  }) async {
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

void main() {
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
