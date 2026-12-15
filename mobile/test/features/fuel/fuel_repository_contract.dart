import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/fuel/data/fuel_repository.dart';
import 'package:forged_and_sent/src/features/fuel/domain/fuel_day.dart';
import 'package:flutter_test/flutter_test.dart';

const String _a = 'owner-a';
const String _b = 'owner-b';
const LocalDate _today = LocalDate(2026, 11, 10);

/// What both Fuel stores promise.
void fuelRepositoryContract(Future<FuelRepository> Function() open) {
  late FuelRepository fuel;
  setUp(() async => fuel = await open());

  Future<FuelDay> day(LocalDate date, {String owner = _a}) =>
      fuel.watchDay(owner, date).first;
  Future<int?> goal({String owner = _a}) => fuel.watchWaterGoal(owner).first;

  test('a day he noted nothing on is empty, and there is no goal', () async {
    expect(await day(_today), const FuelDay());
    expect(await goal(), isNull);
  });

  test('water adds up, is taken back, and stays within its bounds', () async {
    await fuel.changeWater(_a, _today, 8);
    await fuel.changeWater(_a, _today, 20);
    expect((await day(_today)).waterOz, 28);
    await fuel.changeWater(_a, _today, -8);
    expect((await day(_today)).waterOz, 20);
    await fuel.changeWater(_a, _today, -50);
    expect((await day(_today)).waterOz, 0);
    await fuel.changeWater(_a, _today, maxWaterOz);
    await fuel.changeWater(_a, _today, 8);
    expect((await day(_today)).waterOz, maxWaterOz);
  });

  test('taps asked for in the same moment all count', () async {
    await Future.wait(<Future<void>>[
      for (var i = 0; i < 5; i++) fuel.changeWater(_a, _today, 8),
    ]);
    expect((await day(_today)).waterOz, 40);
  });

  test('a fast is kept beside the water and can be taken back', () async {
    await fuel.changeWater(_a, _today, 8);
    await fuel.setFasting(_a, _today, true);
    expect(await day(_today), const FuelDay(waterOz: 8, fasting: true));
    await fuel.setFasting(_a, _today, false);
    expect(await day(_today), const FuelDay(waterOz: 8));
  });

  test('a goal is kept until he changes it or takes it away', () async {
    await fuel.setWaterGoal(_a, 90);
    expect(await goal(), 90);
    await fuel.setWaterGoal(_a, 64);
    expect(await goal(), 64);
    await fuel.setWaterGoal(_a, null);
    expect(await goal(), isNull);
  });

  test('another day and another owner see none of it', () async {
    await fuel.changeWater(_a, _today, 8);
    await fuel.setFasting(_a, _today, true);
    await fuel.setWaterGoal(_a, 64);
    expect(await day(_today.addDays(1)), const FuelDay());
    expect(await day(_today, owner: _b), const FuelDay());
    expect(await goal(owner: _b), isNull);
  });

  test('whoever listens hears of each change once', () async {
    final heard = <FuelDay>[];
    final listening = fuel.watchDay(_a, _today).listen(heard.add);
    addTearDown(listening.cancel);
    await pumpEventQueue();
    await fuel.changeWater(_a, _today, 8);
    await pumpEventQueue();
    // His goal is not part of the day.
    await fuel.setWaterGoal(_a, 64);
    await pumpEventQueue();
    await fuel.setFasting(_a, _today, true);
    await pumpEventQueue();
    expect(heard, const <FuelDay>[
      FuelDay(),
      FuelDay(waterOz: 8),
      FuelDay(waterOz: 8, fasting: true),
    ]);
  });
}
