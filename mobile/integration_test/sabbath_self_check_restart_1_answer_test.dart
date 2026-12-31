import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_plan.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'journal_restart_support.dart';

/// The card "Be watchful" on the Journal page, and what it says.
final Finder selfCheckCard = find.byKey(
  const ValueKey<String>('fs-self-check-card'),
);
final Finder selfCheckStart = find.byKey(
  const ValueKey<String>('fs-self-check-start'),
);
final Finder selfCheckState = find.byKey(
  const ValueKey<String>('fs-self-check-state'),
);

/// Made up for this test; nobody's journal.
const String selfCheckAnswer = 'Self-check test answer, made up.';

/// First half of the device test for the private save in Journal-Q6 B
/// (`2026-12-06-journal-sabbath-self-check`). Run them
/// in order on the same real day, starting with the app not installed:
///
///     flutter test integration_test/sabbath_self_check_restart_1_answer_test.dart -d <device> --no-uninstall
///     flutter test integration_test/sabbath_self_check_restart_2_verify_test.dart -d <device>
///
/// Both start the app on the next Sunday, the rest day of a plan that began
/// on the Monday before. He answers one question and saves; the card says
/// it is done. The test runner then stops the app's process.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('on his Sabbath: one question answered, saved privately', (
    tester,
  ) async {
    final clock = OnWeekdayClock(DateTime.sunday);
    await startAppOn(tester, clock);
    final store = storeOf(tester);
    await store.workouts.ensurePlan(
      store.ownerId,
      () => WorkoutPlan.startingFor(LocalDate.of(clock.now()).addDays(-6)),
    );
    await showAndTap(tester, find.byKey(const ValueKey<String>('fs-tab-walk')));
    await waitFor(
      tester,
      () => selfCheckStart.evaluate().isNotEmpty,
      what: 'the card on the Journal page',
    );
    // ignore: avoid_print
    print('DEVICE SHOT: self-check-card');
    await tester.pump(const Duration(seconds: 2));
    await showAndTap(tester, selfCheckStart);
    await tester.enterText(fieldIn('fs-self-check-box-0'), selfCheckAnswer);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('DEVICE SHOT: self-check-page');
    await tester.pump(const Duration(seconds: 2));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await showAndTap(
      tester,
      find.byKey(const ValueKey<String>('fs-self-check-save')),
    );
    await waitFor(
      tester,
      () =>
          selfCheckState.evaluate().isNotEmpty &&
          selfCheckStart.evaluate().isEmpty,
      what: 'the card to say it is done',
    );
    expect(journalRows, findsOneWidget);
  });
}
