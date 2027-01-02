import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/design/fs_progress_ring.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_view_model.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';

import 'restart_support.dart' show goBack, launchApp;
import 'workout_restart_support.dart' show reachAtLargerText;

/// Shared by the device tests that walk the built screens of S0 to S3 the
/// way a man uses them (added 2026-12-09, for a run on an iPhone
/// simulator). Each test starts the real app: its own `startApp`, through
/// `launchApp` in `restart_support.dart`, and the real SQLite file in the
/// app's own folder.
///
/// **One test per file, one process per file.** A test that checks what is
/// kept is two files, run one after the other with the app's process
/// stopped in between, like the restart tests beside these:
///
///     flutter test integration_test/<name>_1_..._test.dart -d <device> --no-uninstall
///     flutter test integration_test/<name>_2_..._test.dart -d <device>
///
/// Start each set with the app not installed, and run a set on one real
/// day. The last file of a set uninstalls the app, with everything it has
/// saved, so run these only on a simulator or an emulator, or on a device
/// whose app data may be lost.
///
/// **The clock.** A test that needs a lifting day, or the day after one,
/// starts the app on the phone's clock moved forward by whole days
/// ([LaterDayClock]). The clock still runs. A release build refuses any
/// clock but the phone's (`clockForStart` in `main.dart`); these tests run
/// in debug mode.
///
/// **Midnight.** A clock moved by whole days still reads the phone's
/// clock at every look, so a test that starts on a lifting day must also
/// end before the phone's own midnight, like a set: do not start one in
/// the last minutes of a day.
///
/// **A hand from outside the app.** A test cannot change the phone's own
/// settings or take a picture of the phone's screen. Where it needs
/// either, it prints a line and waits:
///
///     DEVICE DO: appearance dark      xcrun simctl ui <device> appearance dark
///     DEVICE DO: appearance light     xcrun simctl ui <device> appearance light
///     DEVICE SHOT: <name>             xcrun simctl io <device> screenshot <name>.png
///
/// A picture is only a record for a person to look at: no test depends on
/// one being taken.

/// The phone's clock, moved forward by whole days to the next lifting day
/// (Monday, Wednesday or Friday; today counts) and then [daysLater] more.
///
/// With `daysLater: 0` it is the same day `NextLiftingDayClock` in
/// `workout_restart_support.dart` gives. Two processes of one set, run on
/// the same real day, agree on the lifting day, so `daysLater: 1` in the
/// second is the day after the first's.
class LaterDayClock implements Clock {
  LaterDayClock({required int daysLater})
    : _days = _daysToLiftingDay() + daysLater;

  final int _days;

  static const Set<int> _liftingDays = <int>{
    DateTime.monday,
    DateTime.wednesday,
    DateTime.friday,
  };

  static int _daysToLiftingDay() {
    final today = LocalDate.of(DateTime.now());
    for (var days = 0; days < 7; days++) {
      if (_liftingDays.contains(today.addDays(days).weekday)) return days;
    }
    throw StateError('No lifting day in the next week.');
  }

  @override
  DateTime now() {
    final real = DateTime.now();
    // Calendar days, not 24-hour steps: the hour on the clock stays the
    // same across a daylight-saving change.
    return DateTime(
      real.year,
      real.month,
      real.day + _days,
      real.hour,
      real.minute,
      real.second,
      real.millisecond,
    );
  }
}

/// The phone's clock, moved forward by whole days to the next [weekday]
/// (`DateTime.tuesday` and so on; today counts), and then [daysLater]
/// more. Two processes of one set, run on the same real day, agree on the
/// day.
class OnWeekdayClock implements Clock {
  OnWeekdayClock(int weekday, {int daysLater = 0})
    : _days =
          (weekday - LocalDate.of(DateTime.now()).weekday + 7) % 7 + daysLater;

  final int _days;

  @override
  DateTime now() {
    final real = DateTime.now();
    return DateTime(
      real.year,
      real.month,
      real.day + _days,
      real.hour,
      real.minute,
      real.second,
      real.millisecond,
    );
  }
}

/// Starts the app on [clock] and waits for Today to have its day.
///
/// The app itself is started by `launchApp` in `restart_support.dart`,
/// where every device test starts it (see there).
Future<void> startAppOn(WidgetTester tester, Clock clock) async {
  await launchApp(tester, clock: clock);
  await waitForToday(tester);
}

/// Waits until Today is on screen and has loaded its day.
///
/// It asks the page's own state, not the screen: at a large text size the
/// boxes start below the foot of the screen, where a page has not built
/// them yet, so "a box is on screen" would never come true.
Future<void> waitForToday(WidgetTester tester) async {
  bool loaded() {
    final app = find.byType(MaterialApp);
    if (app.evaluate().isEmpty) return false;
    return ProviderScope.containerOf(
      tester.element(app),
    ).read(todayViewModelProvider).hasValue;
  }

  await waitFor(tester, loaded, what: 'Today to load its day');
  expect(find.byType(TodayPage), findsOneWidget);
}

/// The app's own store: the real database file.
LocalStore storeOf(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(MaterialApp)),
).read(localStoreProvider);

/// Whether [item] ('devotional', 'workout') is done on [day] in the real
/// database file.
Future<bool> itemStored(WidgetTester tester, LocalDate day, String item) async {
  final store = storeOf(tester);
  final record = await store.days.watchDay(store.ownerId, day).first;
  return record.isDone(item);
}

/// The workout the real database file holds for [day], or null.
Future<WorkoutSession?> sessionOn(WidgetTester tester, LocalDate day) {
  final store = storeOf(tester);
  return store.workouts.watchSession(store.ownerId, day).first;
}

/// The header of the page on screen. The page must be at its top: a
/// page builds its header only while it is on or near the screen. See
/// [todaysHeader].
FsHeroHeader heroOf(WidgetTester tester) =>
    tester.widget<FsHeroHeader>(find.byType(FsHeroHeader));

/// Drags the page [scrollable] back down to its top, as a finger does.
Future<void> dragToTop(WidgetTester tester, Finder scrollable) async {
  final position = tester.state<ScrollableState>(scrollable.first).position;
  for (var i = 0; i < 60 && position.pixels > 0.5; i++) {
    await tester.drag(scrollable.first, const Offset(0, 500));
    await tester.pumpAndSettle();
  }
  expect(position.pixels, lessThanOrEqualTo(0.5));
}

/// Leaves [page] by its own "Back" button, which is at the top of the
/// page: the page is brought to its top first, because a page builds its
/// top bar only while that is on or near the screen.
Future<void> backFrom(WidgetTester tester, Type page) async {
  await dragToTop(
    tester,
    find.descendant(of: find.byType(page), matching: find.byType(Scrollable)),
  );
  await goBack(tester);
}

/// Today, back at its top, where its header and round buttons are.
Future<void> topOfToday(WidgetTester tester) => dragToTop(
  tester,
  find.descendant(
    of: find.byType(TodayPage),
    matching: find.byType(Scrollable),
  ),
);

/// How many of today's boxes the ring on Today counts as done. Brings
/// Today to its top first. At the largest text sizes the header is taller
/// than the screen and the ring below it is not built there, so Today is
/// then scrolled down until it is; at the default size it is not scrolled.
Future<int> ringDone(WidgetTester tester) async {
  await topOfToday(tester);
  final ring = find.byType(FsProgressRing);
  await reachAtLargerText(
    tester,
    ring,
    page: TodayPage,
    what: 'the ring on Today',
    bring: false,
  );
  return tester.widget<FsProgressRing>(ring).done;
}

/// "1 of 2": the count beside [label] ("Spirit", "Body", "Brotherhood")
/// in the dark panel under Today's header. Brings Today to its top first.
/// At larger text sizes the header can be taller than the screen and the
/// panel below it is not built there, so Today is then scrolled down until
/// the line is; at the default size it is not scrolled.
Future<String> panelCount(WidgetTester tester, String label) async {
  await topOfToday(tester);
  await reachAtLargerText(
    tester,
    find.byWidgetPredicate(
      (Widget widget) => widget is FsLabelCaps && widget.text == label,
    ),
    page: TodayPage,
    what: 'the line "$label" in Today\'s panel',
    bring: false,
  );
  final lines = tester
      .widgetList<FsLabelCaps>(find.byType(FsLabelCaps))
      .map((FsLabelCaps line) => line.text)
      .toList();
  final at = lines.indexOf(label);
  expect(at, isNonNegative, reason: 'There is no "$label" line on Today.');
  return lines[at + 1];
}

/// Today's header: the date, the streak line, the title. Brings Today to
/// its top first.
Future<FsHeroHeader> todaysHeader(WidgetTester tester) async {
  await topOfToday(tester);
  return heroOf(tester);
}

/// A round button in Today's header: `profile`, `journal`.
Finder heroButton(String kind) => find.byKey(ValueKey<String>('fs-hero-$kind'));

Finder tabNamed(String label) =>
    find.byKey(ValueKey<String>('fs-tab-${label.toLowerCase()}'));

/// A button by the words on it, as the code writes them (the screen draws
/// some of them in capitals).
Finder buttonLabelled(String label) => find.byWidgetPredicate(
  (Widget widget) => widget is FsButton && widget.label == label,
);

/// Closes the dialog of a full day, if Today shows it: a test that checks
/// every box he can check goes on from Today as it is under the dialog. On
/// a day that is full it waits for the dialog to come; on any other it does
/// nothing.
Future<void> closeFullDayDialog(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final today = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  ).read(todayViewModelProvider).value;
  if (today == null || !today.fullDay) return;
  final close = find.byKey(const ValueKey<String>('fs-full-day-close'));
  await waitFor(
    tester,
    () => close.evaluate().isNotEmpty,
    what: 'the dialog of a full day',
  );
  await showAndTap(tester, close);
}

/// Brings [finder] to where a finger can reach it, and taps it.
Future<void> showAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Waits, for up to [seconds], until [reached] is true, and fails saying
/// [what] was waited for if it never is. For whatever follows a tap that
/// saves: on a device a save is real work on another thread.
Future<void> waitFor(
  WidgetTester tester,
  bool Function() reached, {
  required String what,
  int seconds = 10,
}) async {
  for (var i = 0; i < seconds * 10 && !reached(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (!reached()) fail('Waited $seconds seconds for $what.');
  await tester.pumpAndSettle();
}

/// Asks whoever runs the test for a picture of the phone's screen, and
/// gives them a moment to take it. See the top of this file.
Future<void> deviceShot(WidgetTester tester, String name) async {
  // ignore: avoid_print
  print('DEVICE SHOT: $name');
  await tester.pump(const Duration(milliseconds: 1800));
}

/// Asks whoever runs the test to change something on the phone itself.
void deviceDo(String what) {
  // ignore: avoid_print
  print('DEVICE DO: $what');
}

// ---------------------------------------------------------------------------
// The audit: is anything cut off, and does every control have a name?
// ---------------------------------------------------------------------------

/// What the audits of one test run found, in the order found. Each line
/// starts with the name of the screen.
final List<String> auditFindings = <String>[];

/// How many screens (and scroll positions of them) were looked at.
int auditLooks = 0;

/// Looks at what is on screen now, under the name [screen], and adds what
/// is wrong to [auditFindings]:
///
/// - **a layout error**, such as a row that overflowed (the yellow and
///   black stripes of a debug build);
/// - **text that is cut off**: fewer lines shown than the words need at
///   the width they were given, or a box lower than its words. This is
///   what an ellipsis, a line limit or a fixed height does when the text
///   size is turned up;
/// - **text that runs off the side of the screen**;
/// - **a control with no name**: a node of the semantics tree that takes a
///   tap, or is a button, a switch or a text field, and has no label,
///   tooltip or hint. What a field holds is its value, not its name: a
///   field with words in it and no label is still found. That tree is what
///   VoiceOver and TalkBack read. The test must have called
///   `ensureSemantics` first.
///
/// It looks only at what is drawn: pages of other tabs and pages under
/// the one on top are skipped.
void auditNow(WidgetTester tester, String screen) {
  auditLooks++;
  final problem = tester.takeException();
  if (problem != null) {
    _add(screen, 'layout error: ${_firstLine(problem.toString())}');
  }

  final view = tester.view;
  final width = view.physicalSize.width / view.devicePixelRatio;

  for (final element in find.byType(RichText).evaluate()) {
    final render = element.renderObject;
    if (render is! RenderParagraph || !render.attached || !render.hasSize) {
      continue;
    }
    final words = render.text.toPlainText().trim();
    if (words.isEmpty || render.size.isEmpty) continue;

    // The same words, the same style and scale, at the width the screen
    // gave them, with no limit on lines.
    final painter = TextPainter(
      text: render.text,
      textAlign: render.textAlign,
      textDirection: render.textDirection,
      textScaler: render.textScaler,
      locale: render.locale,
      strutStyle: render.strutStyle,
      textWidthBasis: render.textWidthBasis,
      textHeightBehavior: render.textHeightBehavior,
    )..layout(maxWidth: render.size.width + 1);
    final needed = painter.height;
    // Words that are told not to wrap are one line however wide the room
    // is: that line has to fit across it.
    var lineTooWide = false;
    if (!render.softWrap) {
      painter.layout();
      lineTooWide = painter.width > render.size.width + 1;
    }
    painter.dispose();
    if (lineTooWide) {
      _add(
        screen,
        'cut off: "${_short(words)}" does not wrap and is wider than the '
        '${render.size.width.toStringAsFixed(0)} points it is given',
      );
    } else if (needed > render.size.height + 1) {
      _add(
        screen,
        'cut off: "${_short(words)}" is given '
        '${render.size.height.toStringAsFixed(0)} points of height and '
        'needs ${needed.toStringAsFixed(0)}',
      );
    }

    // FittedBox and other transforms are followed by localToGlobal.
    final left = render.localToGlobal(Offset.zero).dx;
    final right = render.localToGlobal(Offset(render.size.width, 0)).dx;
    if (!_sideways(element) && (left < -1 || right > width + 1)) {
      _add(
        screen,
        'off the side: "${_short(words)}" spans '
        '${left.toStringAsFixed(0)} to ${right.toStringAsFixed(0)} on a '
        'screen ${width.toStringAsFixed(0)} wide',
      );
    }
  }

  for (final node in find.semantics.byPredicate((_) => true).evaluate()) {
    if (node.isInvisible || node.isMergedIntoParent) continue;
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    final control =
        data.hasAction(SemanticsAction.tap) ||
        flags.isButton ||
        flags.isTextField ||
        flags.isToggled != Tristate.none;
    if (!control) continue;
    final name = <String>[data.label, data.tooltip, data.hint].join(' ').trim();
    if (name.isEmpty) {
      final kind = flags.isTextField
          ? 'text field'
          : flags.isButton
          ? 'button'
          : 'control that takes a tap';
      _add(screen, 'no name: a $kind at ${_rect(node.rect)} has no name');
    }
  }
}

/// Audits a whole page: from its top to its end, one screen at a time,
/// and leaves it at its top again. [scrollable] is the page's own
/// scroller.
Future<void> auditPage(
  WidgetTester tester,
  String screen, {
  required Finder scrollable,
  bool shots = true,
}) async {
  await tester.pumpAndSettle();
  final position = tester.state<ScrollableState>(scrollable.first).position;
  position.jumpTo(0);
  await tester.pumpAndSettle();
  auditNow(tester, screen);
  if (shots) await deviceShot(tester, '$screen-top');
  for (var step = 0; step < 400; step++) {
    if (position.pixels >= position.maxScrollExtent - 0.5) break;
    final next = position.pixels + position.viewportDimension * 0.8;
    position.jumpTo(
      next > position.maxScrollExtent ? position.maxScrollExtent : next,
    );
    await tester.pumpAndSettle();
    auditNow(tester, screen);
  }
  expect(
    position.pixels,
    greaterThanOrEqualTo(position.maxScrollExtent - 0.5),
    reason: 'The audit of "$screen" did not reach the end of the page.',
  );
  if (shots && position.maxScrollExtent > 0) {
    await deviceShot(tester, '$screen-end');
  }
  position.jumpTo(0);
  await tester.pumpAndSettle();
}

/// Prints what the audits found and fails the test if they found
/// anything. The printed lines are the record.
void expectAuditClean(WidgetTester tester) {
  final problem = tester.takeException();
  if (problem != null) {
    _add('at the end', 'layout error: ${_firstLine(problem.toString())}');
  }
  final view = tester.view;
  final size = view.physicalSize / view.devicePixelRatio;
  final scale = tester.platformDispatcher.textScaleFactor;
  // ignore: avoid_print
  print(
    'DEVICE AUDIT: screen ${size.width.toStringAsFixed(0)} by '
    '${size.height.toStringAsFixed(0)} points, text size '
    '${scale.toStringAsFixed(2)} times the default, $auditLooks looks, '
    '${auditFindings.length} findings',
  );
  for (final finding in auditFindings) {
    // ignore: avoid_print
    print('DEVICE AUDIT FINDING: $finding');
  }
  expect(
    auditFindings,
    isEmpty,
    reason:
        'At text size ${scale.toStringAsFixed(2)} on a screen '
        '${size.width.toStringAsFixed(0)} by '
        '${size.height.toStringAsFixed(0)}:\n${auditFindings.join('\n')}',
  );
}

void _add(String screen, String finding) {
  final line = '$screen: $finding';
  if (!auditFindings.contains(line)) auditFindings.add(line);
}

/// True inside something that scrolls sideways: text there may start or
/// end off the screen.
bool _sideways(Element element) {
  var sideways = false;
  element.visitAncestorElements((Element ancestor) {
    final widget = ancestor.widget;
    if (widget is Scrollable &&
        axisDirectionToAxis(widget.axisDirection) == Axis.horizontal) {
      sideways = true;
      return false;
    }
    return true;
  });
  return sideways;
}

String _short(String words) {
  final one = words.replaceAll(RegExp(r'\s+'), ' ');
  return one.length <= 60 ? one : '${one.substring(0, 57)}...';
}

String _firstLine(String text) {
  final lines = text.split('\n').where((String l) => l.trim().isNotEmpty);
  final found = lines.firstWhere(
    (String l) => l.contains('overflowed') || l.contains('RenderFlex'),
    orElse: () => lines.isEmpty ? text : lines.first,
  );
  return _short(found.trim());
}

String _rect(Rect rect) =>
    '${rect.left.toStringAsFixed(0)},${rect.top.toStringAsFixed(0)} '
    '${rect.width.toStringAsFixed(0)}x${rect.height.toStringAsFixed(0)}';
