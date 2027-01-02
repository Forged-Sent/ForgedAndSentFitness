import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/challenges/presentation/challenge_guide_sheet.dart';
import 'package:forged_and_sent/src/features/workout/presentation/train_page.dart';
import 'package:integration_test/integration_test.dart';

import 'device_walk_support.dart';

/// Exercise the real asset bundle and route from an ordinary launch. The
/// guide has no data to enter and does not depend on a group's calendar.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Train opens the bundled challenges and returns to the same week',
    (tester) async {
      await startAppOn(tester, LaterDayClock(daysLater: 0));
      await tester.tap(tabNamed('Train'));
      final link = find.byKey(const ValueKey<String>('fs-challenge-guide'));
      // The guide is usable immediately, but the plan can still insert
      // cards above it. Wait for the ordinary Train layout before scrolling.
      await waitFor(
        tester,
        () =>
            find.byKey(const ValueKey('fs-train-today')).evaluate().isNotEmpty,
        what: 'Train’s day card',
      );
      await tester.pumpAndSettle();
      await showAndTap(tester, link);
      await waitFor(
        tester,
        () => find.text('Watch and Pray').evaluate().isNotEmpty,
        what: 'the bundled challenges',
      );
      expect(find.text('Foundation 50'), findsOneWidget);
      expect(find.text('Bike 3 miles.'), findsOneWidget);
      await showAndTap(tester, buttonLabelled('Next week'));
      expect(find.text('Pray By Name'), findsOneWidget);
      expect(find.text('Pull-Up 10'), findsOneWidget);
      expect(find.text('Burpee 50'), findsOneWidget);
      await showAndTap(tester, find.byKey(const ValueKey('fs-find-challenge')));
      await tester.enterText(
        find.byKey(const ValueKey('fs-challenge-query')),
        'endure 52',
      );
      await tester.pumpAndSettle();
      await showAndTap(
        tester,
        find.byKey(const ValueKey('fs-guide-hit-52-endure')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('fs-guide-detail-52-endure')).hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Gauntlet: Year-End Ruck'), findsOneWidget);
      await showAndTap(tester, find.byKey(const ValueKey('fs-find-challenge')));
      await showAndTap(tester, find.byKey(const ValueKey('fs-guide-type')));
      await showAndTap(tester, find.text('Endure').last);
      await showAndTap(
        tester,
        find.byKey(const ValueKey('fs-guide-equipment')),
      );
      await showAndTap(tester, find.text('Backpack').last);
      expect(find.text('10 matching challenges'), findsOneWidget);
      await showAndTap(
        tester,
        find.byKey(const ValueKey('fs-guide-hit-3-endure')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('fs-guide-detail-3-endure')).hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Ruck for a Vet'), findsOneWidget);
      await showAndTap(tester, buttonLabelled('Back to Train'));
      expect(find.byType(ChallengeGuideSheet), findsNothing);
      expect(find.byType(TrainPage), findsOneWidget);
      expect(link.hitTestable(), findsOneWidget);
    },
  );
}
