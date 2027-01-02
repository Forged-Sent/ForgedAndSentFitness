import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart'
    show amenButton, devotionalBox, readToTheEnd, showDevotionalBox;

/// The line of grace on Today the day after a missed day (choice A of the
/// decision `2026-12-06-today-grace-reset`).
final Finder graceCard = find.byKey(const ValueKey<String>('fs-grace'));

/// First half of its device test. Run both on the same real day, starting
/// with the app not installed:
///
///     flutter test integration_test/today_grace_restart_1_read_test.dart -d <device> --no-uninstall
///     flutter test integration_test/today_grace_restart_2_missed_test.dart -d <device>
///
/// A new man sees no line of grace; he reads today's and says Amen. The
/// test runner then stops the app's process. The second half starts the app
/// two days later.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new man sees no line of grace, and reads today\'s', (
    tester,
  ) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    expect(graceCard, findsNothing);

    // Down to the boxes: the card would stand above them, and the list
    // builds only what is on the screen.
    await showDevotionalBox(tester);
    expect(graceCard, findsNothing);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    await readToTheEnd(tester);
    await tester.tap(amenButton);
    await waitFor(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after Amen was saved',
    );
    expect(
      await itemStored(tester, LocalDate.of(clock.now()), DayItems.devotional),
      isTrue,
    );
  });
}
