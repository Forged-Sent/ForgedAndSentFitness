import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'creed_restart_support.dart';
import 'device_walk_support.dart';
import 'journal_restart_support.dart' show fieldIn, showForTap;
import 'restart_support.dart';

/// First half of the creed's restart test. See `creed_restart_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('he writes his creed on the My Mission box, reads it and '
      'checks the box', (tester) async {
    await startApp(tester);
    expect(
      await storeOf(tester).settings.watchCreed().first,
      isNull,
      reason: 'A creed is already stored. Uninstall the app and run again.',
    );
    await openCreed(tester);
    await tester.enterText(fieldIn('fs-creed-box'), restartCreed);
    await tester.pumpAndSettle();
    await showForTap(tester, creedPart('save'));
    await tester.tap(creedPart('save'));
    await waitFor(
      tester,
      () => creedPart('words').evaluate().isNotEmpty,
      what: 'the creed to be saved',
    );
    expect(find.text('“$restartCreed”'), findsOneWidget);
    await deviceShot(tester, 'creed');
    await showAndTap(tester, creedPart('complete'));
    await waitFor(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after the box was checked',
    );
    expect(await ringDone(tester), 1);
    expect(
      await itemStored(tester, LocalDate.of(DateTime.now()), DayItems.creed),
      isTrue,
    );
    expect(find.byType(FsBoxRow), findsWidgets);
  });
}
