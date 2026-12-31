import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/design/fs_section_head.dart';
import 'package:forged_and_sent/src/features/today/data/drift_personal_habits_repository.dart';
import 'package:forged_and_sent/src/features/today/data/personal_habits_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/personal_habit.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

import '../../support/fs_test_support.dart';

const _first = HabitSlot.first;
const _second = HabitSlot.second;
const _name = 'Read ten pages';
const _renamed = 'Read before breakfast';
const _replacement = 'Pack a lunch';
const _day = LocalDate(2026, 11, 10);
const _nextDay = LocalDate(2026, 11, 11);

Finder _key(String value) => find.byKey(ValueKey(value));

Finder get _nameField => find.descendant(
  of: _key('fs-habit-name'),
  matching: find.byType(TextField),
);

Future<void> _showAndTap(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 140, scrollable: todayScrollable);
  }
  await tapVisible(tester, target);
}

Future<void> _add(WidgetTester tester, HabitSlot slot, String name) async {
  await _showAndTap(tester, _key('fs-add-habit-${slot.name}'));
  await typeInto(tester, _nameField, name);
  await tapVisible(tester, _key('fs-save-habit'));
}

Future<FsBoxRow> _habit(WidgetTester tester, HabitSlot slot) async {
  final row = _key('fs-habit-box-${slot.name}');
  if (row.evaluate().isEmpty) {
    await tester.scrollUntilVisible(row, 140, scrollable: todayScrollable);
  }
  return tester.widget<FsBoxRow>(row);
}

(int, int) _ring(WidgetTester tester) {
  final ring = tester.widget<FsProgressRing>(find.byType(FsProgressRing));
  return (ring.done, ring.total);
}

(int, int) _programTally(WidgetTester tester) {
  final tally = tester.widget<FsTally>(find.byType(FsTally));
  return (tally.done, tally.total);
}

class _FailingHabits extends MemoryPersonalHabitsRepository {
  bool fail = true;

  @override
  Future<void> update(PersonalHabits Function(PersonalHabits) change) {
    if (fail) return Future<void>.error(const PersonalHabitStoreFailure());
    return super.update(change);
  }
}

void main() {
  testWidgets(
    'personal habits change only the ring and survive a SQLite reopen',
    (tester) async {
      final folder = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('fs-your-two-'),
      ))!;
      addTearDown(() => folder.delete(recursive: true));
      final clock = TestClock(DateTime(2026, 11, 10, 8));
      final first = (await tester.runAsync(
        () => openLocalStoreIn(folder, background: false),
      ))!;
      var closed = false;
      addTearDown(() async {
        if (!closed) await first.close();
      });
      await pumpApp(tester, store: first, clock: clock);
      final (baseDone, baseTotal) = _ring(tester);
      String? streak() =>
          tester.widget<FsHeroHeader>(find.byType(FsHeroHeader)).note;
      final oldStreak = streak();

      await _add(tester, _first, _name);
      expect((await _habit(tester, _first)).checked, isFalse);
      await _showAndTap(tester, _key('fs-habit-box-first'));
      expect((await _habit(tester, _first)).checked, isTrue);
      expect((await _habit(tester, _first)).points, isNull);
      await _add(tester, _second, 'Call home');
      expect((await _habit(tester, _second)).checked, isFalse);
      expect(_key('fs-add-habit-first'), findsNothing);
      expect(_key('fs-add-habit-second'), findsNothing);
      await scrollTodayToTop(tester);
      expect(_ring(tester), (baseDone + 1, baseTotal + 2));
      expect(_programTally(tester), (baseDone, baseTotal));
      expect(streak(), oldStreak);
      expect(find.text('Every box checked today.'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.runAsync(first.close);
      closed = true;

      final reopened = (await tester.runAsync(
        () => openLocalStoreIn(folder, background: false),
      ))!;
      addTearDown(reopened.close);
      await pumpApp(tester, store: reopened, clock: clock);
      expect(_ring(tester), (baseDone + 1, baseTotal + 2));
      expect((await _habit(tester, _first)).title, _name);
      expect((await _habit(tester, _first)).checked, isTrue);
      await _showAndTap(tester, _key('fs-edit-habit-first'));
      await typeInto(tester, _nameField, _renamed);
      await tapVisible(tester, _key('fs-save-habit'));
      expect((await _habit(tester, _first)).title, _renamed);
      expect((await _habit(tester, _first)).checked, isTrue);

      clock.time = DateTime(2026, 11, 11, 8);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect((await _habit(tester, _first)).checked, isFalse);
      await _showAndTap(tester, _key('fs-habit-box-first'));
      expect((await _habit(tester, _first)).checked, isTrue);
      await _showAndTap(tester, _key('fs-edit-habit-first'));
      await tapVisible(tester, _key('fs-remove-habit'));
      await tapVisible(tester, _key('fs-confirm-remove-habit'));
      await _add(tester, _first, _replacement);
      expect((await _habit(tester, _first)).title, _replacement);
      expect((await _habit(tester, _first)).checked, isFalse);
      expect((await _habit(tester, _second)).title, 'Call home');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('failed naming and checking keep the committed state for retry', (
    tester,
  ) async {
    final base = testStore();
    final habits = _FailingHabits();
    await pumpApp(
      tester,
      size: const Size(320, 568),
      textScale: 1.3,
      store: LocalStore(
        ownerId: base.ownerId,
        days: base.days,
        journal: base.journal,
        settings: base.settings,
        workouts: base.workouts,
        personalHabits: habits,
        close: base.close,
      ),
    );
    await _add(tester, _first, _name);
    expect(find.text('That did not save. Try again.'), findsOneWidget);
    final field = tester.widget<TextField>(_nameField);
    expect(field.controller?.text, _name);
    expect(field.enableIMEPersonalizedLearning, isFalse);
    habits.fail = false;
    await tapVisible(tester, _key('fs-save-habit'));
    expect((await _habit(tester, _first)).title, _name);

    habits.fail = true;
    await _showAndTap(tester, _key('fs-habit-box-first'));
    expect((await _habit(tester, _first)).checked, isFalse);
    expect(find.text('That did not save. Try again.'), findsOneWidget);
    habits.fail = false;
    await _showAndTap(tester, _key('fs-habit-box-first'));
    expect((await _habit(tester, _first)).checked, isTrue);
    expect(find.text('That did not save. Try again.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a narrow habit editor and checked row work at double text size',
    (tester) async {
      await pumpApp(tester, size: const Size(320, 568), textScale: 2);
      const longName =
          'Read ten pages and write one thing to remember tomorrow';
      await _showAndTap(tester, _key('fs-add-habit-first'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 210);
      await tester.pumpAndSettle();
      await typeInto(tester, _nameField, longName);
      expect(tester.widget<TextField>(_nameField).controller?.text, longName);
      expect(tester.takeException(), isNull);
      await tapVisible(tester, _key('fs-save-habit'));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await _showAndTap(tester, _key('fs-habit-box-first'));
      expect((await _habit(tester, _first)).checked, isTrue);
      expect(
        paragraphOf(tester, find.text(longName)).didExceedMaxLines,
        isFalse,
      );
      expect(
        tester.getSemantics(_key('fs-habit-box-first')),
        isSemantics(
          label: '$longName. Done today',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasCheckedState: true,
          isChecked: true,
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'settings have owner isolation and no habit enters program or outbox rows',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final a = DriftPersonalHabitsRepository(db, 'local-a');
      final b = DriftPersonalHabitsRepository(db, 'local-b');
      await a.saveName(_first, expectedId: null, newId: 'habit-a', name: _name);
      await b.saveName(_first, expectedId: null, newId: 'habit-b', name: _name);
      await a.setChecked(_first, 'habit-a', _day, checked: true);
      await a.setChecked(_first, 'habit-a', _day, checked: true);
      await a.saveName(_first, expectedId: null, newId: 'habit-a', name: _name);
      final first = (await a.watch().first)[_first]!;
      expect(first.checkedOn(_day), isTrue);
      expect(first.checkedOn(_nextDay), isFalse);
      expect(first.toString(), isNot(contains(_name)));
      expect((await b.watch().first)[_first]?.checkedOn(_day), isFalse);
      await expectLater(
        b.setChecked(_first, 'habit-a', _day, checked: true),
        throwsA(isA<PersonalHabitStoreFailure>()),
      );
      await a.remove(_first, 'habit-a');
      await a.saveName(_first, expectedId: null, newId: 'new-a', name: _name);
      await expectLater(
        a.setChecked(_first, 'habit-a', _day, checked: true),
        throwsA(isA<PersonalHabitStoreFailure>()),
      );
      expect((await a.watch().first)[_first]?.checkedDays, isEmpty);
      expect(await db.select(db.completionEvents).get(), isEmpty);
      expect(await db.select(db.dayStates).get(), isEmpty);
      expect(await db.select(db.workoutSessions).get(), isEmpty);
      expect(await db.select(db.workoutPlans).get(), isEmpty);
      final settings = await db.select(db.appSettings).get();
      expect(
        settings.map((row) => row.key),
        unorderedEquals([
          'today.personal_habits:local-a',
          'today.personal_habits:local-b',
        ]),
      );
    },
  );

  test(
    'a refused SQLite write redacts the draft and preserves stored data',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final habits = DriftPersonalHabitsRepository(db, 'local-a');
      await habits.saveName(
        _first,
        expectedId: null,
        newId: 'old',
        name: _name,
      );
      await db.customStatement(
        'CREATE TRIGGER refuse_habit BEFORE INSERT ON app_settings '
        "BEGIN SELECT RAISE(ABORT, 'test refused write'); END",
      );
      final log = <String>[];
      await runZoned(
        () => expectLater(
          habits.saveName(
            _first,
            expectedId: 'old',
            newId: 'old',
            name: _renamed,
          ),
          throwsA(
            isA<PersonalHabitStoreFailure>().having(
              (error) => error.toString(),
              'message',
              isNot(contains(_renamed)),
            ),
          ),
        ),
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => log.add(line),
        ),
      );
      expect(log.join(), isNot(contains(_renamed)));
      expect((await habits.watch().first)[_first]?.name, _name);
      await db.customStatement('DROP TRIGGER refuse_habit');
      await habits.saveName(
        _first,
        expectedId: 'old',
        newId: 'old',
        name: _renamed,
      );
      expect((await habits.watch().first)[_first]?.name, _renamed);
    },
  );
}
