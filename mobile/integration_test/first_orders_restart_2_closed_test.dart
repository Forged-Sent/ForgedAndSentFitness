import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'first_orders_restart_1_first_day_test.dart'
    show
        devotionalStep,
        firstOrdersCard,
        firstOrdersClose,
        reachOnToday,
        workoutStep;

/// Second half, after the app's process was stopped: the first step is still
/// checked and the second is open; he closes the list, it goes, and the
/// database file says so. See `first_orders_restart_1_first_day_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the steps are as he left them, and closing puts them away', (
    tester,
  ) async {
    await startAppOn(tester, LaterDayClock(daysLater: 0));
    await reachOnToday(tester, devotionalStep);
    expect(tester.widget<FsBoxRow>(devotionalStep).checked, isTrue);
    await reachOnToday(tester, workoutStep);
    expect(tester.widget<FsBoxRow>(workoutStep).checked, isFalse);

    await reachOnToday(tester, firstOrdersClose);
    await showAndTap(tester, firstOrdersClose);
    await waitFor(
      tester,
      () => firstOrdersCard.evaluate().isEmpty,
      what: 'the list to go',
    );
    expect(await storeOf(tester).settings.watchFirstOrdersGone().first, isTrue);
  });
}
