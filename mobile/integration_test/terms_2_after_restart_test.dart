import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/terms/presentation/terms_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'restart_support.dart' show launchApp;

/// Second half of the terms device test: see
/// `terms_1_first_launch_test.dart` for how the two are run. A new process
/// of the real app, started as the launcher does, opens on Today: the
/// agreement made in the first half is in the app's own file.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after a restart the app opens on Today, not the terms page', (
    tester,
  ) async {
    // As the launcher starts it, with no agreement kept on the phone.
    await launchApp(tester, termsAgreed: false);
    await tester.pumpAndSettle();
    for (var i = 0; i < 100 && find.byType(TodayPage).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.byType(TermsPage), findsNothing);
  });
}
