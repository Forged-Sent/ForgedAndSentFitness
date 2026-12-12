import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/device_walk_support.dart';

/// The audit that `integration_test/screens_audit_test.dart` runs on a
/// device must be able to fail. These pages each have one of the faults it
/// looks for, and one has none.
void main() {
  setUp(() {
    auditFindings.clear();
    auditLooks = 0;
  });

  Future<void> show(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
    await tester.pumpAndSettle();
  }

  testWidgets('a page with nothing wrong has no findings', (tester) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      Column(
        children: <Widget>[
          const Text('Every word of this line fits on the page.'),
          ElevatedButton(onPressed: () {}, child: const Text('Save')),
          Semantics(
            button: true,
            label: 'Settings',
            onTap: () {},
            child: const SizedBox(width: 48, height: 48),
          ),
        ],
      ),
    );
    auditNow(tester, 'clean');
    expect(auditFindings, isEmpty);
    expect(auditLooks, 1);
    handle.dispose();
  });

  testWidgets('words cut short by a line limit are found', (tester) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      const SizedBox(
        width: 120,
        child: Text(
          'These words are far too many for one line of this width.',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
    auditNow(tester, 'ellipsis');
    expect(auditFindings, hasLength(1));
    expect(auditFindings.single, startsWith('ellipsis: cut off: "These words'));
    handle.dispose();
  });

  testWidgets('words in a box too low for them are found', (tester) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      const SizedBox(
        width: 120,
        height: 20,
        child: Text('Three lines of words in a box that has room for one.'),
      ),
    );
    auditNow(tester, 'low box');
    expect(auditFindings.single, startsWith('low box: cut off: "Three lines'));
    handle.dispose();
  });

  testWidgets('words that run off the side of the screen are found', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      const OverflowBox(
        maxWidth: 800,
        alignment: Alignment.centerLeft,
        // In the test font every letter is as wide as the text is high:
        // these words are wider than the screen and narrower than the
        // room they are given, so they are whole and partly off screen.
        child: Text('These words are wider than the screen.', softWrap: false),
      ),
    );
    auditNow(tester, 'wide');
    expect(auditFindings.single, startsWith('wide: off the side: "These'));
    handle.dispose();
  });

  testWidgets('one line of words wider than the box it is on screen in is '
      'found, though the box itself is on the screen', (tester) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      const Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: Text(
            'These words do not wrap and are wider than their box.',
            softWrap: false,
            overflow: TextOverflow.clip,
          ),
        ),
      ),
    );
    auditNow(tester, 'one line');
    expect(auditFindings.single, startsWith('one line: cut off: "These'));
    handle.dispose();
  });

  testWidgets('one line that does not wrap is found also when its box is '
      'tall enough for the same words wrapped', (tester) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      const Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          height: 300,
          child: Text(
            'These words do not wrap and are wider than their box.',
            softWrap: false,
            overflow: TextOverflow.clip,
          ),
        ),
      ),
    );
    auditNow(tester, 'tall box');
    expect(
      auditFindings.single,
      allOf(startsWith('tall box: cut off: "These'), contains('does not wrap')),
    );
    handle.dispose();
  });

  testWidgets('a row that overflows is found', (tester) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      const Row(
        children: <Widget>[
          SizedBox(width: 300, height: 10),
          SizedBox(width: 300, height: 10),
        ],
      ),
    );
    auditNow(tester, 'row');
    expect(auditFindings.single, startsWith('row: layout error: '));
    expect(auditFindings.single, contains('overflowed'));
    handle.dispose();
  });

  testWidgets('a button and a text field with no name are found', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      Column(
        children: <Widget>[
          InkWell(onTap: () {}, child: const SizedBox(width: 48, height: 48)),
          const SizedBox(width: 200, child: TextField()),
        ],
      ),
    );
    auditNow(tester, 'nameless');
    expect(auditFindings, hasLength(2));
    expect(
      auditFindings,
      contains(startsWith('nameless: no name: a control that takes a tap')),
    );
    expect(
      auditFindings,
      contains(startsWith('nameless: no name: a text field')),
    );
    handle.dispose();
  });

  testWidgets('a text field with words in it and no name is still found', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final words = TextEditingController(text: 'What he wrote is not a name.');
    addTearDown(words.dispose);
    await show(
      tester,
      SizedBox(width: 300, child: TextField(controller: words)),
    );
    auditNow(tester, 'filled');
    expect(auditFindings.single, startsWith('filled: no name: a text field'));
    handle.dispose();
  });

  testWidgets('a finding fails the test that asks for a clean audit', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await show(
      tester,
      InkWell(onTap: () {}, child: const SizedBox(width: 48, height: 48)),
    );
    auditNow(tester, 'nameless');
    expect(() => expectAuditClean(tester), throwsA(isA<TestFailure>()));
    handle.dispose();
  });
}
