import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart'
    show amenButton, devotionalBox, readToTheEnd, showDevotionalBox;
import 'today_full_day_support.dart';
import 'workout_restart_support.dart' show scrollableOf, todayTab, trainTab;

/// First half: on a rest day he says Amen, and the dialog of a full day
/// comes up on Today with its verse. The test runner then stops the app's
/// process. See `today_full_day_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('on a rest day Amen makes a full day: the dialog, then the '
      'line', (tester) async {
    await startAppOn(tester, OnWeekdayClock(DateTime.sunday));
    // Opening Train gives a new member his plan, with Sunday as its rest
    // day.
    await tester.tap(trainTab);
    await tester.pumpAndSettle();
    await waitFor(
      tester,
      () => find
          .byKey(const ValueKey<String>('fs-train-status'))
          .evaluate()
          .isNotEmpty,
      what: 'Train to show the day',
    );
    await tester.tap(todayTab);
    await tester.pumpAndSettle();
    expect(fullDayDialog, findsNothing);

    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    await readToTheEnd(tester);
    await tester.tap(amenButton);
    await waitFor(
      tester,
      () => fullDayDialog.evaluate().isNotEmpty,
      what: 'the dialog of a full day',
    );
    expect(find.text('BSB'), findsWidgets);
    // ignore: avoid_print
    print('DEVICE SHOT: full-day-dialog');
    await tester.pump(const Duration(seconds: 2));
    await showAndTap(tester, fullDayClose);
    expect(fullDayDialog, findsNothing);

    await tester.scrollUntilVisible(
      fullDayLine,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    expect(fullDayLine, findsOneWidget);
    // ignore: avoid_print
    print('DEVICE SHOT: full-day-line');
    await tester.pump(const Duration(seconds: 2));
  });
}
