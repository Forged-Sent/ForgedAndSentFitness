import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_on_this_day_support.dart';
import 'journal_restart_support.dart';

/// Second half, the same day a year later: the Journal page names the day
/// and shows none of his words in the card; "Read it" opens the entry. See
/// `journal_on_this_day_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a year later: the date and "Read it", and a tap opens the '
      'entry', (tester) async {
    await startAppOn(tester, const OnDayClock(aYearLater));
    expect(find.textContaining('On this day'), findsNothing);
    await showAndTap(tester, find.byKey(const ValueKey<String>('fs-tab-walk')));
    await waitFor(
      tester,
      () => onThisDayCard.evaluate().isNotEmpty,
      what: 'the card above the list',
    );
    expect(
      find.text('On this day, one year ago, Mar 10, 2027'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: onThisDayCard,
        matching: find.textContaining('Written'),
      ),
      findsNothing,
    );
    // ignore: avoid_print
    print('DEVICE SHOT: on-this-day');
    await tester.pump(const Duration(seconds: 2));
    await showAndTap(tester, onThisDayRead);
    expect(
      tester.widget<EditableText>(fieldIn('fs-entry-box')).controller.text,
      writtenWords,
    );
  });
}
