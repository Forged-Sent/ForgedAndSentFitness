import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/main.dart' as app;
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_view_model.dart';

/// Shared by the two halves of the restart test (P05 acceptance 6:
/// complete, kill, relaunch, on the Android emulator).
///
/// A test cannot outlive the app it runs in, so the test is two files, run
/// one after the other with the app's process stopped in between. Each
/// starts the real app: `main()`, the real SQLite file in the app's own
/// folder, the phone's own clock.
///
///     flutter test integration_test/restart_1_complete_test.dart -d <device> --no-uninstall
///     flutter test integration_test/restart_2_verify_test.dart -d <device>
///
/// `--no-uninstall` on the first keeps the app and its data on the device;
/// the test runner stops the app's process when the run ends. The second
/// installs over it, starts a new process, and checks what that process
/// finds. It uninstalls the app afterwards.
///
/// Both must run on the same local day: a box checked before midnight is,
/// correctly, not checked on the next day.

final Finder devotionalBox = find.byKey(
  const ValueKey<String>('fs-box-t_devo'),
);
final Finder amenButton = find.byKey(const ValueKey<String>('fs-amen'));

Finder scrollableOf(Type page) =>
    find.descendant(of: find.byType(page), matching: find.byType(Scrollable));

/// Starts the app as the launcher does, on [clock] if one is given, and
/// lets its first frames settle. It does not wait for any page.
///
/// With no [clock] it is `main()`, which is `startApp()` with the phone's
/// own clock, and with an agreement to the current terms kept on the
/// phone first (`termsAgreedForStart` in `main.dart`). A test clock is refused by a release build (`clockForStart`
/// in `main.dart`); these tests run in debug mode.
///
/// **Every device test starts the app here,** or in
/// `startAppOnLiftingDay` (`workout_restart_support.dart`), or, for the
/// older build of the upgrade test, in `startOlderAppOnLiftingDay`
/// (`upgrade_support.dart`). [startApp] here and `startAppOn` in
/// `device_walk_support.dart` call this. So whatever must happen before
/// the app starts in every device test is written once in each of those
/// three, and `test/device_walk/app_start_test.dart` fails if a test
/// starts the app anywhere else.
Future<void> launchApp(
  WidgetTester tester, {
  Clock? clock,
  bool termsAgreed = true,
}) async {
  // Unless [termsAgreed] is false, as in the terms tests, the phone holds
  // an agreement to the current terms (S4a slice 2's seam), so the
  // first-launch terms page does not stand before Today.
  await app.startApp(testClock: clock, testTermsAgreed: termsAgreed);
  await tester.pumpAndSettle();
}

/// Starts the app as the launcher does and waits for Today to have its
/// day.
///
/// It asks the page's own state, not the screen. At the phone's default
/// text size the boxes are on screen as soon as the day is loaded. At a
/// large text size they start below the foot of the screen, where the
/// page has not built them yet, and "a box is on screen" never came true
/// (seen on 2026-12-09 on an iPhone simulator at its largest text size).
Future<void> startApp(WidgetTester tester) async {
  await launchApp(tester);
  bool loaded() {
    final app = find.byType(MaterialApp);
    if (app.evaluate().isEmpty) return false;
    return ProviderScope.containerOf(
      tester.element(app),
    ).read(todayViewModelProvider).hasValue;
  }

  for (var i = 0; i < 100 && !loaded(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(TodayPage), findsOneWidget);
  expect(loaded(), isTrue, reason: 'Today did not load its day.');
}

/// Waits, for up to ten seconds, until [reached] is true, and fails saying
/// [what] was waited for if it never is.
///
/// For whatever follows a tap that saves. The app writes to its database
/// first and acts on the answer afterwards: Amen goes back to Today only
/// once the completion is stored, and a box changes only when the stored
/// day is read again. `pumpAndSettle` waits for frames, not for the
/// database, so on its own it can return before either has happened.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() reached, {
  required String what,
}) async {
  for (var i = 0; i < 100 && !reached(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (!reached()) fail('Waited ten seconds for $what.');
  await tester.pumpAndSettle();
}

/// Leaves a page by its own "Back" button, at the top of the page.
///
/// `tester.pageBack()` looks for a Material or Cupertino back button, and
/// the app has neither, so it fails here.
Future<void> goBack(WidgetTester tester) async {
  final back = find.byWidgetPredicate(
    (Widget widget) => widget is FsButton && widget.label == '‹ Back',
  );
  await tester.ensureVisible(back);
  await tester.pumpAndSettle();
  await tester.tap(back);
  await tester.pumpAndSettle();
}

Future<void> showDevotionalBox(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    devotionalBox,
    120,
    scrollable: scrollableOf(TodayPage).first,
  );
  await tester.pumpAndSettle();
}

bool devotionalChecked(WidgetTester tester) =>
    tester.widget<FsBoxRow>(devotionalBox).checked;

/// Scrolls the reading down with a finger until Amen has a tap to offer,
/// then brings Amen onto the screen.
///
/// The last step is for iOS. Android stops a drag at the end of the page,
/// so Amen is on screen when it unlocks. iOS lets a drag pass the end and
/// spring back: Amen unlocks while the page is past its end and can come to
/// rest below the screen, where a tap would miss it.
Future<void> readToTheEnd(WidgetTester tester) async {
  final reading = scrollableOf(DevotionalPage).first;
  for (var i = 0; i < 30; i++) {
    final button = amenButton.evaluate().isEmpty
        ? null
        : tester.widget<FsButton>(amenButton);
    if (button != null && button.onPressed != null) {
      await tester.ensureVisible(amenButton);
      await tester.pumpAndSettle();
      return;
    }
    await tester.drag(reading, const Offset(0, -400));
    await tester.pumpAndSettle();
  }
  fail('The end of the reading was never reached.');
}
