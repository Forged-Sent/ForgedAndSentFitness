import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_restart_support.dart';
import 'journal_saved_card_restart_1_save_test.dart'
    show savedCardFirst, savedCardSecond;

/// Second half, after the app's process was stopped: both entries are in the
/// journal, once each. See `journal_saved_card_restart_1_save_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('both entries are in the journal after a restart', (
    tester,
  ) async {
    await startAppOn(tester, const SystemClock());
    await openJournalFromToday(tester);
    await waitFor(
      tester,
      () => journalRows.evaluate().length == 2,
      what: 'both entries in the list',
    );
    expect(find.text(savedCardFirst), findsOneWidget);
    expect(find.text(savedCardSecond), findsOneWidget);
  });
}
