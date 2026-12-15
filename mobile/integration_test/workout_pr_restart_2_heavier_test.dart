import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_pr_support.dart';

/// Second part, a week later: the same lift at 140 lb. The summary marks it
/// "PR", with the new weight and the old. The test runner then stops the
/// app's process. See `workout_pr_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a week later, 140 lb: the summary marks the lift PR', (
    tester,
  ) async {
    final clock = LaterDayClock(daysLater: 7);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());
    final before = await sessionOn(tester, day.addDays(-7));
    expect(before, isNotNull, reason: 'Run the first part first.');
    await logAndFinish(tester, '140');
    final stored = (await sessionOn(tester, day))!;
    expect(stored.finished, isTrue);
    expect(
      stored.exercises.first.movementId,
      before!.exercises.first.movementId,
    );
    await expectRecordShown(tester);
    // ignore: avoid_print
    print('DEVICE SHOT: pr-mark');
    await tester.pump(const Duration(seconds: 2));
  });
}
