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
import 'package:forged_and_sent/src/app/shell_destinations.dart';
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
}) async {
  final app = await pumpApp(tester, sessions: sessions, textScale: textScale);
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
    final app = await openSignIn(tester);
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

    app.sessions.setCurrent(const SignedOut());
    await tester.pumpAndSettle();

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
    await pumpApp(tester, sessions: sessions);
    await openJournal(tester);
    await tapVisible(
      tester,
      find.byKey(const ValueKey<String>('fs-journal-new')),
    );
    expect(find.byType(JournalEntryPage), findsOneWidget);

    sessions.setCurrent(const SignedOut());
    await tester.pumpAndSettle();

    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
  });
}
