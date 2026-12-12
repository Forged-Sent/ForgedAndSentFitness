import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/terms/presentation/terms_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'restart_support.dart' show launchApp;

/// The first-launch terms page on a device (FNS-005, S4a-Q1; S4a slice 2).
///
/// Two files, run one after the other on a fresh install, with the app's
/// process stopped in between, as the restart test is:
///
///     flutter test integration_test/terms_1_first_launch_test.dart -d <device> --no-uninstall
///     flutter test integration_test/terms_2_after_restart_test.dart -d <device>
///
/// This one starts the real app as the launcher does, with no agreement on
/// the phone: the terms page comes before Today; "I agree" does nothing
/// until the box is ticked; once he agrees, Today opens. The second finds
/// the agreement kept in the app's own file after the restart.
final Finder termsBox = find.byKey(const ValueKey<String>('fs-terms-box'));
final Finder agreeButton = find.byKey(const ValueKey<String>('fs-terms-agree'));

Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a fresh install opens on the terms page, and Today only once '
      'he agrees', (tester) async {
    // As the launcher starts it, with no agreement kept on the phone.
    await launchApp(tester, termsAgreed: false);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.byType(TermsPage));

    expect(find.byType(TodayPage), findsNothing);
    expect(tester.widget<FsButton>(agreeButton).onPressed, isNull);

    await tester.ensureVisible(termsBox);
    await tester.pumpAndSettle();
    await tester.tap(termsBox);
    await tester.pumpAndSettle();
    expect(tester.widget<FsButton>(agreeButton).onPressed, isNotNull);

    await tester.ensureVisible(agreeButton);
    await tester.pumpAndSettle();
    await tester.tap(agreeButton);
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.byType(TodayPage));
    expect(find.byType(TermsPage), findsNothing);
  });
}
