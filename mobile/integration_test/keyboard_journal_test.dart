import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/write_it_down.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_restart_support.dart';
import 'keyboard_support.dart';
import 'restart_support.dart'
    show devotionalBox, scrollableOf, showDevotionalBox, startApp;

/// "Write it down" with the phone's own keyboard open. See
/// `keyboard_support.dart` for how this is run and what it needs.
///
/// He taps the box under the reading while "Save to my journal" is at the
/// foot of the page, where the keyboard is about to be. The page becomes
/// shorter, and keeps the button on it, under the box, where a tap lands.
/// When what he writes is too long for the box and the button to fit on
/// the page together, the line he is typing stays in view instead. The
/// save then keeps every word.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('with the phone’s keyboard open, "Save to my journal" stays '
      'on the page under the box; a long entry keeps the line being typed '
      'in view', (tester) async {
    await startApp(tester);
    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);

    final page = scrollableOf(DevotionalPage).first;
    final field = fieldIn('fs-journal-box');
    Rect pageRect() => tester.getRect(page);

    // The button at the very foot of the page, with no keyboard yet.
    await tester.scrollUntilVisible(journalSaveButton, 300, scrollable: page);
    await Scrollable.ensureVisible(
      tester.element(journalSaveButton),
      alignment: 1,
    );
    await tester.pumpAndSettle();
    expect(keyboardHeight(tester), 0);
    final footBefore = pageRect().bottom;
    expect(tester.getRect(journalSaveButton).bottom, closeTo(footBefore, 1));

    // He taps the box. The keyboard opens and the page is shorter by it.
    await tester.tap(field);
    await waitForKeyboard(tester);
    final keyboard = keyboardHeight(tester);
    final screen =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(pageRect().bottom, lessThan(footBefore - 100));
    expect(pageRect().bottom, lessThanOrEqualTo(screen - keyboard + 1));
    // ignore: avoid_print
    print(
      'DEVICE NOTE: the keyboard covers ${keyboard.toStringAsFixed(0)} '
      'points of a screen ${screen.toStringAsFixed(0)} high; the page is '
      '${pageRect().height.toStringAsFixed(0)} high while it is open',
    );

    // A few lines: the box and the button are both on the page, and a
    // tap on the button lands on it.
    await tester.enterText(field, 'Line one.\nLine two.\nLine three.');
    await settleAroundKeyboard(tester);
    await deviceShot(tester, 'keyboard-journal-short');
    final box = tester.getRect(
      find.byKey(const ValueKey<String>('fs-journal-box')),
    );
    final save = tester.getRect(journalSaveButton);
    expect(box.top, greaterThanOrEqualTo(pageRect().top - 1));
    expect(save.top, greaterThanOrEqualTo(box.bottom - 1));
    expect(save.bottom, lessThanOrEqualTo(pageRect().bottom + 1));
    expect(tapLandsOn(tester, journalSaveButton), isTrue);

    // A long entry: the box and the button no longer fit together, and
    // the line he is typing is the one kept in view.
    final long = <String>[
      for (var i = 1; i <= 40; i++) 'Line $i of a long entry.',
    ].join('\n');
    await tester.enterText(field, long);
    await settleAroundKeyboard(tester);
    await deviceShot(tester, 'keyboard-journal-long');
    final caret = caretOnScreen(tester, field);
    expect(caret.top, greaterThanOrEqualTo(pageRect().top - 1));
    expect(caret.bottom, lessThanOrEqualTo(pageRect().bottom + 1));

    // He saves it, and every word is kept.
    await showForTap(tester, journalSaveButton);
    await tester.tap(journalSaveButton);
    await waitFor(
      tester,
      () => journalMessage.evaluate().isNotEmpty,
      what: 'the journal to answer the save',
    );
    expect(tester.widget<Text>(journalMessage).data, WriteItDownText.saved);
    final store = storeOf(tester);
    final entries = await store.journal.watchEntries(store.ownerId).first;
    expect(entries.map((e) => e.text), contains(long));
  });
}
