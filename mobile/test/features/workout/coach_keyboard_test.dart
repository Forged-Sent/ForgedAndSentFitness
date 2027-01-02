import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/features/workout/presentation/gym_basics_sheet.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';

import '../../support/fs_test_support.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final brief in [false, true]) {
    for (final backwards in [false, true]) {
      final sheetName = brief ? 'Workout brief' : 'Gym basics';
      final key = backwards ? 'Shift+Tab' : 'Tab';
      testWidgets(
        '$sheetName keeps $key focus visible across the scroll boundary',
        (tester) async {
          await pumpApp(
            tester,
            size: const Size(320, 568),
            textScale: 3.12,
            clock: TestClock(liftingEvening),
          );
          await openTab(tester, 'Train');
          final entry = brief
              ? trainTodayRow
              : find.byKey(const ValueKey<String>('fs-gym-basics'));
          await tester.scrollUntilVisible(
            entry,
            200,
            scrollable: find
                .descendant(
                  of: find.byType(TrainPage),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tapVisible(tester, entry);
          if (brief) {
            final opener = find.byKey(
              const ValueKey<String>('fs-workout-brief'),
            );
            await showOnWorkoutPage(tester, opener);
            await tester.tap(opener);
            await tester.pumpAndSettle();
          }
          final sheet = find.byType(GymBasicsSheet);
          expect(sheet, findsOneWidget);
          Future<void> tab(String label, {bool reverse = false}) async {
            if (reverse) {
              await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            }
            try {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            } finally {
              if (reverse) {
                await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
              }
            }
            await tester.pumpAndSettle();
            final button = find.descendant(
              of: sheet,
              matching: find.byWidgetPredicate(
                (w) => w is FsButton && w.label == label,
              ),
            );
            final text = find.descendant(
              of: button,
              matching: find.byType(Text),
            );
            expect(
              Focus.of(tester.element(text)).hasPrimaryFocus,
              isTrue,
              reason: '$sheetName expected focus on $label',
            );
            expect(
              button.hitTestable(),
              findsOneWidget,
              reason: '$sheetName has focus on $label but it is offscreen',
            );
          }

          await tab('Close');
          for (final label
              in backwards
                  ? ['Got it', 'ESV', 'BSB', 'Close']
                  : ['BSB', 'ESV', 'Got it', 'Close']) {
            await tab(label, reverse: backwards);
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(sheet, findsNothing);
        },
      );
    }
  }
}
