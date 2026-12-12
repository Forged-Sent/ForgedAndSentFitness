import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart'
    show
        amenButton,
        devotionalBox,
        devotionalChecked,
        launchApp,
        readToTheEnd,
        showDevotionalBox;

/// A database file that cannot be read, on a device, in one process:
///
///     flutter test integration_test/storage_failure_test.dart -d <device>
///
/// **Start with the app not installed,** and run it only on a simulator or
/// an emulator, or on a device whose app data may be lost: the test puts a
/// file that is not a database where the app keeps its own, and stops if a
/// database file is already there. It ends by uninstalling the app, which
/// removes that file. See `device_walk_support.dart`.
///
/// The app reads its database once before the first screen. With a file
/// it cannot read it still starts: on the build status page, which says
/// nothing is saved on this device and what to do. Today works and says
/// the same, and the file is left exactly as it was.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a database file that cannot be read: the app opens on the '
      'status page, says nothing is saved, and leaves the file as it was', (
    tester,
  ) async {
    // Where the app itself will look: its own folder, its own profile.
    final folder = await appDataDirectory();
    final ownerId = await loadOrCreateLocalProfileId(folder);
    final file = databaseFileFor(folder, ownerId);
    expect(
      file.existsSync(),
      isFalse,
      reason:
          'The app already has a database file on this device. This test '
          'would replace it. Uninstall the app and run the test again.',
    );
    await file.writeAsString('this is not a database. ' * 170, flush: true);
    final before = await file.readAsBytes();

    // As the launcher starts it, on the phone's own clock. Not startApp:
    // that waits for Today, and this start opens on the status page.
    await launchApp(tester);

    // It starts, on the status page, and says why and what to do.
    expect(find.byType(FoundationHomeScreen), findsOneWidget);
    expect(find.byType(TodayPage), findsNothing);
    expect(
      find.text(
        'Local storage could not be opened. Nothing is saved on this device.',
      ),
      findsOneWidget,
    );
    expect(find.text('Close the app and open it again.'), findsOneWidget);
    await deviceShot(tester, 'storage-failure-status');

    // Today works, and says the same.
    await tester.tap(tabNamed('Today'));
    await tester.pumpAndSettle();
    await waitForToday(tester);
    await showDevotionalBox(tester);
    expect(find.text(notSavedNotice), findsOneWidget);
    await deviceShot(tester, 'storage-failure-today');

    // The reading opens and says it too. Amen checks the box for now.
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    await readToTheEnd(tester);
    expect(find.text(notSavedNotice), findsOneWidget);
    await tester.tap(amenButton);
    await waitFor(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after Amen',
    );
    await showDevotionalBox(tester);
    await waitFor(
      tester,
      () => devotionalChecked(tester),
      what: 'the devotional box to be checked',
    );

    // The file is as it was: not written to, not replaced, not removed.
    expect(await file.readAsBytes(), before);
    final beside = folder
        .listSync()
        .whereType<File>()
        .map((File f) => f.uri.pathSegments.last)
        .where((String name) => name.startsWith('forged_'))
        .toList();
    expect(beside, <String>[file.uri.pathSegments.last]);
  });
}
