import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_pr_support.dart';

/// First part: he does the lift for the first time, at 135 lb. Nothing is
/// marked, since there is no earlier day to beat. See
/// `workout_pr_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the first workout, 135 lb, marks no record', (tester) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());
    expect(
      await sessionOn(tester, day),
      isNull,
      reason: 'Uninstall the app and run the three parts again.',
    );
    await logAndFinish(tester, '135');
    expect(find.text('PR', skipOffstage: false), findsNothing);
    final stored = (await sessionOn(tester, day))!;
    expect(stored.finished, isTrue);
    expect(stored.exercises.first.sets.first.weightLb, 135);
  });
}
