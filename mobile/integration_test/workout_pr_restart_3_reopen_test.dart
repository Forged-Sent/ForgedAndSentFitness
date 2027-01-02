import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_pr_support.dart';
import 'workout_restart_support.dart';

/// Third part, after the app's process was stopped: the finished workout
/// opened again still marks the lift. See `workout_pr_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opened again, the summary still marks the lift PR', (
    tester,
  ) async {
    final clock = LaterDayClock(daysLater: 7);
    await startAppOn(tester, clock);
    final stored = await sessionOn(tester, LocalDate.of(clock.now()));
    expect(stored?.finished, isTrue, reason: 'Run the first two parts first.');
    await openTrain(tester);
    await tester.tap(trainTodayRow);
    await tester.pumpAndSettle();
    await expectRecordShown(tester);
  });
}
