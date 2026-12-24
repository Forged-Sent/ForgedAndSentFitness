import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';
import 'package:go_router/go_router.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';
import 'package:forged_and_sent/src/features/terms/presentation/terms_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import '../../support/fs_test_support.dart';

/// FNS-005, "The terms before sign-in" (S4a-Q1, choice A, decided
/// 2026-12-08), and K16 and K26 as fixed on 2026-12-09.
final Finder termsBox = find.byKey(const ValueKey<String>('fs-terms-box'));
final Finder agreeButton = find.byKey(const ValueKey<String>('fs-terms-agree'));

Future<void> agree(WidgetTester tester) async {
  await tapVisible(tester, termsBox);
  await tapVisible(tester, agreeButton);
}

bool agreeEnabled(WidgetTester tester) =>
    tester.widget<FsButton>(agreeButton).onPressed != null;

/// A store that keeps the agreement, unless told to fail, as a full disk
/// would.
class FailingAgreementStore extends MemoryPhoneAgreementStore {
  FailingAgreementStore([super.kept]);

  bool fail = true;

  @override
  Future<void> save(PhoneAgreement agreement) async {
    if (fail) throw StateError('The test refused this save.');
    await super.save(agreement);
  }
}

/// A store whose save does not answer while [stalled] is set.
class StalledAgreementStore extends MemoryPhoneAgreementStore {
  Completer<void>? stalled = Completer<void>();

  @override
  Future<void> save(PhoneAgreement agreement) async {
    await stalled?.future;
    await super.save(agreement);
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('at first launch', () {
    testWidgets('the terms page comes before Today and every other screen', (
      tester,
    ) async {
      await pumpApp(tester, termsAgreed: false);

      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.text('BEFORE YOU BEGIN'), findsOneWidget);
      expect(find.byType(TodayPage), findsNothing);
      expect(find.byType(FsShell), findsNothing);
      // The marked placeholder of decision O5 stands where the terms go.
      expect(find.text(termsPlaceholder), findsOneWidget);
    });

    testWidgets('"I agree" cannot be used until the 18+ box is ticked', (
      tester,
    ) async {
      final app = await pumpApp(tester, termsAgreed: false);

      expect(agreeEnabled(tester), isFalse);
      await tapVisible(tester, agreeButton);
      expect(find.byType(TermsPage), findsOneWidget);
      expect(app.agreements.saves, 0);

      await tapVisible(tester, termsBox);
      expect(agreeEnabled(tester), isTrue);
      // Untick it again: no agreement.
      await tapVisible(tester, termsBox);
      expect(agreeEnabled(tester), isFalse);
    });

    testWidgets('once he agrees, the app opens on Today, and the version and '
        'the time are kept on the phone and nothing else', (tester) async {
      final app = await pumpApp(tester, termsAgreed: false);

      await agree(tester);

      expect(find.byType(TermsPage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(
        app.agreements.kept,
        PhoneAgreement(version: currentTermsVersion, agreedAt: referenceTime),
      );
      expect(app.agreements.kept!.toJson().keys, <String>[
        'version',
        'agreedAt',
      ]);
    });

    testWidgets('the agreement is still there after a restart: the app opens '
        'on Today', (tester) async {
      var app = await pumpApp(tester, termsAgreed: false);
      await agree(tester);

      app = await relaunchApp(tester, app);

      expect(find.byType(TermsPage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(app.agreements.saves, 1);
    });

    testWidgets('closed without agreeing: nothing is kept, and the page is '
        'there again at the next start', (tester) async {
      var app = await pumpApp(tester, termsAgreed: false);
      await tapVisible(tester, termsBox);

      app = await relaunchApp(tester, app);

      expect(app.agreements.kept, isNull);
      expect(app.agreements.saves, 0);
      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.byType(TodayPage), findsNothing);
      // The box is not ticked for him.
      expect(agreeEnabled(tester), isFalse);
    });

    testWidgets('an agreement that could not be kept leaves him on the page, '
        'and says so', (tester) async {
      final store = FailingAgreementStore();
      await pumpApp(tester, termsAgreed: false, agreements: store);

      await agree(tester);

      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.text('That did not save. Try again.'), findsOneWidget);

      store.fail = false;
      await tapVisible(tester, agreeButton);
      expect(find.byType(TodayPage), findsOneWidget);
    });

    testWidgets('an agreement whose save does not answer is not waited for '
        'without end: he is told, and the page can be used again', (
      tester,
    ) async {
      final store = StalledAgreementStore();
      await pumpApp(tester, termsAgreed: false, agreements: store);
      await tester.tap(termsBox);
      await tester.pump();
      await tester.tap(agreeButton);
      await tester.pump();
      expect(agreeEnabled(tester), isFalse);

      await tester.pump(const Duration(seconds: 11));
      await tester.pump();
      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.text('That did not save. Try again.'), findsOneWidget);
      expect(agreeEnabled(tester), isTrue);

      // The phone answers again.
      store.stalled!.complete();
      store.stalled = null;
      await tester.pumpAndSettle();
      await tapVisible(tester, agreeButton);
      expect(find.byType(TodayPage), findsOneWidget);
    });

    testWidgets('the agreement made on the phone, signed out, is in no '
        'request the phone makes: none is even asked for', (tester) async {
      final app = await pumpApp(tester, termsAgreed: false);

      await agree(tester);

      expect(app.sessions.recordCalls, 0);
      expect(app.sessions.recordAsks, isEmpty);
      expect(app.sessions.agreements, isEmpty);
      expect(app.sessions.attempts, isEmpty);
    });

    testWidgets('a screen reader reads the box as one checkbox with its words, '
        'and the page fits at 1.3 times the text size', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, termsAgreed: false, textScale: 1.3);

      expect(
        tester.getSemantics(termsBox),
        matchesSemantics(
          label: termsBoxLabel,
          hasCheckedState: true,
          isChecked: false,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });

  group('a new version of the terms', () {
    final agreedToFirst = PhoneAgreement(
      version: currentTermsVersion,
      agreedAt: DateTime(2026, 11, 1, 9),
    );
    const next = 'placeholder-2';

    testWidgets('signed out: the page asks again at the next start, and the '
        'new version and time replace what the phone kept', (tester) async {
      final app = await pumpApp(
        tester,
        agreements: MemoryPhoneAgreementStore(agreedToFirst),
        termsVersion: next,
      );

      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.text('WE UPDATED OUR TERMS'), findsOneWidget);
      await agree(tester);

      expect(find.byType(TodayPage), findsOneWidget);
      expect(
        app.agreements.kept,
        PhoneAgreement(version: next, agreedAt: referenceTime),
      );
      expect(app.sessions.agreements, isEmpty);
    });

    testWidgets('signed in, with two accounts on the phone: he agrees once, '
        'the record of the new version is his account\'s and no other\'s, '
        'and the phone\'s copy names it (K26)', (tester) async {
      final sessions = FakeSessionRepository(
        signedInAs: const SignedIn(
          uid: 'firstMan1',
          method: SignInMethod.password,
          email: 'first@example.invalid',
        ),
      );
      final app = await pumpApp(
        tester,
        agreements: MemoryPhoneAgreementStore(agreedToFirst),
        termsVersion: next,
        sessions: sessions,
      );
      // The other account on the phone made its agreement at its own sign-in.
      sessions.agreements.add(('secondMan1', currentTermsVersion));

      await agree(tester);

      expect(sessions.agreements, <(String, String)>[
        ('secondMan1', currentTermsVersion),
        ('firstMan1', next),
      ]);
      expect(app.agreements.kept!.version, next);
      expect(find.byType(TodayPage), findsOneWidget);
    });

    testWidgets('signed in with no network: his own file notes the record as '
        'owed, he goes on, and after a restart and a reconnect the record is '
        'made once and the note is gone (K16)', (tester) async {
      final sessions = FakeSessionRepository(
        signedInAs: const SignedIn(uid: 'offline1', method: SignInMethod.apple),
      )..reachable = false;
      var app = await pumpApp(
        tester,
        agreements: MemoryPhoneAgreementStore(agreedToFirst),
        termsVersion: next,
        sessions: sessions,
      );
      final own = app.accountStores['offline1']!;

      await agree(tester);

      expect(find.byType(TodayPage), findsOneWidget);
      expect(sessions.agreements, isEmpty);
      expect(await tester.runAsync(own.settings.owedAgreement), next);
      // The signed-out profile's file holds no note.
      expect(await tester.runAsync(app.store.settings.owedAgreement), isNull);
      expect(app.agreements.kept!.version, next);

      sessions.reachable = true;
      app = await relaunchApp(tester, app, termsVersion: next);
      await tester.runAsync(() async {});
      await tester.pumpAndSettle();

      expect(sessions.agreements, <(String, String)>[('offline1', next)]);
      expect(await tester.runAsync(own.settings.owedAgreement), isNull);

      // A second start makes nothing again.
      app = await relaunchApp(tester, app, termsVersion: next);
      expect(sessions.agreements, hasLength(1));
    });

    // A save of the phone's copy that fails stands in for a kill between the
    // note and that save. That a kill itself leaves the note on disk, and
    // that the phone's write starts only after the note is committed, is
    // read in the code and NOT VERIFIED here: the stores are in memory.
    testWidgets('the phone\'s copy fails to save after the note: the next '
        'start asks again, and agreeing again leaves one note (K16)', (
      tester,
    ) async {
      final store = FailingAgreementStore(agreedToFirst);
      final sessions = FakeSessionRepository(
        signedInAs: const SignedIn(uid: 'killed1', method: SignInMethod.google),
      )..reachable = false;
      var app = await pumpApp(
        tester,
        agreements: store,
        termsVersion: next,
        sessions: sessions,
      );
      final own = app.accountStores['killed1']!;

      // The phone's copy cannot be written, as if the app died before it.
      await agree(tester);
      expect(await tester.runAsync(own.settings.owedAgreement), next);
      expect(store.kept, agreedToFirst);

      store.fail = false;
      app = await relaunchApp(tester, app, termsVersion: next);
      expect(find.byType(TermsPage), findsOneWidget);
      await agree(tester);

      expect(find.byType(TodayPage), findsOneWidget);
      expect(await tester.runAsync(own.settings.owedAgreement), next);
      expect(store.kept!.version, next);
    });

    testWidgets('an account that signs in on a phone whose copy is current '
        'records its own, and is not asked again', (tester) async {
      final sessions = FakeSessionRepository();
      await pumpApp(tester, sessions: sessions);

      await openSettings(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-settings-sign-in')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-sign-in-terms-box')),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-sign-in-apple')),
      );

      expect(sessions.agreements, <(String, String)>[
        ('appleUid1', currentTermsVersion),
      ]);
      expect(find.byType(TermsPage), findsNothing);
    });
  });

  group('Settings', () {
    testWidgets('the Legal section shows the placeholder in place of the '
        'documents, the version and the day he agreed', (tester) async {
      await pumpApp(tester);
      await openSettings(tester);

      final legal = find.byKey(const ValueKey<String>('fs-settings-legal'));
      await tester.ensureVisible(legal);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: legal, matching: find.text(termsPlaceholder)),
        findsOneWidget,
      );
      expect(
        find.text(
          'Version $currentTermsVersion. Agreed to on this phone on '
          '10 November 2026.',
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('the terms page stands before the status page of a failed '
      'start, and before a location asked for directly', (tester) async {
    await pumpApp(tester, termsAgreed: false, startupError: 'Emulator down.');
    expect(find.byType(TermsPage), findsOneWidget);

    final router = GoRouter.of(tester.element(find.byType(TermsPage)));
    for (final location in <String>[
      ShellDestinations.walkPath,
      ShellDestinations.statusPath,
      ShellDestinations.signInPath,
    ]) {
      router.go(location);
      await tester.pumpAndSettle();
      expect(find.byType(TermsPage), findsOneWidget, reason: location);
    }
    await agree(tester);
    expect(find.byType(FoundationHomeScreen), findsOneWidget);
  });

  testWidgets('a record the server refuses for good is not taken as made: '
      'the page says so, and the phone\'s copy is not kept', (tester) async {
    final sessions = FakeSessionRepository(
      signedInAs: const SignedIn(uid: 'refused1', method: SignInMethod.apple),
    )..refuseRecords = true;
    final app = await pumpApp(
      tester,
      agreements: MemoryPhoneAgreementStore(
        PhoneAgreement(version: currentTermsVersion, agreedAt: DateTime(2026)),
      ),
      termsVersion: 'placeholder-2',
      sessions: sessions,
    );
    await agree(tester);
    expect(find.byType(TermsPage), findsOneWidget);
    expect(
      find.text('The server refused that. Try again later.'),
      findsOneWidget,
    );
    expect(app.agreements.kept!.version, currentTermsVersion);
  });
}
