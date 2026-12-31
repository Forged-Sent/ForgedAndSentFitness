import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:integration_test/integration_test.dart';

import 'train_trade_restart_support.dart';
import 'workout_restart_support.dart';

/// Second half of the device test for trading two days of a week, run
/// after the app's process has been stopped. See
/// `train_trade_restart_1_trade_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the app was killed and started again the trade stands, '
      'and "Reset week" puts the plan back', (tester) async {
    final clock = await startAppOnLiftingDay(tester);
    final today = LocalDate.of(clock.now());
    await openWeek(tester, today);
    expect(
      shownWeek(tester, today),
      tradedWeek(today),
      reason:
          'Run train_trade_restart_1_trade_test first, with --no-uninstall, '
          'on the same day.',
    );

    await reach(tester, resetWeekButton);
    await tester.tap(resetWeekButton);
    await pumpUntilGone(tester, resetWeekButton);
    expect(shownWeek(tester, today), plannedWeek);
    debugPrint('DEVICE TEST: the trade survived the restart and was reset.');
  });
}
