import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/firebase/forged_firebase_runtime.dart';

import '../support/fs_test_support.dart';

/// The review of S4a slice 2 at `87df3a8` (2026-12-23): the two screens that
/// are the only way out of a failed start can be used on a short screen at
/// the largest text size, and the start-up check is never waited for
/// without end.
void main() {
  setUpAll(loadAppFonts);

  const short = Size(320, 320);

  testWidgets('sign-in could not start, on a short screen at twice the text '
      'size: nothing overflows, and Try again can be reached and tapped', (
    tester,
  ) async {
    tester.view.physicalSize = short;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var tries = 0;
    await tester.pumpWidget(
      SessionStartFailedApp(onRetry: () async => tries++),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final retry = find.byKey(const ValueKey<String>('fs-session-start-retry'));
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(tries, 1);
  });

  testWidgets('his file could not be opened, on a short screen at twice the '
      'text size: nothing overflows, and both ways out can be reached', (
    tester,
  ) async {
    final sessions = FakeSessionRepository(
      signedInAs: const SignedIn(uid: 'man1', method: SignInMethod.apple),
    );
    var opens = 0;
    await pumpApp(
      tester,
      size: short,
      textScale: 2,
      sessions: sessions,
      openAccount: (String uid) async {
        opens++;
        throw StateError('The test has no file.');
      },
    );
    expect(tester.takeException(), isNull);
    final retry = find.byKey(const ValueKey<String>('fs-store-retry'));
    final leave = find.byKey(const ValueKey<String>('fs-store-sign-out'));
    expect(retry, findsOneWidget);
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    final before = opens;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(opens, greaterThan(before));
    await tester.ensureVisible(leave);
    await tester.pumpAndSettle();
    await tester.tap(leave);
    await tester.pumpAndSettle();
    expect(sessions.current, const SignedOut());
    expect(tester.takeException(), isNull);
  });

  group('the start-up check of the emulators', () {
    testWidgets('a check that never answers is given up: the start goes on '
        'and says the check failed', (tester) async {
      String? found = 'not yet';
      unawaited(
        ForgedFirebaseRuntime.checkWithin(
          () => Future<void>.delayed(const Duration(days: 1)),
        ).then((value) => found = value),
      );
      await tester.pump(const Duration(seconds: 44));
      expect(found, 'not yet');
      await tester.pump(const Duration(seconds: 2));
      expect(found, 'Emulator startup check failed.');
      await tester.pump(const Duration(days: 1));
    });

    test('a check that fails says so; one that passes says nothing', () async {
      expect(
        await ForgedFirebaseRuntime.checkWithin(
          () async => throw StateError('no emulator'),
        ),
        'Emulator startup check failed.',
      );
      expect(await ForgedFirebaseRuntime.checkWithin(() async {}), isNull);
    });
  });
}
