import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_box_row.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import 'device_walk_support.dart';

/// Shared by the two halves of the Settings restart test: the preview
/// points switch (decision Q5) is off on a new install, and what he sets
/// it to is still set after the app was killed and started again.
///
///     flutter test integration_test/settings_restart_1_switch_test.dart -d <device> --no-uninstall
///     flutter test integration_test/settings_restart_2_verify_test.dart -d <device>
///
/// Start with the app not installed: the first half expects the switch as
/// a new install has it. The second half uninstalls the app. Neither
/// needs a particular day. See `device_walk_support.dart`.

final Finder pointsSwitch = find.byKey(
  const ValueKey<String>('fs-preview-points'),
);

/// "Points: preview, not official", above Today's boxes.
final Finder pointsNotice = find.byWidgetPredicate(
  (Widget widget) =>
      widget is FsLabelCaps && widget.text == previewPointsNotice,
);

bool switchIsOn(WidgetTester tester) =>
    tester.widget<Switch>(pointsSwitch).value;

/// The point value drawn on each of Today's boxes; null where none is. A new
/// man's first orders are rows too, and not boxes.
List<String?> shownPoints(WidgetTester tester) => tester
    .widgetList<FsBoxRow>(find.byType(FsBoxRow))
    .where((FsBoxRow row) {
      final key = row.key;
      return key is ValueKey<String> && key.value.startsWith('fs-box-');
    })
    .map((FsBoxRow row) => row.points)
    .toList();

String? pointsOf(WidgetTester tester, Finder box) =>
    tester.widget<FsBoxRow>(box).points;

/// What the real database file holds for the switch.
Future<bool> storedShowPoints(WidgetTester tester) =>
    storeOf(tester).settings.watchShowPreviewPoints().first;
