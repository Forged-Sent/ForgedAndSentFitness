import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/design/fs_section_head.dart';
import 'package:forged_and_sent/src/features/today/data/drift_personal_habits_repository.dart';
import 'package:forged_and_sent/src/features/today/data/personal_habits_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/personal_habit.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/personal_habits_model.dart';
import 'package:forged_and_sent/src/features/today/presentation/creed_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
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
  await _show(tester, target);
  await tapVisible(tester, target);
}

Future<void> _show(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 140, scrollable: todayScrollable);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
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

FsProgressRing _ringWidget(WidgetTester tester) =>
    tester.widget<FsProgressRing>(find.byType(FsProgressRing));

(int, int) _ring(WidgetTester tester) =>
    (_ringWidget(tester).done, _ringWidget(tester).total);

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

class _ReloadingHabits extends MemoryPersonalHabitsRepository {
  Completer<void>? opening;

  @override
  Stream<PersonalHabits> watch() =>
      opening?.future.asStream().asyncExpand((_) => super.watch()) ??
      super.watch();
}

LocalStore _storeWith(PersonalHabitsRepository habits, {String? owner}) {
  final base = testStore();
  return LocalStore(
    ownerId: owner ?? base.ownerId,
    days: base.days,
    journal: base.journal,
    settings: base.settings,
    workouts: base.workouts,
    personalHabits: habits,
    close: base.close,
  );
}

class _SlowHabits extends MemoryPersonalHabitsRepository {
  Completer<void>? pending;
  int writes = 0;
  @override
  Future<void> update(PersonalHabits Function(PersonalHabits) change) async {
    writes++;
    await pending?.future;
    return super.update(change);
  }
}

class _SlowFailureHabits extends MemoryPersonalHabitsRepository {
  Completer<void>? pending;
  @override
  Future<void> update(PersonalHabits Function(PersonalHabits) change) async {
    if (pending case final wait?) {
      await wait.future;
      throw const PersonalHabitStoreFailure();
    }
    return super.update(change);
  }
}

class _HeldNewDay extends TestDayRepository {
  final ready = Completer<void>();
  @override
  Stream<DayRecord> watchDay(String ownerId, LocalDate day) async* {
    if (day == _nextDay) await ready.future;
    yield* super.watchDay(ownerId, day);
  }
}

void main() {
  testWidgets(
    'creed and private habits count together only for their owner and day',
    (tester) async {
      final habits = MemoryPersonalHabitsRepository();
      final store = _storeWith(habits);
      await store.settings.setCreed('A private mission.');
      final clock = TestClock(DateTime(2026, 11, 10, 8));
      final app = await pumpApp(tester, store: store, clock: clock);
      await _add(tester, _first, _name);
      await _showAndTap(tester, _key('fs-habit-box-first'));
      await scrollTodayToTop(tester);
      expect(_ring(tester), (1, 8));
      await showBox(tester, 't_motto');
      await tapVisible(tester, box('t_motto'));
      expect(find.text('“A private mission.”'), findsOneWidget);
      await tapVisible(tester, _key('fs-creed-complete'));
      await scrollTodayToTop(tester);
      expect(_ring(tester), (2, 8));
      expect((await app.savedDay(tester, _day)).isDone(DayItems.creed), isTrue);
      await showBox(tester, 't_motto');
      final oldCreed = tester.widget<FsBoxRow>(box('t_motto')).onTap!;
      await _show(tester, _key('fs-habit-box-first'));
      final oldHabit = tester
          .widget<FsBoxRow>(_key('fs-habit-box-first'))
          .onTap!;
      clock.time = DateTime(2026, 11, 11, 8);
      await tester.pump(const Duration(hours: 24));
      await tester.pumpAndSettle();
      oldHabit();
      oldCreed();
      await tester.pumpAndSettle();
      expect(find.byType(CreedPage), findsNothing);
      await scrollTodayToTop(tester);
      expect(_ring(tester), (0, 8));
      expect(
        (await app.savedDay(tester, _nextDay)).isDone(DayItems.creed),
        isFalse,
      );
      final nextHabits = MemoryPersonalHabitsRepository();
      final replacement = _storeWith(nextHabits, owner: 'other');
      await pumpApp(tester, store: replacement, clock: clock);
      oldHabit();
      oldCreed();
      await tester.pumpAndSettle();
      expect(find.byType(CreedPage), findsNothing);
      expect(find.text(_name), findsNothing);
      expect(
        await tester.runAsync(() => replacement.settings.watchCreed().first),
        isNull,
      );
      expect((await tester.runAsync(() => nextHabits.watch().first))!.count, 0);
      expect(_ring(tester), (0, 7));
    },
  );

  for (final background in [false, true]) {
    test(
      'native store erases renamed and removed settings, background $background',
      () async {
        final folder = await Directory.systemTemp.createTemp('habit-privacy-');
        addTearDown(() => folder.delete(recursive: true));
        const oldName = 'PrivateFictionalRow97491';
        const newName = 'OtherExample734';
        final store = await openLocalStoreIn(folder, background: background);
        final habits = store.personalHabits!;
        bool contains(String marker) => folder
            .listSync(recursive: true)
            .whereType<File>()
            .any((f) => latin1.decode(f.readAsBytesSync()).contains(marker));
        try {
          await habits.saveName(
            HabitSlot.first,
            expectedId: null,
            newId: 'a',
            name: oldName,
          );
          expect(contains(oldName), isTrue);
          await habits.saveName(
            HabitSlot.first,
            expectedId: 'a',
            newId: 'a',
            name: newName,
          );
          expect(contains(oldName), isFalse);
          expect(contains(newName), isTrue);
          await habits.remove(HabitSlot.first, 'a');
          expect(contains(newName), isFalse);
          expect(contains(oldName), isFalse);
        } finally {
          await store.close();
        }
        expect(contains(newName), isFalse);
        expect(contains(oldName), isFalse);
      },
    );
  }

  testWidgets('keyboard Done validates and saves once while pending', (
    tester,
  ) async {
    final habits = _SlowHabits();
    await pumpApp(tester, store: _storeWith(habits));
    await _showAndTap(tester, _key('fs-add-habit-first'));
    await tester.tap(_nameField);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Enter a habit name.'), findsOneWidget);
    expect(habits.writes, 0);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: _nameField,
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
    await typeInto(tester, _nameField, _name);
    expect(find.text('Enter a habit name.'), findsNothing);
    habits.pending = Completer<void>();
    final submit = tester.widget<TextField>(_nameField).onSubmitted!;
    submit(_name);
    submit(_name);
    await tester.pump();
    expect(habits.writes, 1);
    expect(_nameField, findsOneWidget);
    habits.pending!.complete();
    await tester.pumpAndSettle();
    expect(_nameField, findsNothing);
    expect(
      (await tester.runAsync(() => habits.watch().first))![_first]?.name,
      _name,
    );
    await _showAndTap(tester, _key('fs-edit-habit-first'));
    await typeInto(tester, _nameField, _renamed);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      (await tester.runAsync(() => habits.watch().first))![_first]?.name,
      _renamed,
    );
  });

  testWidgets('keyboard save failure can be retried', (tester) async {
    final habits = _FailingHabits();
    await pumpApp(
      tester,
      store: _storeWith(habits),
      size: const Size(320, 568),
    );
    await _showAndTap(tester, _key('fs-add-habit-first'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 210);
    await typeInto(tester, _nameField, _name);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('That did not save. Try again.'), findsOneWidget);
    expect(
      (await tester.runAsync(() => habits.watch().first))![_first],
      isNull,
    );
    habits.fail = false;
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      (await tester.runAsync(() => habits.watch().first))![_first]?.name,
      _name,
    );
  });

  for (final remove in [false, true]) {
    testWidgets(
      'a private habit dialog expires before a different store can use it (remove: $remove)',
      (tester) async {
        final first = MemoryPersonalHabitsRepository();
        final second = MemoryPersonalHabitsRepository();
        for (final repository in [first, second]) {
          await repository.saveName(
            _first,
            expectedId: null,
            newId: 'same',
            name: identical(repository, first) ? _name : _replacement,
          );
        }
        await pumpApp(tester, store: _storeWith(first));
        final edit = _key('fs-edit-habit-first');
        await _show(tester, edit);
        final retainedEdit = tester.widget<FsButton>(edit).onPressed!;
        final retainedCheck = (await _habit(tester, _first)).onTap!;
        await tapVisible(tester, edit);
        await typeInto(tester, _nameField, _renamed);
        final retainedTextChange = tester
            .widget<TextField>(_nameField)
            .onChanged!;
        if (remove) await tapVisible(tester, _key('fs-remove-habit'));
        final old = tester
            .widget<FsButton>(
              _key(remove ? 'fs-confirm-remove-habit' : 'fs-save-habit'),
            )
            .onPressed!;
        await pumpApp(tester, store: _storeWith(second));
        expect(_nameField, findsNothing);
        expect(_key('fs-confirm-remove-habit'), findsNothing);
        expect(find.text(_renamed), findsNothing);
        old();
        retainedTextChange(_name);
        retainedCheck();
        retainedEdit();
        await tester.pumpAndSettle();
        expect(_nameField, findsNothing);
        expect(tester.takeException(), isNull);
        final a = (await tester.runAsync(() => first.watch().first))![_first]!;
        final b = (await tester.runAsync(() => second.watch().first))![_first]!;
        expect(a.name, _name);
        expect(a.checkedDays, isEmpty);
        expect(b.name, _replacement);
        expect(b.checkedDays, isEmpty);
        await _showAndTap(tester, edit);
        expect(
          tester.widget<TextField>(_nameField).controller!.text,
          _replacement,
        );
      },
    );
  }

  testWidgets(
    'a hidden habit dialog is removed without dismissing the one above',
    (tester) async {
      final old = MemoryPersonalHabitsRepository();
      final next = MemoryPersonalHabitsRepository();
      await pumpApp(tester, store: _storeWith(old));
      await _showAndTap(tester, _key('fs-add-habit-first'));
      await typeInto(tester, _nameField, _renamed);
      final submit = tester.widget<TextField>(_nameField).onSubmitted!;
      final field = tester.element(_nameField);
      final stale = ModalRoute.of(field)!;
      final navigator = Navigator.of(field, rootNavigator: true);
      final overlay = showDialog<void>(
        context: field,
        builder: (_) => const AlertDialog(title: Text('Another question')),
      );
      await tester.pumpAndSettle();
      submit(_renamed);
      await tester.pumpAndSettle();
      expect((await tester.runAsync(() => old.watch().first))![_first], isNull);
      await pumpApp(tester, store: _storeWith(next, owner: 'new'));
      expect(find.text('Another question'), findsOneWidget);
      expect(stale.isActive, isFalse);
      expect(find.text(_renamed, skipOffstage: false), findsNothing);
      navigator.pop();
      await tester.pumpAndSettle();
      await overlay;
      expect(_nameField, findsNothing);
      expect((await tester.runAsync(() => old.watch().first))![_first], isNull);
    },
  );

  testWidgets('a late habit save cannot close the next private editor', (
    tester,
  ) async {
    final first = _SlowHabits();
    final second = MemoryPersonalHabitsRepository();
    await pumpApp(tester, store: _storeWith(first));
    first.pending = Completer<void>();
    await _add(tester, _first, _name);
    expect(_nameField, findsOneWidget);
    await pumpApp(tester, store: _storeWith(second, owner: 'another'));
    expect(_nameField, findsNothing);
    await _showAndTap(tester, _key('fs-add-habit-first'));
    await typeInto(tester, _nameField, _replacement);
    first.pending!.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_nameField).controller!.text, _replacement);
    expect(
      (await tester.runAsync(() => second.watch().first))![_first],
      isNull,
    );
    await tapVisible(tester, _key('fs-save-habit'));
    expect(
      (await tester.runAsync(() => second.watch().first))![_first]?.name,
      _replacement,
    );
  });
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
    final habits = _FailingHabits();
    await pumpApp(
      tester,
      size: const Size(320, 568),
      textScale: 1.3,
      store: _storeWith(habits),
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
    'a tap across midnight asks for a fresh tap and changes neither day',
    (tester) async {
      final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
      final habits = MemoryPersonalHabitsRepository();
      await pumpApp(tester, clock: clock, store: _storeWith(habits));
      await _add(tester, _first, _name);
      final box = _key('fs-habit-box-first');
      await _show(tester, box);
      clock.time = DateTime(2026, 11, 11);
      await tester.tap(box);
      await tester.pumpAndSettle();
      const message = 'The day changed. Tap the habit again.';
      final notice = find.text(message);
      expect(
        tester.getSemantics(notice),
        isSemantics(label: message, isLiveRegion: true),
      );
      final refused = await tester.runAsync(() => habits.watch().first);
      expect(refused![_first]!.checkedOn(_day), isFalse);
      expect(refused[_first]!.checkedOn(_nextDay), isFalse);
      expect((await _habit(tester, _first)).checked, isFalse);

      await _showAndTap(tester, box);
      final retried = await tester.runAsync(() => habits.watch().first);
      expect(retried![_first]!.checkedOn(_day), isFalse);
      expect(retried[_first]!.checkedOn(_nextDay), isTrue);
      expect(notice, findsNothing);
      expect((await _habit(tester, _first)).checked, isTrue);
    },
  );

  testWidgets(
    'rollover notice survives a held day and stale tap cannot change it',
    (tester) async {
      final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
      final habits = MemoryPersonalHabitsRepository();
      final days = _HeldNewDay();
      final base = testStore(days: days);
      final store = LocalStore(
        ownerId: base.ownerId,
        days: base.days,
        journal: base.journal,
        settings: base.settings,
        workouts: base.workouts,
        personalHabits: habits,
        close: base.close,
      );
      await pumpApp(tester, clock: clock, store: store);
      await _add(tester, _first, _name);
      final box = _key('fs-habit-box-first');
      await _show(tester, box);
      final oldTap = tester.widget<FsBoxRow>(box).onTap!;
      clock.time = DateTime(2026, 11, 11);
      await tester.tap(box);
      await tester.pump();
      await tester.pump();
      expect(find.text('Loading today…'), findsOneWidget);
      expect(box, findsNothing);
      oldTap();
      await tester.pump();
      days.ready.complete();
      await tester.pumpAndSettle();
      await _show(tester, box);
      expect(
        find.text('The day changed. Tap the habit again.'),
        findsOneWidget,
      );
      oldTap();
      await tester.pumpAndSettle();
      expect(
        (await tester.runAsync(
          () => habits.watch().first,
        ))![_first]!.checkedOn(_nextDay),
        isFalse,
      );
      await _showAndTap(tester, box);
      expect(
        (await tester.runAsync(
          () => habits.watch().first,
        ))![_first]!.checkedOn(_nextDay),
        isTrue,
      );
      expect(find.text('The day changed. Tap the habit again.'), findsNothing);
    },
  );

  testWidgets('rollover notice does not follow a replacement owner', (
    tester,
  ) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final habits = MemoryPersonalHabitsRepository();
    final days = _HeldNewDay();
    final base = testStore(days: days);
    final store = LocalStore(
      ownerId: base.ownerId,
      days: base.days,
      journal: base.journal,
      settings: base.settings,
      workouts: base.workouts,
      personalHabits: habits,
      close: base.close,
    );
    await pumpApp(tester, clock: clock, store: store);
    await _add(tester, _first, _name);
    await _show(tester, _key('fs-habit-box-first'));
    clock.time = DateTime(2026, 11, 11);
    await tester.tap(_key('fs-habit-box-first'));
    await tester.pump();
    await pumpApp(
      tester,
      clock: clock,
      store: _storeWith(MemoryPersonalHabitsRepository(), owner: 'other'),
    );
    await _show(tester, _key('fs-add-habit-first'));
    expect(find.text('The day changed. Tap the habit again.'), findsNothing);
    days.ready.complete();
  });

  testWidgets('pending failed check remains visible after day load', (
    tester,
  ) async {
    final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
    final habits = _SlowFailureHabits();
    final days = _HeldNewDay();
    final base = testStore(days: days);
    final store = LocalStore(
      ownerId: base.ownerId,
      days: base.days,
      journal: base.journal,
      settings: base.settings,
      workouts: base.workouts,
      personalHabits: habits,
      close: base.close,
    );
    await pumpApp(tester, clock: clock, store: store);
    await _add(tester, _first, _name);
    await _show(tester, _key('fs-habit-box-first'));
    habits.pending = Completer<void>();
    await tester.tap(_key('fs-habit-box-first'));
    await tester.pump();
    clock.time = DateTime(2026, 11, 11);
    await tester.pump(const Duration(minutes: 1));
    habits.pending!.complete();
    await tester.pump();
    days.ready.complete();
    await tester.pumpAndSettle();
    await _show(tester, _key('fs-habit-box-first'));
    expect(find.text('The previous day’s habit did not save.'), findsOneWidget);
    await scrollTodayToTop(tester);
    await _show(tester, _key('fs-habit-box-first'));
    expect(find.text('The previous day’s habit did not save.'), findsOneWidget);
    habits.pending = null;
    await _showAndTap(tester, _key('fs-habit-box-first'));
    expect(find.text('The previous day’s habit did not save.'), findsNothing);
  });

  testWidgets(
    'failure after midnight before refresh survives held day and stays private',
    (tester) async {
      final clock = TestClock(DateTime(2026, 11, 10, 23, 59));
      final habits = _SlowFailureHabits();
      final days = _HeldNewDay();
      final base = testStore(days: days);
      final store = LocalStore(
        ownerId: base.ownerId,
        days: base.days,
        journal: base.journal,
        settings: base.settings,
        workouts: base.workouts,
        personalHabits: habits,
        close: base.close,
      );
      await pumpApp(tester, clock: clock, store: store);
      await _add(tester, _first, _name);
      await _show(tester, _key('fs-habit-box-first'));
      habits.pending = Completer<void>();
      await tester.tap(_key('fs-habit-box-first'));
      await tester.pump();
      clock.time = DateTime(2026, 11, 11);
      habits.pending!.complete();
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Loading today…'), findsOneWidget);
      days.ready.complete();
      await tester.pumpAndSettle();
      await _show(tester, _key('fs-habit-box-first'));
      expect(
        find.text('The previous day’s habit did not save.'),
        findsOneWidget,
      );
      expect(
        (await tester.runAsync(
          () => habits.watch().first,
        ))![_first]!.checkedDays,
        isEmpty,
      );
      await pumpApp(
        tester,
        clock: clock,
        store: _storeWith(MemoryPersonalHabitsRepository(), owner: 'other'),
      );
      await _show(tester, _key('fs-add-habit-first'));
      expect(find.text('The previous day’s habit did not save.'), findsNothing);
      expect(find.text(_name), findsNothing);
    },
  );

  testWidgets('pasted line breaks become spaces in habit name', (tester) async {
    final habits = MemoryPersonalHabitsRepository();
    await pumpApp(tester, store: _storeWith(habits));
    await _add(
      tester,
      _first,
      'Read\r\nten\npages\u000bwith\u000cnotes\u0085and\u2028more\u2029today',
    );
    expect(
      (await tester.runAsync(() => habits.watch().first))![_first]!.name,
      'Read ten pages with notes and more today',
    );
  });

  testWidgets('a failed check clears after editing, removal or a new day', (
    tester,
  ) async {
    final clock = TestClock(DateTime(2026, 11, 10, 8));
    final habits = _FailingHabits()..fail = false;
    await pumpApp(tester, clock: clock, store: _storeWith(habits));
    await _add(tester, _first, _name);
    final banner = find.text('That did not save. Try again.');
    Future<void> failCheck() async {
      habits.fail = true;
      await _showAndTap(tester, _key('fs-habit-box-first'));
      expect(banner, findsOneWidget);
      habits.fail = false;
    }

    await failCheck();
    await _showAndTap(tester, _key('fs-edit-habit-first'));
    await typeInto(tester, _nameField, _renamed);
    await tapVisible(tester, _key('fs-save-habit'));
    expect(banner, findsNothing);

    await failCheck();
    clock.time = DateTime(2026, 11, 11, 8);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(banner, findsNothing);

    await failCheck();
    await _showAndTap(tester, _key('fs-edit-habit-first'));
    await tapVisible(tester, _key('fs-remove-habit'));
    await tapVisible(tester, _key('fs-confirm-remove-habit'));
    expect(_key('fs-add-habit-first'), findsOneWidget);
    expect(banner, findsNothing);
    await _add(tester, _first, _replacement);
    expect((await _habit(tester, _first)).checked, isFalse);
    expect(banner, findsNothing);
  });

  testWidgets(
    'the ring retains same-owner counts on reload and labels read failures',
    (tester) async {
      final habits = _ReloadingHabits();
      final clock = TestClock(DateTime(2026, 11, 10, 8));
      await pumpApp(tester, clock: clock, store: _storeWith(habits));
      final program = _ring(tester);
      await _add(tester, _first, _name);
      await _showAndTap(tester, _key('fs-habit-box-first'));
      await scrollTodayToTop(tester);
      final withHabit = (program.$1 + 1, program.$2 + 1);
      expect(_ring(tester), withHabit);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(TodayPage)),
      );
      final provider = personalHabitsProvider(
        container.read(personalHabitsModelProvider),
      );
      final brokenRead = habits.opening = Completer<void>();
      container.invalidate(provider);
      await tester.pumpAndSettle();
      expect(_ring(tester), withHabit);
      brokenRead.completeError(const PersonalHabitsUnreadable());
      await tester.pumpAndSettle();
      expect(_ring(tester), program);
      expect(_ringWidget(tester).caption, 'Program');
      expect(_ringWidget(tester).semanticLabel, contains('Habits unavailable'));
      final retry = find.text('TRY AGAIN');
      await _show(tester, retry);
      expect(find.text('Your saved habits could not be read.'), findsOneWidget);

      final temporary = habits.opening = Completer<void>();
      await tapVisible(tester, retry);
      temporary.completeError(const PersonalHabitStoreFailure());
      await tester.pumpAndSettle();
      await _show(tester, retry);
      expect(find.text('Your habits could not be loaded.'), findsOneWidget);
      expect(find.text('Your saved habits could not be read.'), findsNothing);
      habits.opening = null;
      await tapVisible(tester, retry);
      await scrollTodayToTop(tester);
      expect(_ring(tester), withHabit);
      expect(_ringWidget(tester).caption, 'Boxes');

      // A different owner has no previous private totals while its file loads.
      final second = _ReloadingHabits()..opening = Completer<void>();
      await pumpApp(
        tester,
        clock: clock,
        store: _storeWith(second, owner: 'other'),
      );
      expect(_ring(tester), program);
      second.opening!.complete();
      await tester.pumpAndSettle();
      expect(_ring(tester), program);
    },
  );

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

  test(
    'unknown or corrupt data keeps its bytes and leaves the other owner usable',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final unreadable = DriftPersonalHabitsRepository(db, 'local-a');
      final other = DriftPersonalHabitsRepository(db, 'local-b');
      await other.saveName(
        _first,
        expectedId: null,
        newId: 'other',
        name: _name,
      );
      const key = 'today.personal_habits:local-a';
      Future<String> bytes() async =>
          (await db
                  .customSelect(
                    "SELECT hex(value) AS bytes FROM app_settings WHERE key = 'today.personal_habits:local-a'",
                  )
                  .getSingle())
              .read<String>('bytes');

      final error = throwsA(
        isA<PersonalHabitsUnreadable>().having(
          (failure) => failure.toString(),
          'message',
          isNot(contains('private sentinel')),
        ),
      );
      for (final json in <String>[
        '{"first":"private sentinel"',
        '{"version":2,"slots":["private sentinel"]}',
        '{"first":null}',
        '{"first":null,"first":{"id":"old","name":"private sentinel","days":[]}}',
        '{"first":{"id":"old","name":"private sentinel","days":[],"newField":true}}',
        '{"first":{"id":"old","name":"private sentinel","days":["2026-02-31"]}}',
      ]) {
        await db.customStatement(
          'INSERT INTO app_settings (key, value) VALUES (?, ?) '
          'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
          [key, json],
        );
        final original = await bytes();
        await expectLater(unreadable.watch().first, error);
        await expectLater(
          unreadable.saveName(
            _first,
            expectedId: null,
            newId: 'new',
            name: _replacement,
          ),
          error,
        );
        await expectLater(unreadable.remove(_first, 'old'), error);
        await expectLater(
          unreadable.setChecked(_first, 'old', _day, checked: true),
          error,
        );
        expect(await bytes(), original);
        expect((await other.watch().first)[_first]?.name, _name);
      }
      await other.setChecked(_first, 'other', _day, checked: true);
      expect((await other.watch().first)[_first]?.checkedOn(_day), isTrue);
    },
  );
}
