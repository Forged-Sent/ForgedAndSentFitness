import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_walk_support.dart';

/// Shared by the two device tests of the phone's own keyboard. Each is one
/// process:
///
///     flutter test integration_test/keyboard_journal_test.dart -d <device>
///     flutter test integration_test/keyboard_workout_test.dart -d <device>
///
/// Start with the app not installed; each ends by uninstalling the app.
/// See `device_walk_support.dart`.
///
/// **They need the phone's software keyboard.** A device test types
/// through the phone's own text input, and the keyboard opens as it does
/// for a finger. On an iPhone simulator it opens only while the
/// simulator's "Connect Hardware Keyboard" is off; with it on, the tests
/// stop and say that no keyboard opened. They prove where the page puts
/// things while the keyboard is open. They do not press its keys.

/// How much of the screen's foot the phone's keyboard covers, in points.
double keyboardHeight(WidgetTester tester) =>
    tester.view.viewInsets.bottom / tester.view.devicePixelRatio;

/// Waits for the phone's keyboard to open and for the page to settle
/// around it.
Future<void> waitForKeyboard(WidgetTester tester) async {
  await waitFor(
    tester,
    () => keyboardHeight(tester) > 100,
    what:
        'the phone’s own keyboard to open. On an iPhone simulator, turn '
        '"Connect Hardware Keyboard" off',
    seconds: 15,
  );
  await settleAroundKeyboard(tester);
}

/// The keyboard slides, and the page then moves what he is typing in
/// into view: both take a few frames of real time.
Future<void> settleAroundKeyboard(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
}

/// Where the text cursor of [field] is on the screen.
Rect caretOnScreen(WidgetTester tester, Finder field) {
  final state = tester.state<EditableTextState>(field);
  final RenderEditable editable = state.renderEditable;
  final caret = editable.getLocalRectForCaret(
    state.textEditingValue.selection.extent,
  );
  return MatrixUtils.transformRect(editable.getTransformTo(null), caret);
}

/// True when a tap at the middle of [finder] would land on it: it is on
/// the screen and nothing covers it.
bool tapLandsOn(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  final center = box.localToGlobal(box.size.center(Offset.zero));
  return tester.hitTestOnBinding(center).path.any((e) => e.target == box);
}
