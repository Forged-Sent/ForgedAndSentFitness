import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/design/fs_tokens.dart';

import '../support/fs_test_support.dart';

/// The page titles at the largest text sizes (record
/// `2026-12-11-page-titles-that-break-inside-a-word`, choice A): every title
/// stays in whole words; where one word is wider than the room, the whole
/// title is drawn smaller, just enough for that word to fit. At the default
/// size nothing changes.
///
/// Each title is the one its tab or page shows; Today's is drawn in the
/// header's large layout.
const _titles = <(String, bool)>[
  ('Today’s Mission', true),
  ('Train', false),
  ('Fuel', false),
  ('Walk', false),
  ('Standings', false),
  ('Rally', false),
  ('Settings', false),
  ('My journal', false),
];

/// The three iPhones the record names, in logical pixels.
const _phones = <(String, Size)>[
  ('iPhone SE (3rd generation)', Size(375, 667)),
  ('iPhone 17', Size(402, 874)),
  ('iPhone 18 Pro Max', Size(440, 956)),
];

Future<void> _pumpHeader(
  WidgetTester tester, {
  required String title,
  required bool large,
  required Size size,
  required double scale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: FsTheme.dark,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: FsHeroHeader(kicker: 'Kicker', title: title, large: large),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The title's own paragraph in the header.
RenderParagraph _titleParagraph(WidgetTester tester, String title) {
  final finder = find.descendant(
    of: find.byType(FsHeroHeader),
    matching: find.text(title.toUpperCase()),
  );
  expect(finder, findsOneWidget);
  return tester.renderObject<RenderParagraph>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  );
}

/// The right edge of the room the header gives its title: the screen's
/// width less the page margin.
double _roomRight(WidgetTester tester) =>
    tester.view.physicalSize.width / tester.view.devicePixelRatio -
    FsSpacing.page;

/// No word of [text] is broken across two lines in [paragraph]: each
/// word's boxes all sit on one line.
void _expectWholeWords(
  RenderParagraph paragraph,
  String text, {
  required double maxRight,
}) {
  for (final match in RegExp(r'\S+').allMatches(text)) {
    // Line-height boxes, so runs of one line share one top.
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: match.start, extentOffset: match.end),
      boxHeightStyle: BoxHeightStyle.max,
    );
    final lines = boxes.map((b) => b.top.round()).toSet();
    expect(
      lines,
      hasLength(1),
      reason: '"${match.group(0)}" is broken across ${lines.length} lines',
    );
    // And it is drawn inside the room the header gives the title, after any
    // scaling: no word runs past the page's edge.
    for (final box in boxes) {
      final right = paragraph.localToGlobal(Offset(box.right, box.top)).dx;
      expect(
        right,
        lessThanOrEqualTo(maxRight + 0.5),
        reason: '"${match.group(0)}" reaches $right, past $maxRight',
      );
    }
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('visible hero actions have 48 point tap targets', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tapped = <FsHeroActionKind>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: FsTheme.dark,
        home: FsHeroActionScope(
          onSearch: (_) => tapped.add(FsHeroActionKind.search),
          child: Scaffold(
            body: FsHeroHeader(
              title: 'Today',
              kicker: 'Kicker',
              actions: [
                const FsHeroAction(FsHeroActionKind.search, label: 'Search'),
                for (final kind in FsHeroActionKind.values.skip(1))
                  FsHeroAction(
                    kind,
                    label: kind.name,
                    onPressed: () => tapped.add(kind),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final semantics = tester.ensureSemantics();
    try {
      expect(tester, meetsGuideline(androidTapTargetGuideline));
      for (final kind in FsHeroActionKind.values) {
        final target = find.byKey(ValueKey<String>('fs-hero-${kind.name}'));
        final rect = tester.getRect(target);
        await tester.tapAt(rect.topLeft + const Offset(1, 1));
        expect(tapped.last, kind);
        await tester.tapAt(rect.bottomRight - const Offset(1, 1));
        expect(tapped.last, kind);
      }
      expect(tapped, hasLength(FsHeroActionKind.values.length * 2));
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  for (final (phone, size) in _phones) {
    for (final (title, large) in _titles) {
      testWidgets('"$title" stays in whole words at 3.12 times on $phone', (
        tester,
      ) async {
        await _pumpHeader(
          tester,
          title: title,
          large: large,
          size: size,
          scale: 3.12,
        );
        _expectWholeWords(
          _titleParagraph(tester, title),
          title.toUpperCase(),
          maxRight: _roomRight(tester),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (title, large) in _titles) {
    testWidgets('"$title" is drawn as before at the default size: a plain '
        'title, nothing made smaller', (tester) async {
      await _pumpHeader(
        tester,
        title: title,
        large: large,
        size: const Size(390, 844),
        scale: 1,
      );
      final paragraph = find.text(title.toUpperCase());
      expect(
        find.ancestor(of: paragraph, matching: find.byType(FittedBox)),
        findsNothing,
      );
      _expectWholeWords(
        _titleParagraph(tester, title),
        title.toUpperCase(),
        maxRight: _roomRight(tester),
      );
    });
  }

  for (final (scale, fitted) in <(double, bool)>[(3.12, true), (1, false)]) {
    testWidgets('a screen reader hears the title once, as a heading, in its '
        'own words, drawn ${fitted ? 'smaller' : 'as it is'} at $scale '
        'times', (tester) async {
      await _pumpHeader(
        tester,
        title: 'Standings',
        large: false,
        size: const Size(375, 667),
        scale: scale,
      );
      final handle = tester.ensureSemantics();
      expect(
        find.ancestor(
          of: find.text('STANDINGS'),
          matching: find.byType(FittedBox),
        ),
        fitted ? findsOneWidget : findsNothing,
      );
      expect(find.bySemanticsLabel('Standings'), findsOneWidget);
      expect(find.bySemanticsLabel('STANDINGS'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Standings')),
        matchesSemantics(label: 'Standings', isHeader: true),
      );
      handle.dispose();
    });
  }
}
