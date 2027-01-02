import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'today_full_day_support.dart';
import 'workout_restart_support.dart' show scrollableOf;

/// Second half, after the app's process was stopped: the day is still full,
/// the line says so, and the dialog does not come a second time. See
/// `today_full_day_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opened again the same day: the line, and no second dialog', (
    tester,
  ) async {
    await startAppOn(tester, OnWeekdayClock(DateTime.sunday));
    await tester.scrollUntilVisible(
      fullDayLine,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    expect(fullDayLine, findsOneWidget);
    // Time enough for a dialog to come, if one were coming.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(fullDayDialog, findsNothing);
  });
}
