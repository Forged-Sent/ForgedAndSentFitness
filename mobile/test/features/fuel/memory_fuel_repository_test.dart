import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/fuel/data/memory_fuel_repository.dart';

import 'fuel_repository_contract.dart';

void main() {
  group('MemoryFuelRepository', () {
    fuelRepositoryContract(() async => MemoryFuelRepository());
  });
}
