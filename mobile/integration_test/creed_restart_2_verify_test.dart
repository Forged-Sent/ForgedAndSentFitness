import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:integration_test/integration_test.dart';

import 'creed_restart_support.dart';
import 'device_walk_support.dart';
import 'restart_support.dart';

/// Second half of the creed's restart test. Run it after
/// `creed_restart_1_write_test`, once the app's process has been stopped.
/// See `creed_restart_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the app was killed and started again, his creed and the '
      'checked box are there, and he can clear the box', (tester) async {
    await startApp(tester);
    final today = LocalDate.of(DateTime.now());
    expect(
      await itemStored(tester, today, DayItems.creed),
      isTrue,
      reason:
          'The box is not stored as checked. Run creed_restart_1_write_test '
          'first, with --no-uninstall, on the same day.',
    );
    expect(await ringDone(tester), 1);
    await openCreed(tester);
    expect(find.text('“$restartCreed”'), findsOneWidget);
    await showAndTap(tester, creedPart('undo'));
    await waitFor(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after the box was cleared',
    );
    expect(await ringDone(tester), 0);
    expect(await itemStored(tester, today, DayItems.creed), isFalse);
    expect(await storeOf(tester).settings.watchCreed().first, restartCreed);
    await tester.scrollUntilVisible(
      missionBox,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    expect(tester.widget<FsBoxRow>(missionBox).checked, isFalse);
  });
}
