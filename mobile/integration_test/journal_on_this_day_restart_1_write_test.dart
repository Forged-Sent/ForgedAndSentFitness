import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_on_this_day_support.dart';
import 'journal_restart_support.dart';

/// First half: he writes an entry from the pen and saves it. On that day
/// nothing is brought back. See `journal_on_this_day_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an entry written; nothing of this day yet', (tester) async {
    await startAppOn(tester, const OnDayClock(writtenOn));
    await openJournalFromToday(tester);
    expect(onThisDayCard, findsNothing);

    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    await tester.enterText(fieldIn('fs-entry-box'), writtenWords);
    await tester.pumpAndSettle();
    await showForTap(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-save')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('fs-entry-save')));
    await leaveSavedCard(tester);
    await waitFor(
      tester,
      () => find
          .descendant(
            of: journalRows,
            matching: find.textContaining(writtenWords),
          )
          .evaluate()
          .isNotEmpty,
      what: 'the entry in the list',
    );
    expect(onThisDayCard, findsNothing);
  });
}
