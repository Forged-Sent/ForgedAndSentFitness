import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_label_caps.dart';
import 'package:forged_and_sent/src/features/devotional/data/devotional_library.dart';
import 'package:forged_and_sent/src/features/devotional/domain/devotional.dart';
import 'package:forged_and_sent/src/features/today/domain/full_day.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'restart_support.dart'
    show amenButton, devotionalBox, readToTheEnd, showDevotionalBox;
import 'today_full_day_support.dart';
import 'workout_restart_support.dart' show scrollableOf, todayTab, trainTab;

/// First half: on a rest day he says Amen, and the dialog of a full day
/// comes up on Today with its verse. The test runner then stops the app's
/// process. See `today_full_day_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('on a rest day Amen makes a full day: the dialog, then the '
      'line', (tester) async {
    final clock = OnWeekdayClock(DateTime.sunday);
    await startAppOn(tester, clock);
    // A man whose plan began on the Monday before: Sunday is its rest day.
    final sunday = LocalDate.of(clock.now());
    final store = storeOf(tester);
    await store.workouts.ensurePlan(
      store.ownerId,
      () => WorkoutPlan.startingFor(sunday.addDays(-6)),
    );
    await tester.tap(trainTab);
    await tester.pumpAndSettle();
    final status = find.byKey(const ValueKey<String>('fs-train-status'));
    await waitFor(
      tester,
      () => status.evaluate().isNotEmpty,
      what: 'Train to show the day',
    );
    expect(tester.widget<FsLabelCaps>(status).text, 'Rest day');
    await tester.tap(todayTab);
    await tester.pumpAndSettle();
    expect(fullDayDialog, findsNothing);

    await showDevotionalBox(tester);
    await tester.tap(devotionalBox);
    await tester.pumpAndSettle();
    await readToTheEnd(tester);
    await tester.tap(amenButton);
    await waitFor(
      tester,
      () => fullDayDialog.evaluate().isNotEmpty,
      what: 'the dialog of a full day',
    );
    final said = fullDayLineFor(sunday);
    expect(find.text(said.line), findsOneWidget);
    final verse = readingWithVerse(
      ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      ).read(devotionalLibraryProvider).requireValue.all,
      said.reference,
    )!;
    expect(
      find.descendant(
        of: fullDayDialog,
        matching: find.textContaining(verse.bsbText),
      ),
      findsOneWidget,
    );
    expect(find.text(ScriptureNotices.bsb), findsOneWidget);
    // ignore: avoid_print
    print('DEVICE SHOT: full-day-dialog');
    await tester.pump(const Duration(seconds: 2));
    await showAndTap(tester, fullDayClose);
    expect(fullDayDialog, findsNothing);

    await tester.scrollUntilVisible(
      fullDayLine,
      120,
      scrollable: scrollableOf(TodayPage).first,
    );
    expect(fullDayLine, findsOneWidget);
    // ignore: avoid_print
    print('DEVICE SHOT: full-day-line');
    await tester.pump(const Duration(seconds: 2));
  });
}
