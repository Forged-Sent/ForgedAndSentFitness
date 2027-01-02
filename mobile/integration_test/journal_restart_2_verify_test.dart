import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_view_model.dart';
import 'package:integration_test/integration_test.dart';

import 'journal_restart_support.dart';
import 'restart_support.dart';
import 'workout_restart_support.dart' show bringIntoView;

/// Second half of the journal's restart test. Run it after
/// `journal_restart_1_write_test` has written the entry and the app's
/// process has been stopped. See `journal_restart_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'after the app was killed and started again, the entry is in the journal',
    (tester) async {
      await startApp(tester);
      await openJournalFromToday(tester);

      // Exactly the one entry the first half wrote, and the journal does not
      // say it is unsaved.
      expect(restartEntryRows, findsOneWidget);
      expect(find.text(journalNotSavedNotice), findsNothing);

      // The review reconstructs the saved entry from this process's store.
      final review = find.byKey(const ValueKey('fs-journal-review-text'));
      await tester.ensureVisible(review);
      await tester.pumpAndSettle();
      await tester.tap(review.hitTestable());
      await tester.pumpAndSettle();
      final body = find.byKey(const ValueKey('fs-journal-text-review'));
      expect(body, findsOneWidget);
      final words = find.descendant(
        of: body,
        matching: find.text(restartEntryWords),
      );
      for (var i = 0; i < 50 && words.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.scrollUntilVisible(
        words,
        300,
        scrollable: find.descendant(
          of: body,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(words, findsOneWidget);
      expect(find.text(journalNotSavedNotice), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(body, findsNothing);
      expect(restartEntryRows, findsOneWidget);
      await tester.ensureVisible(restartEntryRows.first);
      await tester.pumpAndSettle();

      // Opened, it holds every word that was written. At the largest text
      // sizes the row reaches below the screen.
      await bringIntoView(tester, restartEntryRows.first);
      await tester.tap(restartEntryRows.first);
      await tester.pumpAndSettle();
      expect(openEntryWords(tester), restartEntryWords);
    },
  );
}
