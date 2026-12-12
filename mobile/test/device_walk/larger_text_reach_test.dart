import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/workout_restart_support.dart'
    show bringIntoView, expectNowhereOnList, reachAtLargerText;

/// The device tests bring a row or a button onto the screen before they
/// tap or read it, only where the phone's text is larger than its default
/// size: there a page can be taller than the screen, and a lazy list
/// builds only what is on the screen. These host tests hold the helpers
/// that do it, and the check that something is nowhere on such a list, to
/// what they promise: on a list of forty rows, 100 points high unless a
/// test says otherwise, in a window of 375 by 667 points (an iPhone SE).
void main() {
  Future<ScrollController> show(
    WidgetTester tester, {
    required double textScale,
    Duration loading = Duration.zero,
    double offset = 0,
    double extent = 100,
    double? window,
    int? tall,
  }) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = ScrollController(initialScrollOffset: offset);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _Page(
            controller: controller,
            loading: loading,
            extent: extent,
            window: window,
            tall: tall,
          ),
        ),
      ),
    );
    return controller;
  }

  Finder row(int i) => find.byKey(ValueKey<String>('row-$i'));

  /// The message of the test failure [search] ends with, or null if it
  /// ends without one.
  Future<String?> failureOf(Future<void> search) async {
    try {
      await search;
    } on TestFailure catch (failure) {
      return failure.message;
    }
    return null;
  }

  /// Whether every point of [finder]'s widget is inside the window.
  bool whollyOnScreen(WidgetTester tester, Finder finder) {
    final box = tester.getRect(finder);
    return box.top >= -0.5 && box.bottom <= 667.5;
  }

  group('reachAtLargerText', () {
    testWidgets('at the default size it does nothing at all', (tester) async {
      final controller = await show(tester, textScale: 1.0);
      await reachAtLargerText(tester, row(30), page: _Page, what: 'row 30');
      expect(controller.offset, 0);
      expect(row(30), findsNothing);
    });

    testWidgets('waits for a list that is still loading, then drags it '
        'until the row is built, and brings it whole into view', (
      tester,
    ) async {
      await show(
        tester,
        textScale: 3.12,
        loading: const Duration(milliseconds: 400),
      );
      expect(find.byType(Scrollable), findsNothing);
      await reachAtLargerText(tester, row(30), page: _Page, what: 'row 30');
      expect(row(30), findsOneWidget);
      expect(whollyOnScreen(tester, row(30)), isTrue);
    });

    testWidgets('with fromTop, finds a row above the screen', (tester) async {
      final controller = await show(tester, textScale: 3.12, offset: 3000);
      expect(row(5), findsNothing);
      await reachAtLargerText(
        tester,
        row(5),
        page: _Page,
        what: 'row 5',
        fromTop: true,
      );
      expect(row(5), findsOneWidget);
      expect(whollyOnScreen(tester, row(5)), isTrue);
      expect(controller.offset, lessThan(3000));
    });

    testWidgets('turns back at the end of the list, and so finds a row above '
        'the screen even without fromTop', (tester) async {
      await show(tester, textScale: 3.12, offset: 2800);
      await reachAtLargerText(tester, row(3), page: _Page, what: 'row 3');
      expect(whollyOnScreen(tester, row(3)), isTrue);
    });

    testWidgets('in a window shorter than one drag, finds a short row that '
        'drags of 200 points would pass over', (tester) async {
      // A window of 150 points over rows 40 high: row 4 is 160 to 200, so
      // the screens of drags of 200 (0 to 150, 200 to 350, ...) never
      // show it. Drags of half the window do.
      await show(tester, textScale: 3.12, extent: 40, window: 150);
      await reachAtLargerText(
        tester,
        row(4),
        page: _Page,
        what: 'row 4',
        steps: 4,
      );
      expect(row(4), findsOneWidget);
    });

    testWidgets('fails at the search, naming what it looked for, when the '
        'drags run out', (tester) async {
      await show(tester, textScale: 3.12);
      final failure = await failureOf(
        reachAtLargerText(
          tester,
          row(99),
          page: _Page,
          what: 'row 99',
          steps: 8,
        ),
      );
      expect(failure, allOf(contains('row 99'), contains('8 drags')));
    });

    testWidgets('fails, naming what it looked for, when the page never has '
        'a list', (tester) async {
      await show(tester, textScale: 3.12, loading: const Duration(seconds: 30));
      final failure = await failureOf(
        reachAtLargerText(tester, row(3), page: _Page, what: 'row 3'),
      );
      expect(failure, allOf(contains('row 3'), contains('no list')));
      // The loading timer of the page, still pending, ends with the test.
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('bringIntoView', () {
    testWidgets('at the default size it does nothing at all', (tester) async {
      final controller = await show(tester, textScale: 1.0, offset: 650);
      await bringIntoView(tester, row(6));
      expect(controller.offset, 650);
    });

    testWidgets('brings a row partly below the screen whole into view', (
      tester,
    ) async {
      // Row 6 is 600 to 700: its foot is below the window's 667.
      await show(tester, textScale: 3.12);
      expect(whollyOnScreen(tester, row(6)), isFalse);
      await bringIntoView(tester, row(6));
      expect(whollyOnScreen(tester, row(6)), isTrue);
    });

    testWidgets('brings a row partly above the screen whole into view', (
      tester,
    ) async {
      // Row 6 is 600 to 700; the list starts at 650, so its top half is
      // above the window, and a tap at its middle would land on the edge.
      await show(tester, textScale: 3.12, offset: 650);
      expect(row(6), findsOneWidget);
      expect(whollyOnScreen(tester, row(6)), isFalse);
      await bringIntoView(tester, row(6));
      expect(whollyOnScreen(tester, row(6)), isTrue);
    });

    testWidgets('leaves the list where it is when the row is whole on the '
        'screen', (tester) async {
      final controller = await show(tester, textScale: 3.12, offset: 250);
      await bringIntoView(tester, row(4));
      expect(controller.offset, 250);
    });

    testWidgets('brings a row taller than the window in with its top at the '
        'top of the window', (tester) async {
      // Row 6 is 600 to 1500, taller than the window; the list starts at
      // 700, so its top is above the window.
      await show(tester, textScale: 3.12, offset: 700, tall: 6);
      await bringIntoView(tester, row(6));
      expect(tester.getRect(row(6)).top, moreOrLessEquals(0, epsilon: 0.5));
    });
  });

  group('expectNowhereOnList', () {
    testWidgets('at the default size it is findsNothing where the list '
        'stands, as before', (tester) async {
      final controller = await show(tester, textScale: 1.0);
      // Row 30 is far below the screen and not built: not seen, as before.
      await expectNowhereOnList(tester, row(30), page: _Page, what: 'row 30');
      expect(controller.offset, 0);
      // Row 2 is on the screen.
      expect(
        await failureOf(
          expectNowhereOnList(tester, row(2), page: _Page, what: 'row 2'),
        ),
        isNotNull,
      );
      expect(controller.offset, 0);
    });

    testWidgets('at a larger size it finds a row anywhere on the list, and '
        'names it', (tester) async {
      await show(tester, textScale: 3.12, offset: 1200);
      final below = await failureOf(
        expectNowhereOnList(tester, row(35), page: _Page, what: 'row 35'),
      );
      expect(below, contains('row 35'));
      final above = await failureOf(
        expectNowhereOnList(tester, row(1), page: _Page, what: 'row 1'),
      );
      expect(above, contains('row 1'));
    });

    testWidgets('at a larger size it passes where nothing matches, and puts '
        'the list back where it stood', (tester) async {
      final controller = await show(tester, textScale: 3.12, offset: 1200);
      await expectNowhereOnList(tester, row(99), page: _Page, what: 'row 99');
      expect(controller.offset, 1200);
    });

    testWidgets('in a window shorter than 200 points, it still sees every '
        'row', (tester) async {
      await show(tester, textScale: 3.12, extent: 40, window: 150);
      expect(
        await failureOf(
          expectNowhereOnList(tester, row(4), page: _Page, what: 'row 4'),
        ),
        contains('row 4'),
      );
    });
  });
}

/// A page with a list of forty rows, [extent] points high, with row
/// [tall], when given, 900 points high, in a window of [window] points, or
/// of the whole screen: a Column with no list while it is [loading], as a
/// page that is still reading its data. Each row has the key `row-<i>`.
class _Page extends StatefulWidget {
  const _Page({
    required this.controller,
    required this.loading,
    required this.extent,
    this.window,
    this.tall,
  });

  final ScrollController controller;
  final Duration loading;
  final double extent;
  final double? window;
  final int? tall;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late bool _loading = widget.loading > Duration.zero;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (_loading) {
      _timer = Timer(widget.loading, () => setState(() => _loading = false));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Column(children: <Widget>[Text('Loading')]);
    }
    final list = ListView.builder(
      controller: widget.controller,
      padding: EdgeInsets.zero,
      itemCount: 40,
      itemBuilder: (BuildContext context, int i) => SizedBox(
        key: ValueKey<String>('row-$i'),
        height: i == widget.tall ? 900 : widget.extent,
        child: Text('Row $i'),
      ),
    );
    final window = widget.window;
    if (window == null) return list;
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(height: window, child: list),
    );
  }
}
