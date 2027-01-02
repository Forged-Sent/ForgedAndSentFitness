import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_dialog.dart';
import 'package:forged_and_sent/src/design/fs_scripture.dart';
import 'package:forged_and_sent/src/features/devotional/data/devotional_library.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';

const LocalDate _day = LocalDate(2026, 11, 10);

Finder get _open => find.byKey(const ValueKey<String>('fs-revisit'));
Finder get _openTop => find.byKey(const ValueKey<String>('fs-revisit-top'));
Finder _option(String name) => find.byKey(ValueKey<String>('fs-section-$name'));

VoidCallback _pressed(WidgetTester tester, Finder button) =>
    tester.widget<FsButton>(button).onPressed!;

FocusNode _buttonFocus(WidgetTester tester, Finder button) => Focus.of(
  tester.element(find.descendant(of: button, matching: find.byType(Text))),
);

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _openByKeyboard(WidgetTester tester) async {
  final previous = find.byKey(const ValueKey<String>('fs-read-verse-again'));
  await tester.ensureVisible(previous);
  await tester.pumpAndSettle();
  _buttonFocus(tester, previous).requestFocus();
  await tester.pumpAndSettle();
  await _key(tester, LogicalKeyboardKey.tab);
  expect(_buttonFocus(tester, _open).hasPrimaryFocus, isTrue);
  expect(_open.hitTestable(), findsOneWidget);
  await _key(tester, LogicalKeyboardKey.enter);
  expect(find.byType(FsDialog), findsOneWidget);
}

String _verse(WidgetTester tester) =>
    tester.widget<FsScripture>(find.byType(FsScripture)).text;

Future<AppHarness> _readToEnd(
  WidgetTester tester, {
  Size size = phone,
  double textScale = 1,
  DevotionalLibrary? library,
}) async {
  final app = await pumpApp(
    tester,
    size: size,
    textScale: textScale,
    library: library,
  );
  await openDevotional(tester);
  await scrollReaderToEnd(tester);
  return app;
}

Future<void> _jump(WidgetTester tester, String name, Finder opener) async {
  await tapVisible(tester, opener);
  await tapVisible(tester, _option(name));
  expect(find.byType(FsDialog), findsNothing);
}

void main() {
  setUpAll(loadAppFonts);

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('section menu appearance in ${mode.name}', (tester) async {
      await pumpApp(tester, themeMode: mode);
      await openDevotional(tester);
      await scrollReaderToEnd(tester);
      await tapVisible(tester, _open);
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/reading_sections_${mode.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }

  for (final beforeLayout in [true, false]) {
    testWidgets(
      'leaving the reading retires the menu beforeLayout=$beforeLayout',
      (tester) async {
        await _readToEnd(tester);
        final router = GoRouter.of(tester.element(find.byType(DevotionalPage)));
        final open = _pressed(tester, _open);
        open();
        if (!beforeLayout) {
          await tester.pumpAndSettle();
          expect(find.byType(FsDialog), findsOneWidget);
        }
        router.go(ShellDestinations.walkPath);
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog, skipOffstage: false), findsNothing);
        expect(find.byType(DevotionalPage), findsNothing);
        open();
        await tester.pumpAndSettle();
        expect(find.byType(FsDialog, skipOffstage: false), findsNothing);
      },
    );
  }

  testWidgets('offers nothing before the end and does not move or unlock', (
    tester,
  ) async {
    await pumpApp(tester);
    await openDevotional(tester);
    expect(_open.hitTestable(), findsNothing);
    expect(_openTop, findsNothing);

    _pressed(tester, _open)();
    await tester.pumpAndSettle();

    expect(find.byType(FsDialog), findsNothing);
    expect(readerPosition(tester).pixels, 0);
    expect(tester.widget<FsButton>(amenButton).onPressed, isNull);
  });

  testWidgets('revisits sections keeping the draft and translation', (
    tester,
  ) async {
    final app = await _readToEnd(tester);
    await tapVisible(tester, find.widgetWithText(FsButton, 'ESV'));
    final verse = _verse(tester);
    await scrollReaderToEnd(tester);
    await typeInto(tester, journalBox, 'A private draft.');

    await _jump(tester, 'inJesus', _open);
    expect(find.text('IN JESUS').hitTestable(), findsOneWidget);
    expect(_openTop, findsOneWidget);

    await _jump(tester, 'act', _open);
    expect(find.text('ACT').hitTestable(), findsOneWidget);

    await _jump(tester, 'prayer', _open);
    expect(find.text('OPEN IN PRAYER').hitTestable(), findsOneWidget);

    await _jump(tester, 'write', _openTop);
    expect(find.text('WRITE IT DOWN').hitTestable(), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester.widget<TextField>(journalBox).controller!.text,
      'A private draft.',
    );
    expect(_verse(tester), verse);
    expect(await app.savedEvents(tester, _day, DayItems.devotional), isEmpty);

    await relaunchApp(tester, app);
    await openDevotional(tester);
    expect(_openTop, findsNothing);
    expect(_open.hitTestable(), findsNothing);
    expect(readerPosition(tester).pixels, 0);
    expect(tester.widget<FsButton>(amenButton).onPressed, isNull);
  });

  testWidgets(
    'closing the section menu keeps a draft without reopening its keyboard',
    (tester) async {
      await _readToEnd(tester);
      await typeInto(tester, journalBox, 'An unfinished thought.');
      expect(tester.testTextInput.isVisible, isTrue);
      await tapVisible(tester, _open);
      await systemBack(tester);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester.widget<TextField>(journalBox).controller!.text,
        'An unfinished thought.',
      );
    },
  );

  for (final back in [false, true]) {
    testWidgets('section keyboard focus returns to the opener after '
        '${back ? "Back" : "Close"}', (tester) async {
      final app = await _readToEnd(tester);
      await _openByKeyboard(tester);
      final before = readerPosition(tester).pixels;
      if (back) {
        await systemBack(tester);
      } else {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await _key(tester, LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(_buttonFocus(tester, _option('close')).hasPrimaryFocus, isTrue);
        await _key(tester, LogicalKeyboardKey.enter);
      }
      expect(find.byType(FsDialog), findsNothing);
      expect(_buttonFocus(tester, _open).hasPrimaryFocus, isTrue);
      expect(_open.hitTestable(), findsOneWidget);
      expect(readerPosition(tester).pixels, before);
      expect(_openTop, findsNothing);
      expect(await app.savedEvents(tester, _day, DayItems.devotional), isEmpty);
    });
  }

  testWidgets('section keyboard wraps visibly in both directions at 3.12×', (
    tester,
  ) async {
    await _readToEnd(tester, size: const Size(320, 568), textScale: 3.12);
    await _openByKeyboard(tester);
    const order = [
      'prayer',
      'reading',
      'inJesus',
      'reflect',
      'act',
      'write',
      'close',
    ];
    expect(_option('close').hitTestable(), findsNothing);
    Future<void> tabTo(String name) async {
      await _key(tester, LogicalKeyboardKey.tab);
      final option = _option(name);
      expect(
        _buttonFocus(tester, option).hasPrimaryFocus,
        isTrue,
        reason: name,
      );
      expect(option.hitTestable(), findsOneWidget, reason: name);
    }

    for (final name in [...order, order.first]) {
      await tabTo(name);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    try {
      for (final name in [...order.reversed, order.last]) {
        await tabTo(name);
      }
    } finally {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }
    await tabTo('prayer');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.byType(FsDialog), findsNothing);
    expect(find.text('OPEN IN PRAYER').hitTestable(), findsOneWidget);
    expect(_openTop, findsOneWidget);
  });

  testWidgets('works on a narrow phone with very large text', (tester) async {
    await _readToEnd(tester, size: const Size(320, 568), textScale: 3.12);
    await _jump(tester, 'inJesus', _open);
    expect(find.text('IN JESUS').hitTestable(), findsOneWidget);
    await _jump(tester, 'act', _openTop);
    expect(find.text('ACT').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lists only the sections the reading has', (tester) async {
    final file =
        json.decode(File(DevotionalLibrary.devotionalsAsset).readAsStringSync())
            as Map<String, dynamic>;
    ((file['days'] as Map<String, dynamic>)[_day.monthDayKey]
            as Map<String, dynamic>)
        .remove('jesus');
    await _readToEnd(
      tester,
      library: DevotionalLibrary.fromJson(
        devotionals: json.encode(file),
        esvVerses: File(DevotionalLibrary.esvAsset).readAsStringSync(),
      ),
    );
    await tapVisible(tester, _open);
    expect(_option('inJesus'), findsNothing);
    for (final name in ['prayer', 'reading', 'reflect', 'act', 'write']) {
      expect(_option(name), findsOneWidget, reason: name);
    }
  });

  testWidgets('opens once, and a retained choice never pops the reading', (
    tester,
  ) async {
    await _readToEnd(tester);
    final open = _pressed(tester, _open);
    open();
    open();
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsOneWidget);
    final choose = _pressed(tester, _option('act'));
    final before = readerPosition(tester).pixels;

    await systemBack(tester);
    expect(find.byType(FsDialog), findsNothing);
    choose();
    await tester.pumpAndSettle();

    expect(find.byType(DevotionalPage), findsOneWidget);
    expect(readerPosition(tester).pixels, before);
    expect(_openTop, findsNothing);
  });

  testWidgets('midnight closes the open menu and keeps the reading', (
    tester,
  ) async {
    final app = await _readToEnd(tester);
    final open = _pressed(tester, _open);
    await tapVisible(tester, _open);

    app.clock.time = DateTime(2026, 11, 11, 0, 0, 5);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();

    expect(find.byType(FsDialog), findsNothing);
    expect(find.byType(DevotionalPage), findsOneWidget);
    await scrollReaderToEnd(tester);
    open();
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
  });

  testWidgets('a choice after midnight, before the timer, does not move', (
    tester,
  ) async {
    final app = await _readToEnd(tester);
    await tapVisible(tester, _open);
    final before = readerPosition(tester).pixels;

    app.clock.time = DateTime(2026, 11, 11, 0, 0, 5);
    await tester.tap(_option('prayer'));
    await tester.pumpAndSettle();

    expect(find.byType(FsDialog), findsNothing);
    expect(readerPosition(tester).pixels, before);
    expect(_openTop, findsNothing);
  });

  testWidgets('a replacement store closes the menu and refuses the old one', (
    tester,
  ) async {
    await _readToEnd(tester);
    final open = _pressed(tester, _open);
    await tapVisible(tester, _open);

    await pumpApp(tester, store: testStore());
    expect(find.byType(FsDialog), findsNothing);
    expect(find.byType(DevotionalPage), findsOneWidget);

    await scrollReaderToEnd(tester);
    open();
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
  });

  testWidgets('a retained button does nothing while covered or offstage', (
    tester,
  ) async {
    await _readToEnd(tester);
    final open = _pressed(tester, _open);
    final context = tester.element(find.byType(DevotionalPage));
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => const AlertDialog(title: Text('In front')),
      ),
    );
    await tester.pumpAndSettle();
    open();
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
    await systemBack(tester);

    await openTab(tester, 'Walk');
    open();
    await tester.pumpAndSettle();
    expect(find.byType(FsDialog), findsNothing);
  });
}
