import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/session/application/session_actions.dart';
import 'package:forged_and_sent/src/features/session/presentation/email_pages.dart';
import 'package:forged_and_sent/src/features/session/presentation/sign_in_page.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/features/terms/presentation/terms_page.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';

/// FNS-005, "Sign-in and the session", P19 slice 2: the terms box gates all
/// three ways in; a failed or cancelled sign-in leaves him where he was with
/// nothing moved; create account refuses a short or common password; the
/// account's own file is opened after sign-in; an account makes its own
/// agreement at its sign-in.
Finder byKey(String key) => find.byKey(ValueKey<String>(key));

final Finder signInBox = byKey('fs-sign-in-terms-box');
final Finder appleButton = byKey('fs-sign-in-apple');
final Finder googleButton = byKey('fs-sign-in-google');
final Finder emailButton = byKey('fs-sign-in-email');

bool enabled(WidgetTester tester, Finder button) =>
    tester.widget<FsButton>(button).onPressed != null;

Future<AppHarness> openSignIn(
  WidgetTester tester, {
  FakeSessionRepository? sessions,
  double textScale = 1,
  Map<String, LocalStore>? accountStores,
}) async {
  final app = await pumpApp(
    tester,
    sessions: sessions,
    textScale: textScale,
    accountStores: accountStores,
  );
  await openSettings(tester);
  await tapVisible(tester, byKey('fs-settings-sign-in'));
  expect(find.byType(SignInPage), findsOneWidget);
  return app;
}

Future<void> openEmail(WidgetTester tester) async {
  await tapVisible(tester, signInBox);
  await tapVisible(tester, emailButton);
  expect(find.byType(EmailSignInPage), findsOneWidget);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('the 18+ terms box gates all three ways in', (tester) async {
    final app = await openSignIn(tester);

    for (final button in <Finder>[appleButton, googleButton, emailButton]) {
      expect(enabled(tester, button), isFalse);
    }
    await tapVisible(tester, appleButton);
    expect(app.sessions.attempts, isEmpty);
    expect(find.byType(SignInPage), findsOneWidget);

    await tapVisible(tester, signInBox);
    for (final button in <Finder>[appleButton, googleButton, emailButton]) {
      expect(enabled(tester, button), isTrue);
    }
  });

  testWidgets('Apple: he is signed in, his own file is opened in place of '
      'the signed-out profile\'s, his account records its agreement, and '
      'Today opens', (tester) async {
    final app = await openSignIn(tester);
    await tapVisible(tester, signInBox);
    await tapVisible(tester, appleButton);

    expect(find.byType(TodayPage), findsOneWidget);
    expect(app.sessions.attempts, <String>['apple']);
    expect(app.accountStores.keys, <String>['appleUid1']);
    expect(app.sessions.agreements, <(String, String)>[
      ('appleUid1', currentTermsVersion),
    ]);
    await openSettings(tester);
    expect(find.text('Signed in with Apple.'), findsOneWidget);
  });

  testWidgets('Google, the same', (tester) async {
    final app = await openSignIn(tester);
    await tapVisible(tester, signInBox);
    await tapVisible(tester, googleButton);

    expect(find.byType(TodayPage), findsOneWidget);
    expect(app.accountStores.keys, <String>['googleUid1']);
    expect(app.sessions.agreements, <(String, String)>[
      ('googleUid1', currentTermsVersion),
    ]);
  });

  testWidgets('a failed sign-in says why and leaves him where he was: '
      'nothing opened, nothing recorded', (tester) async {
    final sessions = FakeSessionRepository()
      ..failNext = const SessionFailure(SessionProblem.network);
    final app = await openSignIn(tester, sessions: sessions);
    await tapVisible(tester, signInBox);
    await tapVisible(tester, appleButton);

    expect(find.byType(SignInPage), findsOneWidget);
    expect(
      find.text(
        'The server could not be reached. Try again when you are online.',
      ),
      findsOneWidget,
    );
    expect(app.accountStores, isEmpty);
    expect(sessions.agreements, isEmpty);
    expect(sessions.current, const SignedOut());
  });

  testWidgets('a cancelled sign-in says nothing and leaves him where he was', (
    tester,
  ) async {
    final sessions = FakeSessionRepository()
      ..failNext = const SessionFailure(SessionProblem.cancelled);
    final app = await openSignIn(tester, sessions: sessions);
    await tapVisible(tester, signInBox);
    await tapVisible(tester, googleButton);

    expect(find.byType(SignInPage), findsOneWidget);
    expect(app.accountStores, isEmpty);
    expect(sessions.agreements, isEmpty);
    // No line under the buttons.
    expect(sessionProblemText(SessionProblem.cancelled), isNull);
    for (final problem in SessionProblem.values) {
      final text = sessionProblemText(problem);
      if (text != null) expect(find.text(text), findsNothing);
    }
  });

  group('email', () {
    testWidgets('a wrong password is refused, and he stays signed out', (
      tester,
    ) async {
      final sessions = FakeSessionRepository();
      sessions.passwords['man@example.invalid'] = 'a long true password';
      final app = await openSignIn(tester, sessions: sessions);
      await openEmail(tester);

      await typeInto(tester, byKey('fs-email'), 'man@example.invalid');
      await typeInto(tester, byKey('fs-password'), 'not his password');
      await tapVisible(tester, byKey('fs-email-sign-in'));

      expect(
        find.text('That email and password do not match an account.'),
        findsOneWidget,
      );
      expect(app.accountStores, isEmpty);
      expect(sessions.current, const SignedOut());
    });

    testWidgets('the right password signs him in', (tester) async {
      final sessions = FakeSessionRepository();
      sessions.passwords['man@example.invalid'] = 'a long true password';
      final app = await openSignIn(tester, sessions: sessions);
      await openEmail(tester);

      await typeInto(tester, byKey('fs-email'), 'man@example.invalid');
      await typeInto(tester, byKey('fs-password'), 'a long true password');
      await tapVisible(tester, byKey('fs-email-sign-in'));

      expect(find.byType(TodayPage), findsOneWidget);
      final uid = FakeSessionRepository.uidOf('man@example.invalid');
      expect(app.accountStores.keys, <String>[uid]);
      expect(sessions.agreements, <(String, String)>[
        (uid, currentTermsVersion),
      ]);
    });

    // The fake answers every reset alike; that the adapter answers an
    // address with no account as it answers one with, is read in its code
    // and NOT VERIFIED in the Auth emulator.
    testWidgets(
      '"Forgot password" asks for the reset and says that a link is on its way, in words that do not tell whether an account has the address',
      (tester) async {
        final sessions = FakeSessionRepository();
        await openSignIn(tester, sessions: sessions);
        await openEmail(tester);

        await typeInto(tester, byKey('fs-email'), 'nobody@example.invalid');
        await tapVisible(tester, byKey('fs-forgot-password'));

        expect(sessions.resets, <String>['nobody@example.invalid']);
        expect(find.text(resetSentNotice), findsOneWidget);
      },
    );

    testWidgets('create account refuses a short password and a common one, '
        'before anything is sent', (tester) async {
      final sessions = FakeSessionRepository();
      await openSignIn(tester, sessions: sessions);
      await openEmail(tester);
      await tapVisible(tester, byKey('fs-open-create-account'));
      expect(find.byType(CreateAccountPage), findsOneWidget);

      await typeInto(tester, byKey('fs-new-name'), 'Caleb');
      await typeInto(tester, byKey('fs-new-email'), 'new@example.invalid');
      await typeInto(tester, byKey('fs-new-password'), 'short1');
      await tapVisible(tester, byKey('fs-create-account'));
      expect(find.text('Use at least 8 characters.'), findsOneWidget);

      await typeInto(tester, byKey('fs-new-password'), 'Password123');
      await tapVisible(tester, byKey('fs-create-account'));
      expect(
        find.text('That password is one of the most common. Choose another.'),
        findsOneWidget,
      );
      expect(sessions.attempts, isEmpty);
      expect(find.byType(CreateAccountPage), findsOneWidget);
    });

    testWidgets('create account with a sound password signs him in, and his '
        'account records its agreement', (tester) async {
      final sessions = FakeSessionRepository();
      final app = await openSignIn(tester, sessions: sessions);
      await openEmail(tester);
      await tapVisible(tester, byKey('fs-open-create-account'));

      await typeInto(tester, byKey('fs-new-email'), 'new@example.invalid');
      await typeInto(tester, byKey('fs-new-password'), 'iron sharpens iron 27');
      // A name is asked for (the sign-in design's create-account screen).
      await tapVisible(tester, byKey('fs-create-account'));
      expect(find.text('Give your name.'), findsOneWidget);
      expect(sessions.attempts, isEmpty);
      await typeInto(tester, byKey('fs-new-name'), 'Caleb');
      await tapVisible(tester, byKey('fs-create-account'));

      expect(find.byType(TodayPage), findsOneWidget);
      final uid = FakeSessionRepository.uidOf('new@example.invalid');
      expect(sessions.names[uid], 'Caleb');
      expect(sessions.attempts, <String>['create']);
      expect(app.accountStores.keys, <String>[uid]);
      expect(sessions.agreements, <(String, String)>[
        (uid, currentTermsVersion),
      ]);
    });
  });

  testWidgets('signed in with no network after the sign-in: his own file '
      'notes the agreement as owed, the profile\'s file does not', (
    tester,
  ) async {
    final sessions = FakeSessionRepository()..reachable = false;
    final app = await openSignIn(tester, sessions: sessions);
    await tapVisible(tester, signInBox);
    await tapVisible(tester, appleButton);

    final own = app.accountStores['appleUid1']!;
    expect(
      await tester.runAsync(own.settings.owedAgreement),
      currentTermsVersion,
    );
    expect(await tester.runAsync(app.store.settings.owedAgreement), isNull);
    expect(sessions.agreements, isEmpty);
  });

  testWidgets('on a phone where one man agreed signed out, another man who '
      'signs in records his own agreement, and nothing of the first is sent', (
    tester,
  ) async {
    final app = await openSignIn(tester);
    final phoneAgreement = app.agreements.kept;
    await tapVisible(tester, signInBox);
    await tapVisible(tester, googleButton);

    expect(app.sessions.agreements, <(String, String)>[
      ('googleUid1', currentTermsVersion),
    ]);
    // The phone's own agreement is as it was: not copied, not sent.
    expect(app.agreements.kept, phoneAgreement);
    expect(app.agreements.saves, 0);
  });

  testWidgets('nothing of his is reachable once his session ends: the phone '
      'shows the signed-out profile, and his file is closed', (tester) async {
    var closes = 0;
    final app = await openSignIn(
      tester,
      accountStores: <String, LocalStore>{
        'appleUid1': await agreedAccountStore(
          'appleUid1',
          onClose: () => closes++,
        ),
      },
    );
    await tapVisible(tester, signInBox);
    await tapVisible(tester, appleButton);
    expect(find.byType(TodayPage), findsOneWidget);

    // He checks a box: it is in his own file, not the profile's.
    const today = LocalDate(2026, 11, 10);
    await completeDevotional(tester);
    final own = app.accountStores['appleUid1']!;
    final day = await tester.runAsync(
      () => own.days.watchDay('appleUid1', today).first,
    );
    expect(day!.isDone('devotional'), isTrue);
    final profileDay = await app.savedDay(tester, today);
    expect(profileDay.isDone('devotional'), isFalse);

    expect(closes, 0);
    app.sessions.setCurrent(const SignedOut());
    await tester.pumpAndSettle();
    // His file itself is closed, not only hidden.
    expect(closes, 1);

    await openTab(tester, 'Today');
    await scrollTodayToTop(tester);
    await openSettings(tester);
    expect(
      find.text('Not signed in. Everything is kept on this phone only.'),
      findsOneWidget,
    );
    await openTab(tester, 'Today');
    await showBox(tester, 't_devo');
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(box('t_devo')),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        hasCheckedState: true,
        isChecked: false,
      ),
    );
    semantics.dispose();
  });

  testWidgets('the sign-in screens fit at 1.3 times the text size, and each '
      'way in has its name for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await openSignIn(tester, textScale: 1.3);
    expect(tester.takeException(), isNull);
    for (final name in <String>[
      'Continue with Apple',
      'Continue with Google',
      'Sign up or sign in with email',
    ]) {
      expect(
        find.bySemanticsLabel(RegExp(name, caseSensitive: false)),
        findsOneWidget,
      );
    }
    await openEmail(tester);
    expect(tester.takeException(), isNull);
    await tapVisible(tester, byKey('fs-open-create-account'));
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Email'), findsOneWidget);
    expect(find.bySemanticsLabel('Password'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the email screens lead back to the sign-in screen while the '
      'box is not ticked', (tester) async {
    final app = await openSignIn(tester);
    final router = GoRouter.of(tester.element(find.byType(SignInPage)));
    router.go(ShellDestinations.emailSignInPath);
    await tester.pumpAndSettle();
    expect(find.byType(EmailSignInPage), findsNothing);
    expect(find.byType(SignInPage), findsOneWidget);
    router.go(ShellDestinations.createAccountPath);
    await tester.pumpAndSettle();
    expect(find.byType(CreateAccountPage), findsNothing);
    expect(app.sessions.attempts, isEmpty);
  });

  testWidgets('a page left open by one man is gone when his session ends: '
      'its words are not carried to the next owner', (tester) async {
    final sessions = FakeSessionRepository(
      signedInAs: const SignedIn(uid: 'appleUid1', method: SignInMethod.apple),
    );
    await pumpApp(
      tester,
      sessions: sessions,
      accountStores: <String, LocalStore>{
        'appleUid1': await agreedAccountStore('appleUid1'),
        'googleUid1': await agreedAccountStore('googleUid1'),
      },
    );
    final newEntry = find.byKey(const ValueKey<String>('fs-journal-new'));
    final box = find.descendant(
      of: find.byKey(const ValueKey<String>('fs-entry-box')),
      matching: find.byType(TextField),
    );
    const saved = 'Saved words of the first man';
    const draft = 'Unsaved words of the first man';
    // One entry of his is saved, and one is left half written.
    await openJournal(tester);
    await tapVisible(tester, newEntry);
    await typeInto(tester, box, saved);
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-entry-save')),
    );
    if (find.byType(JournalEntryPage).evaluate().isNotEmpty) {
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('fs-entry-close')),
      );
    }
    expect(find.textContaining(saved), findsWidgets);
    await tapVisible(tester, newEntry);
    await typeInto(tester, box, draft);
    expect(find.text(draft), findsOneWidget);

    // Another man signs in on this phone.
    sessions.setCurrent(
      const SignedIn(uid: 'googleUid1', method: SignInMethod.google),
    );
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.textContaining('first man'), findsNothing);

    // His journal holds nothing of the first man's, and a new entry starts
    // empty.
    await openJournal(tester);
    expect(find.textContaining('first man'), findsNothing);
    await tapVisible(tester, newEntry);
    expect(find.byType(JournalEntryPage), findsOneWidget);
    expect(find.textContaining('first man'), findsNothing);
    expect(tester.widget<TextField>(box).controller!.text, isEmpty);

    // And nothing is left for whoever holds the phone signed out.
    sessions.setCurrent(const SignedOut());
    await tester.pumpAndSettle();
    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
    await openJournal(tester);
    expect(find.textContaining('first man'), findsNothing);
  });

  group('the second fix round (2026-12-10)', () {
    testWidgets('the box ticked by one visitor is not left for the next: '
        'leaving the sign-in screens clears it, and the email screens lead '
        'back again', (tester) async {
      final app = await openSignIn(tester);
      await tapVisible(tester, signInBox);
      expect(enabled(tester, appleButton), isTrue);

      // He leaves without signing in.
      final router = GoRouter.of(tester.element(find.byType(SignInPage)));
      router.go(ShellDestinations.settingsPath);
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsNothing);

      // The next person reaches the email screen directly: it leads back.
      router.go(ShellDestinations.emailSignInPath);
      await tester.pumpAndSettle();
      expect(find.byType(EmailSignInPage), findsNothing);
      expect(find.byType(SignInPage), findsOneWidget);
      for (final button in <Finder>[appleButton, googleButton, emailButton]) {
        expect(enabled(tester, button), isFalse);
      }
      expect(app.sessions.attempts, isEmpty);
    });

    testWidgets('the box stays ticked across the email screens of one visit, '
        'and after a wrong password', (tester) async {
      final sessions = FakeSessionRepository();
      sessions.passwords['man@example.invalid'] = 'a long true password';
      await openSignIn(tester, sessions: sessions);
      await openEmail(tester);
      await typeInto(tester, byKey('fs-email'), 'man@example.invalid');
      await typeInto(tester, byKey('fs-password'), 'not his password');
      await tapVisible(tester, byKey('fs-email-sign-in'));
      expect(find.byType(EmailSignInPage), findsOneWidget);
      await tapVisible(tester, byKey('fs-open-create-account'));
      expect(find.byType(CreateAccountPage), findsOneWidget);
    });

    testWidgets('a record the server refuses for good at sign-in: he is '
        'signed in, the app does not open past the terms page, and the page '
        'says why; agreeing again once the server accepts opens Today', (
      tester,
    ) async {
      final sessions = FakeSessionRepository()..refuseRecords = true;
      final app = await openSignIn(tester, sessions: sessions);
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);

      expect(sessions.current, isA<SignedIn>());
      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.byType(TodayPage), findsNothing);
      expect(byKey('fs-terms-refused'), findsOneWidget);
      // The refused version is not left as owed, to be retried for ever.
      final own = app.accountStores['appleUid1']!;
      expect(await tester.runAsync(own.settings.owedAgreement), isNull);

      expect(await tester.runAsync(own.settings.mustAgreeAgain), isTrue);

      sessions.refuseRecords = false;
      await tapVisible(tester, byKey('fs-terms-box'));
      await tapVisible(tester, byKey('fs-terms-agree'));
      expect(find.byType(TodayPage), findsOneWidget);
      expect(sessions.agreements, <(String, String)>[
        ('appleUid1', currentTermsVersion),
      ]);
      expect(await tester.runAsync(own.settings.mustAgreeAgain), isFalse);
    });

    testWidgets('refused for good, then the app is killed and started again: '
        'the terms page still asks, before Today, and agreeing then opens it '
        '(K59, K78)', (tester) async {
      final sessions = FakeSessionRepository()..refuseRecords = true;
      final app = await openSignIn(tester, sessions: sessions);
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);
      expect(find.byType(TermsPage), findsOneWidget);

      await relaunchApp(tester, app);
      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.byType(TodayPage), findsNothing);
      expect(byKey('fs-terms-refused'), findsOneWidget);

      sessions.refuseRecords = false;
      await tapVisible(tester, byKey('fs-terms-box'));
      await tapVisible(tester, byKey('fs-terms-agree'));
      expect(find.byType(TodayPage), findsOneWidget);
    });

    testWidgets('refused for good a second time: the page offers only to sign '
        'out, says why, and asks again at the next start; signing in anew '
        'settles it (K72, choice A; K92)', (tester) async {
      final sessions = FakeSessionRepository()..refusedSessions = 1;
      var app = await openSignIn(tester, sessions: sessions);
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);
      await tapVisible(tester, byKey('fs-terms-box'));
      await tapVisible(tester, byKey('fs-terms-agree'));
      expect(find.byType(TermsPage), findsOneWidget);
      expect(byKey('fs-terms-agree'), findsNothing);
      expect(byKey('fs-terms-box'), findsNothing);
      expect(
        tester.widget<Text>(byKey('fs-terms-refused')).data,
        contains('refused the record of your agreement again'),
      );

      app = await relaunchApp(tester, app);
      expect(find.byType(TermsPage), findsOneWidget);
      expect(byKey('fs-terms-agree'), findsOneWidget);

      await tapVisible(tester, byKey('fs-terms-box'));
      await tapVisible(tester, byKey('fs-terms-agree'));
      await tapVisible(tester, byKey('fs-terms-sign-out'));
      expect(sessions.current, const SignedOut());
      expect(find.byType(TodayPage), findsOneWidget);

      // The server never takes that session's word. A new one, which it
      // accepts, makes the record.
      await openSettings(tester);
      await tapVisible(tester, byKey('fs-settings-sign-in'));
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);
      expect(find.byType(TermsPage), findsNothing);
      expect(sessions.agreements, <(String, String)>[
        ('appleUid1', currentTermsVersion),
      ]);
      expect(
        await tester.runAsync(
          app.accountStores['appleUid1']!.settings.mustAgreeAgain,
        ),
        isFalse,
      );
    });

    testWidgets('a session restored with a file that shows no agreement of '
        'his: the phone\'s agreement is not taken for his account; the terms '
        'page asks him, and his agreement is recorded once he agrees', (
      tester,
    ) async {
      final sessions = FakeSessionRepository(
        signedInAs: const SignedIn(uid: 'man2', method: SignInMethod.google),
      );
      final app = await pumpApp(tester, sessions: sessions);

      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.text('AGREE FOR YOUR ACCOUNT'), findsOneWidget);
      expect(sessions.agreements, isEmpty);

      await tapVisible(tester, byKey('fs-terms-box'));
      await tapVisible(tester, byKey('fs-terms-agree'));
      expect(find.byType(TodayPage), findsOneWidget);
      expect(sessions.agreements, <(String, String)>[
        ('man2', currentTermsVersion),
      ]);
      final own = app.accountStores['man2']!;
      expect(
        await tester.runAsync(own.settings.recordedAgreement),
        currentTermsVersion,
      );
    });

    testWidgets('no file could be opened at start, his session restored: the '
        'status page shows (FNS-002), and no file is opened again behind it '
        '(the Mac\'s finding of 2026-12-10)', (tester) async {
      final sessions = FakeSessionRepository(
        signedInAs: const SignedIn(uid: 'man4', method: SignInMethod.apple),
      );
      final app = await pumpApp(
        tester,
        sessions: sessions,
        store: LocalStore.inMemory(),
        storageFailed: true,
      );
      expect(find.byType(FoundationHomeScreen), findsOneWidget);
      expect(
        find.text(
          'Local storage could not be opened. Nothing is saved on this device.',
        ),
        findsOneWidget,
      );
      expect(byKey('fs-store-not-ready'), findsNothing);
      expect(app.accountStores, isEmpty);
    });

    testWidgets('no file could be opened at start, his session restored and '
        'no agreement to the current terms on the phone: the terms page '
        'offers to sign out of this phone, and then agreeing for the phone '
        'opens the status page, his file never opened (H4)', (tester) async {
      final sessions = FakeSessionRepository(
        signedInAs: const SignedIn(uid: 'man4', method: SignInMethod.apple),
      );
      final app = await pumpApp(
        tester,
        sessions: sessions,
        store: LocalStore.inMemory(),
        storageFailed: true,
        termsAgreed: false,
      );
      expect(find.byType(TermsPage), findsOneWidget);
      await tapVisible(tester, byKey('fs-terms-sign-out'));
      expect(sessions.current, const SignedOut());
      expect(find.byType(TermsPage), findsOneWidget);

      await tapVisible(tester, byKey('fs-terms-box'));
      await tapVisible(tester, byKey('fs-terms-agree'));
      expect(find.byType(TermsPage), findsNothing);
      expect(find.byType(FoundationHomeScreen), findsOneWidget);
      expect(app.accountStores, isEmpty);
    });

    testWidgets('refused for good, he can sign out from the terms page and '
        'use the phone signed out', (tester) async {
      final sessions = FakeSessionRepository()..refuseRecords = true;
      await openSignIn(tester, sessions: sessions);
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);
      expect(find.byType(TermsPage), findsOneWidget);

      await tapVisible(tester, byKey('fs-terms-sign-out'));
      expect(sessions.current, const SignedOut());
      expect(find.byType(TermsPage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
    });

    testWidgets('signed in with the record owed, Settings says it is sent '
        'when the server can be reached, not that it is recorded', (
      tester,
    ) async {
      final sessions = FakeSessionRepository()..reachable = false;
      await openSignIn(tester, sessions: sessions);
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);
      await openSettings(tester);
      expect(
        find.textContaining('sent to your account when the server can be'),
        findsOneWidget,
      );
      expect(find.textContaining('is recorded on your account'), findsNothing);
    });

    testWidgets('a session restored with his file marked as agreed opens '
        'Today, and records nothing again', (tester) async {
      final sessions = FakeSessionRepository(
        signedInAs: const SignedIn(uid: 'man3', method: SignInMethod.google),
      );
      await pumpApp(
        tester,
        sessions: sessions,
        accountStores: <String, LocalStore>{
          'man3': await agreedAccountStore('man3'),
        },
      );
      expect(find.byType(TodayPage), findsOneWidget);
      expect(sessions.agreements, isEmpty);
    });
  });
}
