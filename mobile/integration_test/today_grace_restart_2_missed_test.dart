import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/devotional/data/devotional_library.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/today/domain/grace.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart'
    show amenButton, devotionalBox, readToTheEnd, showDevotionalBox;
import 'today_grace_restart_1_read_test.dart' show graceCard;
import 'workout_restart_support.dart' show scrollableOf;

/// Second half, two days later with a day missed between: the line of grace
/// with its verse stands on Today, the streak line is as it was, and the
/// card goes once he has read today's. See
/// `today_grace_restart_1_read_test.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after a missed day: the line of grace, until he has read '
      'today\'s', (tester) async {
    await startAppOn(tester, LaterDayClock(daysLater: 2));
    expect((await todaysHeader(tester)).note, streakLine(0));
    await tester.scrollUntilVisible(
      graceCard,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    await tester.pumpAndSettle();
    expect(find.text(graceLine), findsOneWidget);
    final verse = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(devotionalLibraryProvider).requireValue.withVerse(graceReference)!;
    expect(find.textContaining(verse.bsbText), findsOneWidget);
    expect(find.text(ScriptureNotices.bsb), findsOneWidget);
    // ignore: avoid_print
    print('DEVICE SHOT: grace');
    await tester.pump(const Duration(seconds: 2));

    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    await readToTheEnd(tester);
    await tester.tap(amenButton);
    await waitFor(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after Amen was saved',
    );
    await closeFullDayDialog(tester);
    await topOfToday(tester);
    expect(graceCard, findsNothing);
    await showDevotionalBox(tester);
    expect(graceCard, findsNothing);
    await topOfToday(tester);
    expect((await todaysHeader(tester)).note, streakLine(1));
  });
}
