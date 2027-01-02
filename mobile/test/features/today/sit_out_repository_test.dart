import 'dart:io';
import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/today/data/drift_day_repository.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/domain/streak.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

import '../../support/event_ids.dart';

const _owner = 'one-owner';
const _other = 'different-owner';
const _start = LocalDate(2026, 12, 29);

void main() {
  void contract(SettingsRepository Function() create) {
    test('concurrent requests store one start for each owner', () async {
      final settings = create();
      final answers = await Future.wait([
        settings.changeSitOutHistory(
          _owner,
          (history) => history.startOn(_start),
        ),
        settings.changeSitOutHistory(
          _owner,
          (history) => history.startOn(_start),
        ),
        settings.changeSitOutHistory(
          _other,
          (history) => history.startOn(_start.previous),
        ),
      ]);
      expect(answers.take(2), unorderedEquals([true, false]));
      expect(answers.last, isTrue);
      expect(
        (await settings.watchSitOutHistory(_owner).first).spans.single.start,
        _start,
      );
      expect(
        (await settings.watchSitOutHistory(_other).first).spans.single.start,
        _start.previous,
      );

      final returned = _start.addDays(2);
      final end = settings
          .watchSitOutHistory(_owner)
          .firstWhere((history) => history.spans.single.returnedOn == returned);
      expect(
        await settings.changeSitOutHistory(
          _owner,
          (history) => history.returnOn(returned, expectedStart: _start),
        ),
        isTrue,
      );
      expect((await end).activeOn(returned), isNull);
      expect(
        (await settings.watchSitOutHistory(_other).first)
            .spans
            .single
            .returnedOn,
        isNull,
      );
    });
  }

  group('memory settings', () => contract(MemorySettingsRepository.new));
  group('Drift settings', () {
    contract(() {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      return DriftSettingsRepository(db);
    });
  });

  test('Drift watch ignores unrelated settings writes', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final settings = DriftSettingsRepository(db);
    final received = <Object>[];
    final initial = Completer<void>();
    final subscription = settings.watchSitOutHistory(_owner).listen((history) {
      received.add(history);
      if (!initial.isCompleted) initial.complete();
    });
    addTearDown(subscription.cancel);
    await initial.future;
    await settings.setShowPreviewPoints(true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(received, hasLength(1));
    await settings.changeSitOutHistory(
      _owner,
      (history) => history.startOn(_start),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(received, hasLength(2));
  });

  test(
    'restart retains the streak exception, with no new events or boxes',
    () async {
      final directory = await Directory.systemTemp.createTemp('fs-sit-out-');
      addTearDown(() => directory.delete(recursive: true));
      final dbFile = File(
        '${directory.path}${Platform.pathSeparator}private.sqlite',
      );
      final initialId = eid('prior-reading');
      final first = AppDatabase(NativeDatabase(dbFile));
      final settings = DriftSettingsRepository(first);
      final days = DriftDayRepository(first);
      final CompletionEventRow original;
      try {
        await days.record(
          CompletionEvent.complete(
            id: initialId,
            ownerId: _owner,
            item: DayItems.devotional,
            tappedAt: DateTime(2026, 12, 28, 20),
          ),
        );
        original = (await first.select(first.completionEvents).get()).single;
        expect(
          await settings.changeSitOutHistory(
            _owner,
            (history) => history.startOn(_start),
          ),
          isTrue,
        );
      } finally {
        await first.close();
      }

      final reopened = AppDatabase(NativeDatabase(dbFile));
      addTearDown(reopened.close);
      final restored = DriftSettingsRepository(reopened);
      final restoredDays = DriftDayRepository(reopened);
      final history = await restored.watchSitOutHistory(_owner).first;
      final done = await restoredDays.watchDoneByDay(_owner).first;
      expect(history.activeOn(_start.addDays(2))!.start, _start);
      expect(
        StreakRule.devotional.length(
          doneByDay: done,
          today: _start.addDays(2),
          heldOn: history.covers,
        ),
        1,
      );
      expect(done, {
        _start.previous: {DayItems.devotional},
      });
      expect((await restored.watchSitOutHistory(_other).first).spans, isEmpty);
      expect(
        await restored.changeSitOutHistory(
          _owner,
          (history) =>
              history.returnOn(_start.addDays(2), expectedStart: _start),
        ),
        isTrue,
      );
      expect(await restoredDays.watchDoneByDay(_owner).first, done);
      final events = await reopened.select(reopened.completionEvents).get();
      expect(events, [original]);
    },
  );

  for (final (caseName, corrupt) in const [
    ('corrupt', 'private-invalid-history'),
    ('new field', '{"version":1,"spans":[],"unfamiliar":"private"}'),
    ('duplicate', '{"version":1,"spans":[["2026-12-27",null]],"spans":[]}'),
    ('wrong version type', '{"version":1.0,"spans":[]}'),
    ('conflicting versions', '{"version":2,"version":1,"spans":[]}'),
  ]) {
    test('$caseName history is neither exposed nor overwritten', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = DriftSettingsRepository(db);
      await db
          .into(db.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: 'sit_out_history:$_owner',
              value: corrupt,
            ),
          );
      final invalid = isA<FormatException>()
          .having(
            (error) => error.message,
            'diagnostic',
            'Invalid sit-out history.',
          )
          .having((error) => error.source, 'source', isNull);
      await expectLater(
        settings.watchSitOutHistory(_owner),
        emitsError(invalid),
      );
      await expectLater(
        settings.changeSitOutHistory(_owner, (_) {
          fail('A corrupt history must not be replaced.');
        }),
        throwsA(invalid),
      );
      expect((await db.select(db.appSettings).getSingle()).value, corrupt);
      expect((await settings.watchSitOutHistory(_other).first).spans, isEmpty);
    });
  }
}
