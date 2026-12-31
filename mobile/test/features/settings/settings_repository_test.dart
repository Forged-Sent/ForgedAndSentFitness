import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/devotional_reminder.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

/// "He was asked, once, to allow the rest timer's alert" is the one thing
/// the alert stores. It is a row of the settings table that was already
/// there: no new table, no new column.
void main() {
  void contract(Future<SettingsRepository> Function() create) {
    test(
      'confirming the same reminder preserves its schedule and observed day',
      () async {
        final settings = await create();
        const reminder = DevotionalReminder(on: true);
        const day = LocalDate(2026, 11, 11);
        final at = DateTime.utc(2026, 11, 11, 6);
        await settings.setDevotionalReminder(reminder);
        await settings.setRemindersGiven({day: at});
        await settings.setObservedReminderDay(day);

        await settings.setDevotionalReminder(reminder.copyWith());
        expect(await settings.remindersGiven(), {day: at});
        expect(await settings.observedReminderDay(), day);

        await settings.setDevotionalReminder(reminder.copyWith(hour: 7));
        expect(await settings.remindersGiven(), isEmpty);
        expect(await settings.observedReminderDay(), isNull);
      },
    );

    test('a new install has not asked', () async {
      expect(await (await create()).restAlertAsked(), isFalse);
    });

    test('once marked it stays marked, however often', () async {
      final settings = await create();

      await settings.markRestAlertAsked();
      await settings.markRestAlertAsked();

      expect(await settings.restAlertAsked(), isTrue);
    });

    test('it is its own setting: the preview switch does not move it, nor '
        'it the switch', () async {
      final settings = await create();

      await settings.setShowPreviewPoints(true);
      expect(await settings.restAlertAsked(), isFalse);

      await settings.markRestAlertAsked();
      await settings.setShowPreviewPoints(false);
      expect(await settings.restAlertAsked(), isTrue);
      expect(await settings.watchShowPreviewPoints().first, isFalse);
    });
  }

  group('MemorySettingsRepository', () {
    contract(() async => MemorySettingsRepository());
  });

  group('DriftSettingsRepository', () {
    contract(() async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      return DriftSettingsRepository(database);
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
  });
}
