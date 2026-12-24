import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/shell_destinations.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';
import 'package:forged_and_sent/src/features/journal/presentation/journal_entry_page.dart';
import 'package:forged_and_sent/src/features/session/application/send_gate.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/session/presentation/email_pages.dart';
import 'package:forged_and_sent/src/features/session/presentation/sign_in_page.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';
import 'package:forged_and_sent/src/features/terms/application/terms_gate.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';
import 'package:forged_and_sent/src/features/terms/presentation/terms_page.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:go_router/go_router.dart';

import '../../support/fs_test_support.dart';

/// The eleven High findings of the review of S4a slice 2 at `bf89282`, each
/// with the test that failed before its fix (the maintainer's fix round of
/// 2026-12-16).
Finder byKey(String key) => find.byKey(ValueKey<String>(key));

final Finder signInBox = byKey('fs-sign-in-terms-box');
final Finder appleButton = byKey('fs-sign-in-apple');
final Finder retry = byKey('fs-store-retry');
final Finder leave = byKey('fs-store-sign-out');

/// Settings that fail or hang when the test says so.
class FaultySettings extends MemorySettingsRepository {
  bool unreadable = false;
  bool failNotes = false;

  /// While set, his file does not answer.
  Completer<void>? hang;

  @override
  Future<String?> recordedAgreement() async {
    if (unreadable) throw StateError('The test refused this read.');
    return super.recordedAgreement();
  }

  /// How many times his agreement was asked of the file, and how many of
  /// those reads were refused.
  int asks = 0;
  int refused = 0;

  @override
  Future<bool> mustAgreeAgain() async {
    asks++;
    await hang?.future;
    if (unreadable) {
      refused++;
      throw StateError('The test refused this read.');
    }
    return super.mustAgreeAgain();
  }

  @override
  Future<void> setOwedAgreement(String version) async {
    await hang?.future;
    if (failNotes) throw StateError('The test refused this write.');
    await super.setOwedAgreement(version);
  }
}

LocalStore storeWith(
  String uid,
  SettingsRepository settings, {
  void Function()? onClose,
}) {
  final plain = testStore(ownerId: uid);
  return LocalStore(
    ownerId: uid,
    days: plain.days,
    journal: plain.journal,
    settings: settings,
    workouts: plain.workouts,
    close: () async => onClose?.call(),
  );
}

/// A repository whose session changes in the first turn after it is read.
class _MovesOnWhenRead extends FakeSessionRepository {
  _MovesOnWhenRead()
    : super(
        signedInAs: const SignedIn(uid: 'man1', method: SignInMethod.apple),
      );

  bool armed = false;

  SessionState get now => super.current;

  @override
  SessionState get current {
    final read = super.current;
    if (armed) {
      armed = false;
      scheduleMicrotask(() => setCurrent(const SignedOut()));
    }
    return read;
  }
}

const SignedIn man1 = SignedIn(uid: 'man1', method: SignInMethod.apple);

Future<AppHarness> openSignIn(
  WidgetTester tester, {
  FakeSessionRepository? sessions,
  Map<String, LocalStore>? accountStores,
  Future<LocalStore> Function(String uid)? openAccount,
}) async {
  final app = await pumpApp(
    tester,
    sessions: sessions,
    accountStores: accountStores,
    openAccount: openAccount,
  );
  await openSettings(tester);
  await tapVisible(tester, byKey('fs-settings-sign-in'));
  expect(find.byType(SignInPage), findsOneWidget);
  return app;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('1. no file could be opened at start: he cannot sign in behind '
      'the status page, no account file is opened, and the page says why', (
    tester,
  ) async {
    final app = await pumpApp(
      tester,
      store: LocalStore.inMemory(),
      storageFailed: true,
    );
    final status = find.byType(FoundationHomeScreen);
    expect(status, findsOneWidget);
    GoRouter.of(tester.element(status)).go(ShellDestinations.signInPath);
    await tester.pumpAndSettle();
    await tapVisible(tester, signInBox);
    await tapVisible(tester, appleButton);

    expect(app.sessions.attempts, isEmpty);
    expect(app.sessions.current, const SignedOut());
    expect(app.accountStores, isEmpty);
    expect(
      find.textContaining('Close the app and open it again'),
      findsOneWidget,
    );
  });

  testWidgets('1b. no file could be opened at start, his session restored: '
      'the status page is all the app shows him, with no tab bar and no '
      'other place to go, so he enters nothing on the store that keeps '
      'nothing; once he signs out, the phone is the signed-out visitor\'s '
      'again, as FNS-002 has it, with nothing of his in it', (tester) async {
    final sessions = FakeSessionRepository(signedInAs: man1);
    await pumpApp(
      tester,
      sessions: sessions,
      store: LocalStore.inMemory(),
      storageFailed: true,
    );
    final status = find.byType(FoundationHomeScreen);
    expect(status, findsOneWidget);
    expect(find.byType(FsShell), findsNothing);
    for (final place in <String>[
      ShellDestinations.todayPath,
      ShellDestinations.trainPath,
      ShellDestinations.journalNewPath,
      ShellDestinations.settingsPath,
      ShellDestinations.signInPath,
    ]) {
      GoRouter.of(tester.element(status)).go(place);
      await tester.pumpAndSettle();
      expect(status, findsOneWidget, reason: place);
      expect(find.byType(FsShell), findsNothing, reason: place);
    }
    expect(find.byType(JournalEntryPage), findsNothing);
    expect(find.byType(TodayPage), findsNothing);
    // Back leaves nothing behind it to go to.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsNothing);

    await tapVisible(tester, byKey('fs-status-sign-out'));
    expect(sessions.current, const SignedOut());
    // Signed out: the status page still, now with the tabs around it.
    expect(status, findsOneWidget);
    expect(find.byType(FsShell), findsOneWidget);
    expect(find.text('Close the app and open it again.'), findsOneWidget);
  });

  test('2. an account whose id is the word the stand-in store once used is '
      'an account: its file is closed when its session ends', () async {
    var closes = 0;
    final profile = testStore();
    final container = ProviderContainer(
      overrides: [
        startupStoreProvider.overrideWithValue(
          storeWith(
            'preview',
            MemorySettingsRepository(),
            onClose: () => closes++,
          ),
        ),
        accountStoreOpenerProvider.overrideWithValue(
          (String uid) async => testStore(ownerId: uid),
        ),
        profileStoreOpenerProvider.overrideWithValue(() async => profile),
      ],
    );
    addTearDown(container.dispose);
    await container.read(activeStoreProvider.notifier).showProfile();
    await pumpEventQueue();
    expect(container.read(localStoreProvider), same(profile));
    expect(closes, 1);
    // No account's id can be the stand-in's: it is not letters and digits.
    expect(ActiveStore.isAccountOwner('preview'), isTrue);
    expect(ActiveStore.isAccountOwner(LocalStore.inMemory().ownerId), isFalse);
    expect(
      RegExp(r'^[A-Za-z0-9]+$').hasMatch(LocalStore.inMemory().ownerId),
      isFalse,
    );
  });

  testWidgets('3. the box ticked by one visitor is cleared when he goes to '
      'another tab: whoever comes back ticks it himself', (tester) async {
    final app = await openSignIn(tester);
    await tapVisible(tester, signInBox);
    await openTab(tester, 'Walk');
    await openTab(tester, 'Today');
    expect(find.byType(SignInPage), findsOneWidget);
    expect(tester.widget<FsButton>(appleButton).onPressed, isNull);

    // The same from the email screen, which leads back to the box.
    await tapVisible(tester, signInBox);
    await tapVisible(tester, byKey('fs-sign-in-email'));
    expect(find.byType(EmailSignInPage), findsOneWidget);
    await openTab(tester, 'Walk');
    await openTab(tester, 'Today');
    expect(find.byType(EmailSignInPage), findsNothing);
    expect(find.byType(SignInPage), findsOneWidget);
    expect(tester.widget<FsButton>(appleButton).onPressed, isNull);
    expect(app.sessions.attempts, isEmpty);
  });

  group('4. his file fails after the sign-in itself', () {
    testWidgets('the note cannot be written: the terms page asks him, never '
        'left on "Opening"', (tester) async {
      final settings = FaultySettings()..failNotes = true;
      final app = await openSignIn(
        tester,
        accountStores: <String, LocalStore>{
          'appleUid1': storeWith('appleUid1', settings),
        },
      );
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);
      expect(byKey('fs-store-not-ready'), findsNothing);
      expect(find.byType(TermsPage), findsOneWidget);
      expect(app.sessions.agreements, isEmpty);

      settings.failNotes = false;
      await tapVisible(tester, byKey('fs-terms-box'));
      await tapVisible(tester, byKey('fs-terms-agree'));
      expect(find.byType(TodayPage), findsOneWidget);
      expect(app.sessions.agreements, <(String, String)>[
        ('appleUid1', currentTermsVersion),
      ]);
    });

    testWidgets('nor read: Try again and Sign out are offered', (tester) async {
      final settings = FaultySettings()
        ..failNotes = true
        ..unreadable = true;
      await openSignIn(
        tester,
        accountStores: <String, LocalStore>{
          'appleUid1': storeWith('appleUid1', settings),
        },
      );
      await tapVisible(tester, signInBox);
      await tapVisible(tester, appleButton);
      expect(retry, findsOneWidget);
      expect(leave, findsOneWidget);
    });
  });

  testWidgets('5. his file will not open after the start: he can sign out '
      'and use the phone signed out', (tester) async {
    final app = await openSignIn(
      tester,
      openAccount: (uid) async => throw StateError('corrupt'),
    );
    await tapVisible(tester, signInBox);
    await tapVisible(tester, appleButton);
    expect(app.sessions.current, isA<SignedIn>());
    expect(retry, findsOneWidget);

    await tapVisible(tester, leave);
    expect(app.sessions.current, const SignedOut());
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('6. his file opens but his agreement cannot be read: nothing of '
      'his is shown, and he can sign out', (tester) async {
    final app = await pumpApp(
      tester,
      sessions: FakeSessionRepository(signedInAs: man1),
      accountStores: <String, LocalStore>{
        'man1': storeWith('man1', FaultySettings()..unreadable = true),
      },
    );
    expect(find.byType(TodayPage), findsNothing);
    expect(retry, findsOneWidget);

    await tapVisible(tester, leave);
    expect(app.sessions.current, const SignedOut());
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('7. refused for good, he agreed again with no network: the next '
      'start, still offline, asks him again; he is not asked twice in one '
      'run (K78)', (tester) async {
    final sessions = FakeSessionRepository(signedInAs: man1)..reachable = false;
    final own = testStore(ownerId: 'man1');
    await own.settings.markAgreementRefused(currentTermsVersion);
    var app = await pumpApp(
      tester,
      sessions: sessions,
      accountStores: <String, LocalStore>{'man1': own},
    );
    await tapVisible(tester, byKey('fs-terms-box'));
    await tapVisible(tester, byKey('fs-terms-agree'));
    expect(find.byType(TodayPage), findsOneWidget);
    await backgroundAndResume(tester);
    expect(find.byType(TodayPage), findsOneWidget);

    app = await relaunchApp(tester, app);
    expect(find.byType(TermsPage), findsOneWidget);
    expect(byKey('fs-terms-refused'), findsOneWidget);
    expect(await own.settings.mustAgreeAgain(), isTrue);
    expect(await own.settings.owedAgreement(), currentTermsVersion);

    sessions.reachable = true;
    await tapVisible(tester, byKey('fs-terms-box'));
    await tapVisible(tester, byKey('fs-terms-agree'));
    expect(find.byType(TodayPage), findsOneWidget);
    expect(await own.settings.mustAgreeAgain(), isFalse);
    expect(app.sessions.agreements, hasLength(1));
  });

  testWidgets('8. two versions agreed offline, one after the other, with a '
      'restart between: both records are made once the server is reached', (
    tester,
  ) async {
    final sessions = FakeSessionRepository(signedInAs: man1)..reachable = false;
    var app = await pumpApp(tester, sessions: sessions);
    await tapVisible(tester, byKey('fs-terms-box'));
    await tapVisible(tester, byKey('fs-terms-agree'));
    app = await relaunchApp(tester, app, termsVersion: 'placeholder-2');
    await tapVisible(tester, byKey('fs-terms-box'));
    await tapVisible(tester, byKey('fs-terms-agree'));
    expect(find.byType(TodayPage), findsOneWidget);

    sessions.reachable = true;
    app = await relaunchApp(tester, app, termsVersion: 'placeholder-2');
    expect(find.byType(TodayPage), findsOneWidget);
    expect(sessions.agreements, <(String, String)>[
      ('man1', currentTermsVersion),
      ('man1', 'placeholder-2'),
    ]);
    final own = app.accountStores['man1']!;
    expect(await own.settings.owedAgreement(), isNull);
    expect(await own.settings.recordedAgreement(), 'placeholder-2');
  });

  test('9. the send gate asks who is signed in and hands off with nothing in '
      'between: a session that changes in the next turn is too late to be '
      'missed', () async {
    final sessions = _MovesOnWhenRead();
    final own = testStore(ownerId: 'man1');
    await own.settings.markAgreementRecorded(currentTermsVersion);
    final container = ProviderContainer(
      overrides: [
        startupStoreProvider.overrideWithValue(own),
        sessionRepositoryProvider.overrideWithValue(sessions),
        startupPhoneAgreementProvider.overrideWithValue(null),
        phoneAgreementStoreProvider.overrideWithValue(
          MemoryPhoneAgreementStore(),
        ),
      ],
    );
    addTearDown(container.dispose);
    sessions.armed = true;
    SessionState? atHandOff;
    final sent = await container
        .read(sendGateProvider)
        .admit(own, () => atHandOff = sessions.now);
    expect(sent, isTrue);
    expect(atHandOff, man1);
    // The change that came right after closes the gate for the next one.
    expect(await container.read(sendGateProvider).admit(own, () {}), isFalse);
  });

  testWidgets('10. agreed offline, then the network comes back while he stays '
      'in the app: the record is made and the note goes, with few tries '
      'meanwhile', (tester) async {
    final sessions = FakeSessionRepository(signedInAs: man1)..reachable = false;
    final app = await pumpApp(tester, sessions: sessions);
    await tapVisible(tester, byKey('fs-terms-box'));
    await tapVisible(tester, byKey('fs-terms-agree'));
    expect(find.byType(TodayPage), findsOneWidget);
    final own = app.accountStores['man1']!;

    for (var minute = 0; minute < 60; minute++) {
      await tester.pump(const Duration(minutes: 1));
    }
    expect(sessions.recordCalls, inInclusiveRange(5, 20));
    expect(await own.settings.owedAgreement(), currentTermsVersion);

    sessions.reachable = true;
    for (var minute = 0; minute < 6; minute++) {
      await tester.pump(const Duration(minutes: 1));
    }
    expect(await own.settings.owedAgreement(), isNull);
    expect(sessions.agreements, hasLength(1));

    // Nothing owed: nothing more is asked of the server.
    final calls = sessions.recordCalls;
    await tester.pump(const Duration(hours: 1));
    expect(sessions.recordCalls, calls);
  });

  testWidgets('5. his file cannot be opened at a start with his session '
      'restored: the status page lets him sign out, so the next start can '
      'open the signed-out profile', (tester) async {
    final sessions = FakeSessionRepository(signedInAs: man1);
    final app = await pumpApp(
      tester,
      sessions: sessions,
      store: LocalStore.inMemory(),
      storageFailed: true,
    );
    expect(find.byType(FoundationHomeScreen), findsOneWidget);
    await tapVisible(tester, byKey('fs-status-sign-out'));
    expect(sessions.current, const SignedOut());
    expect(byKey('fs-status-sign-out'), findsNothing);
    expect(find.text('Close the app and open it again.'), findsOneWidget);
    expect(app.accountStores, isEmpty);
  });

  testWidgets('10. coming back to the app when his file cannot be read for a '
      'moment leaves him on the page he is on', (tester) async {
    final settings = FaultySettings();
    await settings.markAgreementRecorded(currentTermsVersion);
    await pumpApp(
      tester,
      sessions: FakeSessionRepository(signedInAs: man1),
      accountStores: <String, LocalStore>{'man1': storeWith('man1', settings)},
    );
    await openSettings(tester);
    final page = tester.element(find.byType(SettingsPage));

    settings.unreadable = true;
    final asksBefore = settings.asks;
    for (final state in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    // The return to the app did ask his file, and was refused.
    expect(settings.asks, greaterThan(asksBefore));
    expect(settings.refused, greaterThan(0));
    expect(retry, findsNothing);
    expect(tester.element(find.byType(SettingsPage)), same(page));

    // It is tried again behind the page, and that read answers.
    settings.unreadable = false;
    final refusedBefore = settings.refused;
    final asksAtRetry = settings.asks;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(settings.asks, greaterThan(asksAtRetry));
    expect(settings.refused, refusedBefore);
    expect(tester.element(find.byType(SettingsPage)), same(page));

    // Settled: nothing more is planned.
    final asksSettled = settings.asks;
    await tester.pump(const Duration(hours: 1));
    await tester.pumpAndSettle();
    expect(settings.asks, asksSettled);
  });

  testWidgets('10. a try behind the page that cannot read his file leaves him '
      'where he is, and is made again', (tester) async {
    final settings = FaultySettings();
    final sessions = FakeSessionRepository(signedInAs: man1)..reachable = false;
    await pumpApp(
      tester,
      sessions: sessions,
      accountStores: <String, LocalStore>{'man1': storeWith('man1', settings)},
    );
    await tapVisible(tester, byKey('fs-terms-box'));
    await tapVisible(tester, byKey('fs-terms-agree'));
    expect(find.byType(TodayPage), findsOneWidget);

    settings.unreadable = true;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);

    settings.unreadable = false;
    sessions.reachable = true;
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(sessions.agreements, hasLength(1));
    expect(await settings.owedAgreement(), isNull);
  });

  testWidgets('11. a read of his file that never answers: he is offered a way '
      'out, can use the phone signed out, and coming back is offered Try '
      'again; his file is never opened beside the old handle, and opens '
      'once the old one is closed', (tester) async {
    final settings = FaultySettings();
    await settings.markAgreementRecorded(currentTermsVersion);
    settings.hang = Completer<void>();
    var closes = 0;
    var opens = 0;
    final sessions = FakeSessionRepository(signedInAs: man1);
    await pumpApp(
      tester,
      sessions: sessions,
      openAccount: (uid) async {
        opens++;
        // Never two handles on one file.
        expect(closes, opens - 1);
        return storeWith(uid, settings, onClose: () => closes++);
      },
    );
    expect(find.text('Opening your file on this phone…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(retry, findsOneWidget);

    await tapVisible(tester, leave);
    expect(find.byType(TodayPage), findsOneWidget);
    expect(closes, 0);

    // He signs in again while the old read still hangs.
    sessions.setCurrent(man1);
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsNothing);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(retry, findsOneWidget);
    expect(leave, findsOneWidget);
    expect(opens, 1);

    // The read ends at last: the old handle closes, and his file opens.
    final hung = settings.hang!;
    settings.hang = null;
    hung.complete();
    await tester.pumpAndSettle();
    expect(closes, 1);
    expect(opens, 2);
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('11. a sign-in into a file that hangs ends, so he can sign in '
      'with another account', (tester) async {
    final hanging = FaultySettings()..hang = Completer<void>();
    final app = await openSignIn(
      tester,
      accountStores: <String, LocalStore>{
        'appleUid1': storeWith('appleUid1', hanging),
      },
    );
    await tapVisible(tester, signInBox);
    await tapVisible(tester, appleButton);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    await tapVisible(tester, leave);
    expect(find.byType(TodayPage), findsOneWidget);

    await openSettings(tester);
    await tapVisible(tester, byKey('fs-settings-sign-in'));
    await tapVisible(tester, signInBox);
    await tapVisible(tester, byKey('fs-sign-in-google'));
    expect(find.byType(TodayPage), findsOneWidget);
    expect(
      app.sessions.agreements,
      contains(('googleUid1', currentTermsVersion)),
    );
  });
}
