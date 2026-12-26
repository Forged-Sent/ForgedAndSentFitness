import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/fuel/data/memory_fuel_repository.dart';
import 'package:forged_and_sent/src/features/fuel/domain/fuel_day.dart';

import 'fuel_repository_contract.dart';

void main() {
  group('MemoryFuelRepository', () {
    fuelRepositoryContract(() async => MemoryFuelRepository());

    test('two changes in a row, the second not waiting for the first, are '
        'both told', () async {
      final fuel = MemoryFuelRepository();
      const day = LocalDate(2026, 11, 10);
      final seen = <int>[];
      final listening = fuel
          .watchDay('a', day)
          .listen((FuelDay now) => seen.add(now.waterOz));
      addTearDown(listening.cancel);
      await pumpEventQueue();
      await Future.wait(<Future<void>>[
        fuel.changeWater('a', day, 8),
        fuel.changeWater('a', day, 8),
      ]);
      await pumpEventQueue();
      expect(seen, <int>[0, 8, 16]);
    });
  });
}
