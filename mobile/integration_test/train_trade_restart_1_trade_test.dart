import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:integration_test/integration_test.dart';

import 'train_trade_restart_support.dart';
import 'workout_restart_support.dart';

/// First half of the device test for trading two days of a week. Run like
/// the workout restart test (see `workout_restart_support.dart`), with the
/// app not installed when it starts:
///
///     flutter test integration_test/train_trade_restart_1_trade_test.dart -d <device> --no-uninstall
///     flutter test integration_test/train_trade_restart_2_verify_test.dart -d <device>
///
/// Trades today's workout with tomorrow's session. The test runner then
/// stops the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('trade today with tomorrow', (tester) async {
    final clock = await startAppOnLiftingDay(tester);
    final today = LocalDate.of(clock.now());
    final tomorrow = today.addDays(1);
    await openWeek(tester, today);
    expect(
      shownWeek(tester, today),
      plannedWeek,
      reason: 'Uninstall the app from the emulator and run both halves again.',
    );
    expect(resetWeekButton, findsNothing);

    final move = find.byKey(ValueKey<String>('fs-move-${today.iso}'));
    await tester.ensureVisible(move);
    await tester.pumpAndSettle();
    await tester.tap(move);
    await tester.pumpAndSettle();
    final target = find.byKey(ValueKey<String>('fs-move-to-${tomorrow.iso}'));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await pumpUntilGone(tester, target);
    await reach(tester, resetWeekButton);
    expect(shownWeek(tester, today), tradedWeek(today));
    debugPrint('DEVICE TEST: two days traded.');
  });
}
