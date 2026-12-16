import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/fuel/domain/fuel_day.dart';

void main() {
  test('the goal is met at the goal and over it, never without one', () {
    expect(waterGoalMet(waterOz: 63, goalOz: 64), isFalse);
    expect(waterGoalMet(waterOz: 64, goalOz: 64), isTrue);
    expect(waterGoalMet(waterOz: 70, goalOz: 64), isTrue);
    expect(waterGoalMet(waterOz: 999, goalOz: null), isFalse);
    expect(waterGoalMet(waterOz: 0, goalOz: 0), isFalse);
  });
}
