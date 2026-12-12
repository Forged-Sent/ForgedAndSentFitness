import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_page.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart';
import 'settings_restart_support.dart';

/// First half of the Settings restart test. See
/// `settings_restart_support.dart` for how the two halves are run.
///
/// On a new install no point value is shown anywhere (decision Q5).
/// Settings holds the switch, off; the way into his journal; the
/// scripture credits; and the way to the build status page. He turns the
/// switch on, and Today shows the prototype's values under "Points:
/// preview, not official". The test runner then stops the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('point values are hidden until he turns the preview switch on '
      'in Settings', (tester) async {
    await startApp(tester);

    // A new install: no point value on any box, and no line about points.
    expect(
      await storedShowPoints(tester),
      isFalse,
      reason:
          'The preview switch is already on. Uninstall the app and run '
          'both halves again.',
    );
    await showDevotionalBox(tester);
    final before = shownPoints(tester);
    expect(before, hasLength(7), reason: 'Today has seven boxes.');
    expect(before, everyElement(isNull));
    expect(pointsNotice, findsNothing);

    // Settings, from the round button in Today's header.
    await topOfToday(tester);
    await tester.tap(heroButton('profile'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(switchIsOn(tester), isFalse);

    // The scripture credits: the BSB's, and Crossway's notice for the ESV.
    expect(find.text(ScriptureNotices.bsb), findsOneWidget);
    expect(find.text(ScriptureNotices.esv), findsOneWidget);

    // The way into his journal, and what Settings says about it.
    expect(
      find.text(
        'Private. It is not sent to any server, and it is never scored.',
      ),
      findsOneWidget,
    );
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-settings-journal')),
    );
    expect(find.byType(JournalPage), findsOneWidget);
    await goBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);

    // The way to the build status page, which says how this build runs.
    await topOfToday(tester);
    await tester.tap(heroButton('profile'));
    await tester.pumpAndSettle();
    await showAndTap(tester, buttonLabelled('Build status'));
    expect(find.byType(FoundationHomeScreen), findsOneWidget);
    expect(
      find.text('Preview mode. No Firebase cloud connection configured.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);

    // He turns the switch on. It moves when the store has the change.
    await showAndTap(tester, pointsSwitch);
    await waitFor(
      tester,
      () => switchIsOn(tester),
      what: 'the preview switch to be saved as on',
    );
    expect(await storedShowPoints(tester), isTrue);
    expect(find.text(settingNotSavedNotice), findsNothing);

    // Today now shows a value on every box that can be done, under the
    // words that say what they are.
    await backFrom(tester, SettingsPage);
    expect(find.byType(TodayPage), findsOneWidget);
    await showDevotionalBox(tester);
    expect(pointsNotice, findsOneWidget);
    expect(pointsOf(tester, devotionalBox), matches(RegExp(r'^\+\d+ pts?$')));
  });
}
