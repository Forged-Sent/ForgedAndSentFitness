import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/workout_restart_support.dart'
    show bringIntoView, reachAtLargerText;

/// The device tests bring a row or a button onto the screen before they
/// tap or read it, only where the phone's text is larger than its default
/// size: there a page can be taller than the screen, and a lazy list
/// builds only what is on the screen. These host tests hold the two
/// helpers that do it to what they promise, on a list of forty rows 100
/// points high in a window of 375 by 667 points (an iPhone SE).
void main() {
  Future<ScrollController> show(
    WidgetTester tester, {
    required double textScale,
    Duration loading = Duration.zero,
    double offset = 0,
    int? target,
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
          body: _Page(controller: controller, loading: loading, target: target),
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
      final controller = await show(tester, textScale: 1.0, target: 30);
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
        target: 30,
      );
      expect(find.byType(Scrollable), findsNothing);
      await reachAtLargerText(tester, row(30), page: _Page, what: 'row 30');
      expect(row(30), findsOneWidget);
      expect(whollyOnScreen(tester, row(30)), isTrue);
    });

    testWidgets('with fromTop, finds a row above the screen', (tester) async {
      final controller = await show(
        tester,
        textScale: 3.12,
        offset: 3000,
        target: 5,
      );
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
      await show(tester, textScale: 3.12, offset: 2800, target: 3);
      await reachAtLargerText(tester, row(3), page: _Page, what: 'row 3');
      expect(whollyOnScreen(tester, row(3)), isTrue);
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
  });
}

/// A page with a list of forty rows, 100 points high, in a window of 667
/// points: a Column with no list while it is [loading], as a page that
/// is still reading its data. Row [target], when given, is the only row
/// with a key the helpers look for; every row has its own key.
class _Page extends StatefulWidget {
  const _Page({required this.controller, required this.loading, this.target});

  final ScrollController controller;
  final Duration loading;
  final int? target;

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
    return ListView.builder(
      controller: widget.controller,
      padding: EdgeInsets.zero,
      itemCount: 40,
      itemExtent: 100,
      itemBuilder: (BuildContext context, int i) =>
          SizedBox(key: ValueKey<String>('row-$i'), child: Text('Row $i')),
    );
  }
}
