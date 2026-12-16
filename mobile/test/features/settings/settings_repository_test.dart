import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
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

    test(
      'the full-day dialog was never shown on a new install, and then was '
      'last shown on the day marked last, apart from the other settings',
      () async {
        final settings = await create();
        expect(await settings.fullDayShownOn(), isNull);
        await settings.markFullDayShown(const LocalDate(2026, 11, 15));
        await settings.markFullDayShown(const LocalDate(2026, 11, 16));
        expect(await settings.fullDayShownOn(), const LocalDate(2026, 11, 16));
        expect(await settings.restAlertAsked(), isFalse);
        expect(await settings.watchShowPreviewPoints().first, isFalse);
      },
    );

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
