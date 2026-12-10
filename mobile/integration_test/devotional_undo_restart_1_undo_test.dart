import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_scripture.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_view_model.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart';

/// First half of the devotional undo restart test.
///
///     flutter test integration_test/devotional_undo_restart_1_undo_test.dart -d <device> --no-uninstall
///     flutter test integration_test/devotional_undo_restart_2_verify_test.dart -d <device>
///
/// Start with the app not installed, and run both on the same local day.
/// The second half uninstalls the app. See `device_walk_support.dart`.
///
/// He opens today's reading. The verse is in the BSB; the ESV tab shows
/// the ESV with Crossway's notice (decision Q7), and the reading opens in
/// the BSB again the next time. Amen checks the box and starts the streak
/// (Q6). He opens the reading again and undoes it: the box is clear and
/// the streak line is back where it was. The test runner then stops the
/// app's process, and the second half checks that the undo was kept.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('BSB first and ESV with its notice; Amen, then Undo, clears '
      'the box again', (tester) async {
    await startApp(tester);
    final today = LocalDate.of(DateTime.now());

    await showDevotionalBox(tester);
    expect(
      devotionalChecked(tester),
      isFalse,
      reason:
          'The devotional box is already checked. Uninstall the app and '
          'run both halves again.',
    );
    expect((await todaysHeader(tester)).note, streakLine(0));
    expect(await ringDone(tester), 0);
    // The panel under the header: two Spirit boxes, four Body boxes (the
    // Workout box counts for a man who has not opened Train yet) and one
    // Brotherhood box, none done.
    expect(await panelCount(tester, 'Spirit'), '0 of 2');
    expect(await panelCount(tester, 'Body'), '0 of 4');
    expect(await panelCount(tester, 'Brotherhood'), '0 of 1');

    // What the bundled content holds for today, read from the app's own
    // loaded day and not from what the page draws: the verse in the BSB,
    // and in the ESV where one is bundled for it. No verse is written in
    // this test.
    final content = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    ).read(todayViewModelProvider).value!.reading!;
    final hasEsv = content.esvText != null;

    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);

    // Decision Q7: BSB first, with the BSB's line under the verse.
    final notice = find.byKey(const ValueKey<String>('fs-scripture-notice'));
    final limit = find.byKey(const ValueKey<String>('fs-esv-limit'));
    final reading = scrollableOf(DevotionalPage).first;
    String verseShown() =>
        tester.widget<FsScripture>(find.byType(FsScripture)).text;
    await tester.scrollUntilVisible(notice, 200, scrollable: reading);
    await tester.pumpAndSettle();
    expect(selectedTranslation(tester), 'BSB');
    expect(verseShown(), content.bsbText);
    expect(tester.widget<Text>(notice).data, ScriptureNotices.bsb);

    // The ESV tab. Where an ESV text is bundled for the verse, the verse
    // changes to it and Crossway's notice stands under it. Where none is,
    // the page says so and shows no verse and no ESV notice.
    await showAndTap(tester, translationTab('ESV'));
    expect(selectedTranslation(tester), 'ESV');
    // ignore: avoid_print
    print(
      'DEVICE NOTE: today\'s verse (${content.reference}) '
      '${hasEsv ? 'has' : 'has no'} ESV text bundled',
    );
    if (hasEsv) {
      // Not "the verse changed": on four days of the bundled year (January
      // 22, March 31, August 10, December 31) the ESV and BSB texts are the
      // same words. The tab selected, the ESV text and Crossway's notice
      // show the tab's work on every day.
      expect(verseShown(), content.esvText);
      expect(tester.widget<Text>(notice).data, ScriptureNotices.esv);
      expect(limit, findsNothing);
    } else {
      expect(find.byType(FsScripture), findsNothing);
      expect(notice, findsNothing);
      expect(tester.widget<Text>(limit).data, ScriptureNotices.esvLimitReached);
    }

    // The next time he opens the reading it is in the BSB again.
    await goBack(tester);
    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(notice, 200, scrollable: reading);
    await tester.pumpAndSettle();
    expect(selectedTranslation(tester), 'BSB');
    expect(verseShown(), content.bsbText);
    expect(tester.widget<Text>(notice).data, ScriptureNotices.bsb);

    // Amen is locked until he is within 12 points of the end of the
    // reading: 13 points short of it, it still is, and its node in the
    // tree a screen reader reads is a button that is not enabled and
    // offers no tap.
    expect(tester.widget<FsButton>(amenButton).onPressed, isNull);
    final position = tester.state<ScrollableState>(reading).position;
    position.jumpTo(position.maxScrollExtent - 60);
    await tester.pumpAndSettle();
    expect(tester.widget<FsButton>(amenButton).onPressed, isNull);
    position.jumpTo(position.maxScrollExtent - 13);
    await tester.pumpAndSettle();
    expect(tester.widget<FsButton>(amenButton).onPressed, isNull);
    expect(
      tester.widget<FsButton>(amenButton).label,
      'Scroll to the bottom to say Amen',
    );
    var semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
      tester.getSemantics(amenButton),
      isSemantics(
        label: 'Scroll to the bottom to say Amen',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    semantics.dispose();

    // 11 points short of the end it unlocks. Its node is then an enabled
    // button with a tap, and Amen is said through that node, with no
    // finger on the screen, as VoiceOver's double tap does it.
    position.jumpTo(position.maxScrollExtent - 11);
    await pumpUntil(
      tester,
      () => tester.widget<FsButton>(amenButton).onPressed != null,
      what: 'Amen to unlock 11 points short of the end',
    );
    await readToTheEnd(tester);
    semantics = tester.ensureSemantics();
    await tester.pump();
    final amenNode = tester.getSemantics(amenButton);
    expect(
      amenNode,
      isSemantics(
        label: 'Amen',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    tester.semantics.tap(
      find.semantics.byPredicate(
        (SemanticsNode node) => node.id == amenNode.id,
      ),
    );
    await tester.pump();
    semantics.dispose();
    await pumpUntil(
      tester,
      () => find.byType(TodayPage).evaluate().isNotEmpty,
      what: 'Today, after Amen was saved',
    );
    await showDevotionalBox(tester);
    await pumpUntil(
      tester,
      () => devotionalChecked(tester),
      what: 'the devotional box to be checked',
    );
    expect(await itemStored(tester, today, DayItems.devotional), isTrue);
    // Decision Q6: the streak counts today once today is done.
    expect((await todaysHeader(tester)).note, streakLine(1));
    // The ring counts the box, and so does the Spirit line beside it; the
    // other two lines do not.
    expect(await ringDone(tester), 1);
    expect(await panelCount(tester, 'Spirit'), '1 of 2');
    expect(await panelCount(tester, 'Body'), '0 of 4');
    expect(await panelCount(tester, 'Brotherhood'), '0 of 1');

    // He opens it again. The button undoes the Amen.
    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(amenButton, 400, scrollable: reading);
    await tester.pumpAndSettle();
    expect(tester.widget<FsButton>(amenButton).label, 'Amen. Undo');
    await showAndTap(tester, amenButton);
    await pumpUntil(
      tester,
      () => tester.widget<FsButton>(amenButton).label != 'Amen. Undo',
      what: 'the undo to be saved',
    );
    await goBack(tester);
    await showDevotionalBox(tester);
    expect(devotionalChecked(tester), isFalse);
    expect(await itemStored(tester, today, DayItems.devotional), isFalse);
    expect((await todaysHeader(tester)).note, streakLine(0));
    expect(await ringDone(tester), 0);
    expect(await panelCount(tester, 'Spirit'), '0 of 2');

    // Both taps are in the database file, the Undo naming the Amen it
    // replaces: this is what the second half must find.
    final store = storeOf(tester);
    final events = await store.days.eventsFor(
      store.ownerId,
      today,
      DayItems.devotional,
    );
    expect(events.map((e) => e.done), <bool>[true, false]);
    expect(events[1].replacesEventId, events[0].id);
  });
}

/// "BSB" or "ESV": the tab that is selected above the verse.
String selectedTranslation(WidgetTester tester) => tester
    .widgetList<FsButton>(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is FsButton &&
            (widget.label == 'BSB' || widget.label == 'ESV'),
      ),
    )
    .singleWhere((FsButton button) => button.selected)
    .label;

Finder translationTab(String label) => find.byWidgetPredicate(
  (Widget widget) => widget is FsButton && widget.label == label,
);
