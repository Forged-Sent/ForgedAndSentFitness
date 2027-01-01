import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/appearance.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

/// "He was asked, once, to allow the rest timer's alert" is the one thing
/// the alert stores, and his creed is one more. Each is a row of the
/// settings table that was already there: no new table, no new column.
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
  }

  void creedContract(Future<SettingsRepository> Function() create) {
    test('there is no creed until he writes one; the last one written '
        'stands, and whoever watches hears it', () async {
      final settings = await create();
      final heard = <String?>[];
      final watching = settings.watchCreed().listen(heard.add);
      addTearDown(watching.cancel);
      await pumpEventQueue();
      await settings.setCreed('Lead my family.');
      await pumpEventQueue();
      await settings.setCreed('Lead my family, and train men.');
      await pumpEventQueue();
      expect(heard, <String?>[
        null,
        'Lead my family.',
        'Lead my family, and train men.',
      ]);
    });

    test('it is its own setting', () async {
      final settings = await create();
      await settings.setCreed('true');
      expect(await settings.watchShowPreviewPoints().first, isFalse);
      expect(await settings.restAlertAsked(), isFalse);
      await settings.setShowPreviewPoints(true);
      await settings.markRestAlertAsked();
      expect(await settings.watchCreed().first, 'true');
    });
  }

  group('MemorySettingsRepository', () {
    test('says that it keeps nothing', () {
      expect(MemorySettingsRepository().durable, isFalse);
    });

    creedContract(() async => MemorySettingsRepository());
    contract(() async => MemorySettingsRepository());
  });

  group('DriftSettingsRepository', () {
    creedContract(() async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      return DriftSettingsRepository(database);
    });

    test('his creed is there after the database is closed and opened '
        'again', () async {
      final folder = await Directory.systemTemp.createTemp('fs-creed-test-');
      addTearDown(() async {
        if (await folder.exists()) await folder.delete(recursive: true);
      });
      final first = await openLocalStoreIn(folder, background: false);
      await first.settings.setCreed('Lead my family.');
      await first.close();
      final reopened = await openLocalStoreIn(folder, background: false);
      addTearDown(reopened.close);
      expect(await reopened.settings.watchCreed().first, 'Lead my family.');
    });

    test('a creed the database refuses fails without a word of it', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      // The database's own error quotes what it was given.
      await database.customStatement(
        "CREATE TRIGGER refuse BEFORE INSERT ON app_settings "
        "BEGIN SELECT RAISE(ABORT, 'refused'); END",
      );
      Object? error;
      try {
        await DriftSettingsRepository(database).setCreed('zqx-secret');
      } catch (e) {
        error = e;
      }
      expect(error, isA<CreedNotStored>());
      expect('$error', isNot(contains('zqx-secret')));
    });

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
  });
}
