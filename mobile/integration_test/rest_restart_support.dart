import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/storage/native_storage.dart';

import 'workout_restart_support.dart';

/// Shared by the two halves of the rest restart test: a rest that is
/// running when the app is killed is still running when it is started
/// again, and counts down to the same stored moment (FNS-004: "Time comes
/// from stored instants").
///
///     flutter test integration_test/rest_restart_1_start_test.dart -d <device> --no-uninstall
///     flutter test integration_test/rest_restart_2_verify_test.dart -d <device>
///
/// Start with the app not installed, and run the second half within ten
/// minutes of the first: the rest is ten minutes long, the most the timer
/// takes. The second half uninstalls the app. Both start the app on the
/// next lifting day. See `device_walk_support.dart`.
///
/// **The phone's prompt.** The first half starts the first rest of the
/// install, so the phone asks about notifications. The test needs no
/// answer and gives none. Whether the alert itself comes is
/// `rest_alert_test.dart`'s to prove, with a hand on the phone.

/// A file of the test's own, in the app's folder: the first half writes
/// the moment its rest ends, and the second half compares it with what a
/// new process reads from the database. Uninstalling the app removes it.
Future<File> restEndNote() async => File(
  '${(await appDataDirectory()).path}${Platform.pathSeparator}'
  'device_test_rest_end.txt',
);

final Finder restTime = find.byKey(const ValueKey<String>('fs-rest-time-0'));
final Finder restMore = find.byKey(const ValueKey<String>('fs-rest-more-0'));
final Finder restGo = find.byKey(const ValueKey<String>('fs-rest-go-0'));
final Finder restReset = find.byKey(const ValueKey<String>('fs-rest-reset-0'));

/// "9:41", or "GO".
String restShown(WidgetTester tester) => tester.widget<Text>(restTime).data!;

/// The seconds the rest timer shows as left.
int restLeft(WidgetTester tester) => clockSeconds(restShown(tester));

/// "Start", "Pause" or "Resume".
String restGoLabel(WidgetTester tester) =>
    tester.widget<FsButton>(restGo).label;

Future<void> pressRest(WidgetTester tester, Finder button) async {
  await showOnWorkoutPage(tester, button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}
