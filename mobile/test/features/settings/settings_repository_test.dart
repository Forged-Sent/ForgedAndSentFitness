import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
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

    test('a refused agreement: the mark takes the place of the note that '
        'names its version, and only a record takes the mark away', () async {
      final settings = await create();
      expect(await settings.mustAgreeAgain(), isFalse);

      await settings.setOwedAgreement('v2');
      await settings.markAgreementRefused('v1');
      expect(await settings.mustAgreeAgain(), isTrue);
      expect(await settings.owedAgreement(), 'v2');
      await settings.markAgreementRefused('v2');
      expect(await settings.owedAgreement(), isNull);

      await settings.setOwedAgreement('v3');
      await settings.clearOwedAgreement('v3');
      expect(await settings.mustAgreeAgain(), isTrue);

      await settings.markAgreementRecorded('v3');
      expect(await settings.mustAgreeAgain(), isFalse);
      expect(await settings.recordedAgreement(), 'v3');
    });

    test('two versions owed at once: both notes are kept, in the order he '
        'agreed, and each is taken away on its own', () async {
      final settings = await create();
      expect(await settings.owedAgreements(), isEmpty);
      await settings.setOwedAgreement('v1');
      await settings.setOwedAgreement('v2');
      await settings.setOwedAgreement('v2');
      expect(await settings.owedAgreements(), <String>['v1', 'v2']);

      await settings.markAgreementRecorded('v2');
      expect(await settings.owedAgreements(), <String>['v1']);
      await settings.clearOwedAgreement('v2');
      expect(await settings.owedAgreements(), <String>['v1']);
      await settings.clearOwedAgreement('v1');
      expect(await settings.owedAgreement(), isNull);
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

    test('he must agree again, close the database, reopen: still so', () async {
      final folder = await Directory.systemTemp.createTemp('fs-agree-test-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });

      final first = await openLocalStoreIn(folder, background: false);
      await first.settings.setOwedAgreement('v1');
      await first.settings.markAgreementRefused('v1');
      await first.close();

      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      expect(await reopened.settings.mustAgreeAgain(), isTrue);
      expect(await reopened.settings.owedAgreement(), isNull);
    });
  });
}
