import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_restart_support.dart';

/// The saved card.
final Finder savedCard = find.byKey(const ValueKey<String>('fs-entry-saved'));

/// Made up for this test; nobody's journal.
const String savedCardFirst = 'Saved card test, the first entry.';
const String savedCardSecond = 'Saved card test, the second entry.';

/// First half of the device test for the saved card (built on choice A of
/// the open record `2026-12-06-journal-after-a-save`). Run them in order,
/// starting with the app not installed:
///
///     flutter test integration_test/journal_saved_card_restart_1_save_test.dart -d <device> --no-uninstall
///     flutter test integration_test/journal_saved_card_restart_2_verify_test.dart -d <device>
///
/// From Today's pen he saves an entry, writes another from its card, and
/// "Done" takes him back to Today. The test runner then stops the app's
/// process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('two entries from the pen by way of the saved card, and back on '
      'Today', (tester) async {
    await startAppOn(tester, const SystemClock());
    await tester.tap(heroButton('journal'));
    await tester.pumpAndSettle();

    Future<void> save(String words) async {
      await tester.enterText(fieldIn('fs-entry-box'), words);
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await showAndTap(
        tester,
        find.byKey(const ValueKey<String>('fs-entry-save')),
      );
      await waitFor(
        tester,
        () => find
            .descendant(of: savedCard, matching: find.text(words))
            .evaluate()
            .isNotEmpty,
        what: 'the saved card with the start of the entry',
      );
    }

    await save(savedCardFirst);
    // ignore: avoid_print
    print('DEVICE SHOT: saved-card');
    await tester.pump(const Duration(seconds: 2));
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-saved-another')),
    );
    expect(savedCard, findsNothing);
    await save(savedCardSecond);
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-saved-done')),
    );
    expect(find.byType(TodayPage), findsOneWidget);
    expect(savedCard, findsNothing);
  });
}
