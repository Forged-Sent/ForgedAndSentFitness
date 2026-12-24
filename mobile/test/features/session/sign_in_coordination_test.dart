import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/session/application/session_actions.dart';
import 'package:forged_and_sent/src/features/terms/application/terms_gate.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';

import '../../support/fs_test_support.dart';

/// The review of S4a slice 2 at `87df3a8` (2026-12-23): a sign-in under way
/// and the app's following of the session never leave him asked twice, or
/// waiting on "Opening" with nothing to tap.
void main() {
  late FakeSessionRepository sessions;
  late ProviderContainer container;

  AccountAgreement agreement() => container.read(accountAgreementProvider);
  ActiveStore stores() => container.read(activeStoreProvider.notifier);
  SessionActions actions() => container.read(sessionActionsProvider);

  /// What the app does at every change of session.
  Future<void> follow() async {
    final now = sessions.current;
    if (now is SignedIn) {
      await stores().showAccount(now.uid);
    } else {
      await stores().showProfile();
    }
    await actions().settleOwedAgreement().catchError((Object _) {});
  }

  setUp(() {
    sessions = FakeSessionRepository();
    container = ProviderContainer(
      overrides: [
        startupStoreProvider.overrideWithValue(testStore()),
        accountStoreOpenerProvider.overrideWithValue(
          (String uid) async => testStore(ownerId: uid),
        ),
        profileStoreOpenerProvider.overrideWithValue(() async => testStore()),
        sessionRepositoryProvider.overrideWithValue(sessions),
        phoneAgreementStoreProvider.overrideWithValue(
          MemoryPhoneAgreementStore(),
        ),
        startupPhoneAgreementProvider.overrideWithValue(
          PhoneAgreement(
            version: currentTermsVersion,
            agreedAt: DateTime(2026, 12, 9),
          ),
        ),
      ],
    );
    // As the app does: it follows the session from the start.
    container.listen<SessionState>(
      currentSessionProvider,
      (SessionState? before, SessionState now) {},
    );
  });
  tearDown(() => container.dispose());

  test('a new account whose name and email are still being sent when the '
      'app follows his new session: he is not asked for the terms a second '
      'time, and his agreement is recorded once', () async {
    sessions.heldAfterCreate = Completer<void>();
    container.read(signInAssentProvider.notifier).set(true);
    final signing = actions().signIn(
      (s) => s.createAccount('new@example.com', 'a long password 1', 'Al'),
    );
    await pumpEventQueue();
    final now = sessions.current;
    expect(now, isA<SignedIn>());
    final uid = (now as SignedIn).uid;

    // The session is published already; the app follows it.
    await follow();
    expect(agreement().asksForTerms, isFalse);
    expect(container.read(termsAgreedProvider), isTrue);

    sessions.heldAfterCreate!.complete();
    await signing;
    expect(agreement().settledFor(uid), isTrue);
    expect(agreement().state, AccountAgreementState.agreed);
    expect(sessions.agreements, <(String, String)>[(uid, currentTermsVersion)]);
  });

  test('his session leaves and comes back to him while his sign-in is '
      'still recording his agreement: once his file is open again, what it '
      'shows is settled, and he is not left on "Opening"', () async {
    sessions.heldRecords = Completer<void>();
    container.read(signInAssentProvider.notifier).set(true);
    final signing = actions()
        .signIn((s) => s.signInWithApple())
        .then<void>((_) {}, onError: (Object _) {});
    await pumpEventQueue();
    final uid = (sessions.current as SignedIn).uid;
    expect(container.read(localStoreProvider).ownerId, uid);

    // Away, and back to the same man, the record still on its way.
    sessions.setCurrent(const SignedOut());
    await follow();
    sessions.setCurrent(SignedIn(uid: uid, method: SignInMethod.apple));
    final back = follow();
    await pumpEventQueue();

    sessions.heldRecords!.complete();
    sessions.heldRecords = null;
    await signing;
    await back;
    await pumpEventQueue();
    expect(container.read(localStoreProvider).ownerId, uid);
    expect(container.read(storeStatusProvider), StoreStatus.ready);
    expect(
      agreement().settledFor(uid) || agreement().asksForTerms,
      isTrue,
      reason: '${agreement().uid} ${agreement().state}',
    );
  });
}
