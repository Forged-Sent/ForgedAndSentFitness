import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/fuel/data/drift_fuel_repository.dart';
import 'package:forged_and_sent/src/features/fuel/domain/fuel_day.dart';
import 'package:forged_and_sent/src/storage/app_database.dart';

import 'fuel_repository_contract.dart';

const LocalDate _today = LocalDate(2026, 11, 10);

void main() {
  late AppDatabase database;

  group('DriftFuelRepository', () {
    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
    });

    fuelRepositoryContract(() async => DriftFuelRepository(database));

    test('a stored value the app could not have written counts as nothing, '
        'and can be written over', () async {
      final fuel = DriftFuelRepository(database);
      for (final damaged in <String>[
        '',
        'x',
        '-8',
        '1000',
        '8.5',
        '0x10',
        '+8',
        ' 8',
        '08',
      ]) {
        for (final key in <String>[
          'fuel_water:a:${_today.iso}',
          'fuel_water_goal:a',
          'fuel_fast:a:${_today.iso}',
        ]) {
          await database
              .into(database.appSettings)
              .insertOnConflictUpdate(
                AppSettingsCompanion.insert(key: key, value: damaged),
              );
        }
        expect(
          await fuel.watchDay('a', _today).first,
          const FuelDay(),
          reason: damaged,
        );
        expect(await fuel.watchWaterGoal('a').first, isNull, reason: damaged);
        await fuel.changeWater('a', _today, 8);
        await fuel.setFasting('a', _today, true);
        expect(
          await fuel.watchDay('a', _today).first,
          const FuelDay(waterOz: 8, fasting: true),
        );
        await fuel.setWaterGoal('a', 64);
        expect(await fuel.watchWaterGoal('a').first, 64);
      }
    });
  });

  test('log water, a fast and a goal, close the database, reopen: all still '
      'there on a real SQLite file', () async {
    final folder = await Directory.systemTemp.createTemp('fs-fuel-test-');
    addTearDown(() => folder.delete(recursive: true));
    final first = await openLocalStoreIn(folder, background: false);
    final owner = first.ownerId;
    await first.fuel.changeWater(owner, _today, 40);
    await first.fuel.setFasting(owner, _today, true);
    await first.fuel.setWaterGoal(owner, 90);
    await first.close();

    final reopened = await openLocalStoreIn(folder, background: false);
    addTearDown(reopened.close);
    expect(
      await reopened.fuel.watchDay(owner, _today).first,
      const FuelDay(waterOz: 40, fasting: true),
    );
    expect(await reopened.fuel.watchWaterGoal(owner).first, 90);
  });
}
