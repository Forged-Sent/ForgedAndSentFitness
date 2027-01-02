import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/today/presentation/creed_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import 'device_walk_support.dart';
import 'restart_support.dart';

/// Shared by the two halves of the creed's restart test (record
/// `2026-12-06-today-my-creed`, choice A): he writes his creed on the My
/// Mission box and checks it, the app is killed, and both are still there.
///
///     flutter test integration_test/creed_restart_1_write_test.dart -d <device> --no-uninstall
///     flutter test integration_test/creed_restart_2_verify_test.dart -d <device>
///
/// Start with the app not installed, and run both halves on one local day.
/// The second half uninstalls the app.

/// Made up for this test; nobody's creed.
const String restartCreed = 'Test creed: stand firm, act like men.';

final Finder missionBox = find.byKey(const ValueKey<String>('fs-box-t_motto'));

Finder creedPart(String name) => find.byKey(ValueKey<String>('fs-creed-$name'));

/// Opens the My Mission box from Today.
Future<void> openCreed(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    missionBox,
    120,
    scrollable: scrollableOf(TodayPage).first,
  );
  await tester.pumpAndSettle();
  await showAndTap(tester, missionBox);
  expect(find.byType(CreedPage), findsOneWidget);
}
