import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/journal/domain/self_check.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_restart_support.dart';
import 'sabbath_self_check_restart_1_answer_test.dart'
    show selfCheckAnswer, selfCheckStart, selfCheckState;

/// Second half, after the app's process was stopped: the card still says it
/// is done, and the entry holds the question above his answer. See
/// `sabbath_self_check_restart_1_answer_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opened again the same day: done, and the entry is whole', (
    tester,
  ) async {
    await startAppOn(tester, OnWeekdayClock(DateTime.sunday));
    await showAndTap(tester, find.byKey(const ValueKey<String>('fs-tab-walk')));
    await waitFor(
      tester,
      () => selfCheckState.evaluate().isNotEmpty,
      what: 'the card on the Journal page',
    );
    expect(
      tester.widget<Text>(selfCheckState).data,
      'Done today. Saved to your journal.',
    );
    expect(selfCheckStart, findsNothing);
    // Read the same private entry from the completed card and its row.
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-self-check-read')),
    );
    await waitFor(
      tester,
      () => fieldIn('fs-entry-box').evaluate().isNotEmpty,
      what: 'the saved Sabbath answers',
    );
    expect(
      tester.widget<EditableText>(fieldIn('fs-entry-box')).controller.text,
      '${SelfCheck.questions.first}\n$selfCheckAnswer',
    );
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-close')),
    );
    await waitFor(
      tester,
      () => journalRows.evaluate().isNotEmpty,
      what: 'the journal after Close',
    );
    await showAndTap(tester, journalRows);
    expect(
      tester.widget<EditableText>(fieldIn('fs-entry-box')).controller.text,
      '${SelfCheck.questions.first}\n$selfCheckAnswer',
    );
  });
}
