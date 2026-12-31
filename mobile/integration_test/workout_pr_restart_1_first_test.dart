import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';
import 'workout_pr_support.dart';

/// First part: he does the lift for the first time, at 135 lb. Nothing is
/// marked, since there is no earlier day to beat. See
/// `workout_pr_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the first workout, 135 lb, marks no record', (tester) async {
    final clock = LaterDayClock(daysLater: 0);
    await startAppOn(tester, clock);
    final day = LocalDate.of(clock.now());
    expect(
      await sessionOn(tester, day),
      isNull,
      reason: 'Uninstall the app and run the three parts again.',
    );
    await logAndFinish(tester, '135');
    // The summary opens before his earlier workouts are read: waited for, so
    // a mark that came late would be seen.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final stored = (await sessionOn(tester, day))!;
    final key = WorkoutKey(day, stored.id);
    final checked = container.listen(personalRecordsProvider(key), (_, _) {});
    expect(await container.read(personalRecordsProvider(key).future), isEmpty);
    await tester.pumpAndSettle();
    checked.close();
    expect(find.text('PR', skipOffstage: false), findsNothing);
    expect(find.text('Volume PR', skipOffstage: false), findsNothing);
    expect(find.text(personalRecordsNotChecked), findsNothing);
    expect(stored.finished, isTrue);
    expect(stored.exercises.first.sets.first.weightLb, 135);
  });
}
