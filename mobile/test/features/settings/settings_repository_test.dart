import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/appearance.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

/// "He was asked, once, to allow the rest timer's alert" is the one thing
/// the alert stores. It is a row of the settings table that was already
/// there: no new table, no new column.
void main() {
  void contract(Future<SettingsRepository> Function() create) {
    test('a new install has not asked', () async {
      expect(await (await create()).restAlertAsked(), isFalse);
    });

    test('once marked it stays marked, however often', () async {
      final settings = await create();

      await settings.markRestAlertAsked();
      await settings.markRestAlertAsked();

      expect(await settings.restAlertAsked(), isTrue);
    });

    test('the app follows the phone until he chooses, and each of the three '
        'choices is kept', () async {
      final settings = await create();
      expect(await settings.watchAppearance().first, Appearance.phone);
      for (final choice in <Appearance>[
        Appearance.dark,
        Appearance.light,
        Appearance.phone,
      ]) {
        await settings.setAppearance(choice);
        expect(await settings.watchAppearance().first, choice);
      }
    });

    test('it is its own setting: the preview switch does not move it, nor '
        'it the switch', () async {
      final settings = await create();

      await settings.setShowPreviewPoints(true);
      expect(await settings.restAlertAsked(), isFalse);
      expect(await settings.watchAppearance().first, Appearance.phone);

      await settings.setAppearance(Appearance.light);
      expect(await settings.restAlertAsked(), isFalse);
      expect(await settings.watchShowPreviewPoints().first, isTrue);

      await settings.markRestAlertAsked();
      expect(await settings.watchShowPreviewPoints().first, isTrue);
      expect(await settings.watchAppearance().first, Appearance.light);
      await settings.setShowPreviewPoints(false);
      expect(await settings.restAlertAsked(), isTrue);
      expect(await settings.watchShowPreviewPoints().first, isFalse);
      expect(await settings.watchAppearance().first, Appearance.light);
    });

    test('the full-day dialog was never shown on a new install, and then was '
        'shown on every date marked, however many came after, apart from the '
        'other settings', () async {
      final settings = await create();
      const first = LocalDate(2026, 11, 15);
      expect(await settings.fullDayShownOn(first), isFalse);
      await settings.markFullDayShown(first);
      await settings.markFullDayShown(first.addDays(1));
      // Marked again, it is one day and not two.
      await settings.markFullDayShown(first.addDays(1));
      await settings.markFullDayShown(first.addDays(2));
      for (var ago = 0; ago < 3; ago++) {
        expect(await settings.fullDayShownOn(first.addDays(ago)), isTrue);
      }
      await settings.markFullDayShown(first.addDays(3));
      // Decision 2026-12-06-today-mission-complete, choice A: one celebration
      // per local date, so a fourth date does not push the first one out.
      for (var ago = 0; ago < 4; ago++) {
        expect(await settings.fullDayShownOn(first.addDays(ago)), isTrue);
      }
      expect(await settings.fullDayShownOn(first.addDays(4)), isFalse);
      expect(await settings.fullDayShownOn(first.addDays(-1)), isFalse);
      expect(await settings.restAlertAsked(), isFalse);
      expect(await settings.watchShowPreviewPoints().first, isFalse);
    });

    test('dates marked twice and dates marked at the same time are all '
        'kept', () async {
      final settings = await create();
      const first = LocalDate(2026, 12, 1);
      await Future.wait(<Future<void>>[
        for (var i = 0; i < 12; i++)
          settings.markFullDayShown(first.addDays(i)),
        for (var i = 0; i < 12; i++)
          settings.markFullDayShown(first.addDays(i)),
      ]);
      for (var i = 0; i < 12; i++) {
        expect(await settings.fullDayShownOn(first.addDays(i)), isTrue);
      }
      expect(await settings.fullDayShownOn(first.addDays(12)), isFalse);
    });

    test('the first orders: not asked on a new install, then his, then gone '
        'for good, apart from the other settings', () async {
      final settings = await create();
      expect(await settings.watchFirstOrdersGone().first, isNull);
      await settings.markFirstOrdersOpen();
      expect(await settings.watchFirstOrdersGone().first, isFalse);
      final heard = expectLater(
        settings.watchFirstOrdersGone(),
        emitsThrough(isTrue),
      );
      await settings.markFirstOrdersGone();
      await settings.markFirstOrdersGone();
      await settings.markFirstOrdersOpen();
      await heard;
      expect(await settings.watchFirstOrdersGone().first, isTrue);
      expect(await settings.restAlertAsked(), isFalse);
      expect(await settings.watchShowPreviewPoints().first, isFalse);
    });
  }

  group('MemorySettingsRepository', () {
    test('says that it keeps nothing', () {
      expect(MemorySettingsRepository().durable, isFalse);
    });

    contract(() async => MemorySettingsRepository());
  });

  group('DriftSettingsRepository', () {
    contract(() async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      return DriftSettingsRepository(database);
    });

    test('a stored look the app does not know is the phone\'s', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database
          .into(database.appSettings)
          .insert(AppSettingsCompanion.insert(key: 'appearance', value: 'x'));
      final settings = DriftSettingsRepository(database);
      expect(await settings.watchAppearance().first, Appearance.phone);
    });

    test('choose light, close the database, reopen: still light, as it says '
        'it keeps', () async {
      final folder = await Directory.systemTemp.createTemp('fs-look-test-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });
      final first = await openLocalStoreIn(folder, background: false);
      expect(first.settings.durable, isTrue);
      await first.settings.setAppearance(Appearance.light);
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      expect(await reopened.settings.watchAppearance().first, Appearance.light);
    });

    test('asked, close the database, reopen: still asked, so he is not '
        'asked a second time after the app was killed', () async {
      final folder = await Directory.systemTemp.createTemp('fs-alert-test-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });

      final first = await openLocalStoreIn(folder, background: false);
      expect(await first.settings.restAlertAsked(), isFalse);
      await first.settings.markRestAlertAsked();
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      expect(await reopened.settings.restAlertAsked(), isTrue);
    });

    test('four dates marked, close, reopen, clock back on the first date: the '
        'dialog is not shown again', () async {
      final folder = await Directory.systemTemp.createTemp('fs-fullday-test-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });
      const first = LocalDate(2026, 12, 1);

      final before = await openLocalStoreIn(folder, background: false);
      for (var i = 0; i < 4; i++) {
        await before.settings.markFullDayShown(first.addDays(i));
      }
      await before.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      for (var i = 0; i < 4; i++) {
        expect(
          await reopened.settings.fullDayShownOn(first.addDays(i)),
          isTrue,
        );
      }
      expect(await reopened.settings.fullDayShownOn(first.addDays(4)), isFalse);
      // A duplicate mark after the restart changes nothing.
      await reopened.settings.markFullDayShown(first);
      expect(await reopened.settings.fullDayShownOn(first), isTrue);
    });

    test('dates saved by the earlier version in the single row still count, '
        'and that row is left as it was', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await database
          .into(database.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: 'full_day_shown',
              value: '2026-11-15,2026-11-16,2026-11-17',
            ),
          );
      final settings = DriftSettingsRepository(database);
      const first = LocalDate(2026, 11, 15);

      for (var i = 0; i < 3; i++) {
        expect(await settings.fullDayShownOn(first.addDays(i)), isTrue);
      }
      expect(await settings.fullDayShownOn(first.addDays(3)), isFalse);

      await settings.markFullDayShown(first.addDays(3));
      await settings.markFullDayShown(first.addDays(4));
      for (var i = 0; i < 5; i++) {
        expect(await settings.fullDayShownOn(first.addDays(i)), isTrue);
      }
      final legacy = await (database.select(
        database.appSettings,
      )..where((t) => t.key.equals('full_day_shown'))).getSingle();
      expect(legacy.value, '2026-11-15,2026-11-16,2026-11-17');
    });

    test('two repositories on one database, marking the same and different '
        'dates at the same time, lose none', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final one = DriftSettingsRepository(database);
      final two = DriftSettingsRepository(database);
      const first = LocalDate(2026, 12, 10);

      await Future.wait(<Future<void>>[
        for (var i = 0; i < 8; i++) one.markFullDayShown(first.addDays(i)),
        for (var i = 4; i < 12; i++) two.markFullDayShown(first.addDays(i)),
      ]);

      for (var i = 0; i < 12; i++) {
        expect(await one.fullDayShownOn(first.addDays(i)), isTrue);
        expect(await two.fullDayShownOn(first.addDays(i)), isTrue);
      }
      expect(await one.fullDayShownOn(first.addDays(12)), isFalse);
    });
  });
}
