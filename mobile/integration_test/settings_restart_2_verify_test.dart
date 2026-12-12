import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart';
import 'settings_restart_support.dart';

/// Second half of the Settings restart test. Run it after
/// `settings_restart_1_switch_test` has turned the preview switch on and
/// the app's process has been stopped. See `settings_restart_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the app was killed and started again, the preview '
      'switch is still on, and turning it off hides the values again', (
    tester,
  ) async {
    await startApp(tester);

    // The new process finds the setting in the database file, and Today
    // shows the values from its first screen.
    expect(
      await storedShowPoints(tester),
      isTrue,
      reason:
          'The preview switch is not stored as on. Run '
          'settings_restart_1_switch_test first, with --no-uninstall.',
    );
    await showDevotionalBox(tester);
    expect(pointsNotice, findsOneWidget);
    expect(pointsOf(tester, devotionalBox), matches(RegExp(r'^\+\d+ pts?$')));

    // Settings shows the switch where the store has it.
    await topOfToday(tester);
    await tester.tap(heroButton('profile'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(switchIsOn(tester), isTrue);

    // Off again: no value is left on any box.
    await showAndTap(tester, pointsSwitch);
    await waitFor(
      tester,
      () => !switchIsOn(tester),
      what: 'the preview switch to be saved as off',
    );
    expect(await storedShowPoints(tester), isFalse);
    await backFrom(tester, SettingsPage);
    expect(find.byType(TodayPage), findsOneWidget);
    await showDevotionalBox(tester);
    final after = shownPoints(tester);
    expect(after, hasLength(7), reason: 'Today has seven boxes.');
    expect(after, everyElement(isNull));
    expect(pointsNotice, findsNothing);
  });
}
