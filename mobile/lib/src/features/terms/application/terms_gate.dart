import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock.dart';
import '../data/phone_agreement_store.dart';
import '../domain/terms.dart';

/// App-scoped: the store of the agreement made on this phone. `main` opens
/// it before the first frame; tests supply their own.
final phoneAgreementStoreProvider = Provider<PhoneAgreementStore>(
  (ref) =>
      throw StateError('phoneAgreementStoreProvider was not given a store.'),
);

/// The agreement the phone held when the app started, read before the first
/// frame, so the first screen is the right one. `main` and the tests supply
/// it.
final startupPhoneAgreementProvider = Provider<PhoneAgreement?>(
  (ref) => throw StateError('startupPhoneAgreementProvider was not given.'),
);

/// The version this build asks him to agree to. A test can ask for another
/// to see what a new version does.
final termsVersionProvider = Provider<String>((ref) => currentTermsVersion);

/// The agreement kept on this phone, as it is now.
final phoneAgreementProvider =
    NotifierProvider<PhoneAgreementNotifier, PhoneAgreement?>(
      PhoneAgreementNotifier.new,
    );

/// True when the phone holds an agreement to the version this build asks
/// for, and the account signed in, if any, is not known to lack its own:
/// the app may go past the terms page.
final termsAgreedProvider = Provider<bool>((ref) {
  final agreement = ref.watch(phoneAgreementProvider);
  if (agreement == null || !agreement.covers(ref.watch(termsVersionProvider))) {
    return false;
  }
  return !ref.watch(accountAgreementProvider).asksForTerms;
});

/// What the account signed in has of an agreement to the current version,
/// as his own file shows it (FNS-005, "Sign-in and the session"; the second
/// fix round of S4a slice 2, 2026-12-10).
enum AccountAgreementState {
  /// Nobody is signed in, or his file has not been read yet: the phone's
  /// own agreement decides.
  notKnown,

  /// His file marks the version as recorded on his account: he agreed on
  /// this phone, signed in, and the server holds it.
  agreed,

  /// His file notes the version as owed: he agreed on this phone, signed
  /// in, and the record is made when the server is next reached.
  owed,

  /// His file could not be read. The app shows nothing of his and offers
  /// to try again.
  unreadable,

  /// His file has neither: nothing shows that this account agreed on this
  /// phone. The phone's own agreement, which may be another man's, is never
  /// taken for his: the terms page asks him.
  needed,

  /// The server refused the record of his agreement for good, and his file
  /// marks that he must agree again. The terms page asks him, and says so,
  /// now and at every start until a record is made (K59, K73 and K78).
  refused,

  /// He agreed again, and the server refused that for good too. The terms
  /// page says so and offers to sign out of this phone (K72, choice A). The
  /// mark stays in his file, so the next start asks him again.
  refusedAgain,
}

/// [AccountAgreementState] for one account.
class AccountAgreement {
  const AccountAgreement(this.uid, this.state);

  static const AccountAgreement notKnown = AccountAgreement(
    null,
    AccountAgreementState.notKnown,
  );

  /// The account it is about; null when nobody's.
  final String? uid;
  final AccountAgreementState state;

  /// Whether the terms page must ask before the app goes on.
  bool get asksForTerms =>
      state == AccountAgreementState.needed ||
      state == AccountAgreementState.refused ||
      state == AccountAgreementState.refusedAgain;

  /// Whether his file shows that [uid] agreed (recorded or owed): only then
  /// may the app show anything of his.
  bool settledFor(String uid) =>
      this.uid == uid &&
      (state == AccountAgreementState.agreed ||
          state == AccountAgreementState.owed);
}

/// The account's agreement, as `SessionActions` last found it in his file.
final accountAgreementProvider =
    NotifierProvider<AccountAgreementNotifier, AccountAgreement>(
      AccountAgreementNotifier.new,
    );

class AccountAgreementNotifier extends Notifier<AccountAgreement> {
  @override
  AccountAgreement build() => AccountAgreement.notKnown;

  void set(AccountAgreement agreement) => state = agreement;
}

/// How long "I agree" waits for the phone to keep the agreement.
const Duration phoneAgreementSaveWait = Duration(seconds: 10);

class PhoneAgreementNotifier extends Notifier<PhoneAgreement?> {
  @override
  PhoneAgreement? build() => ref.watch(startupPhoneAgreementProvider);

  /// He ticked the box and tapped "I agree": the version and the time are
  /// kept on the phone, and nothing else. Nothing is sent.
  ///
  /// The caller makes sure that anything owed to his account is written
  /// first (FNS-005, K16): this is the last step, so that an app killed
  /// before it shows the page again.
  Future<PhoneAgreement> agree() async {
    final agreement = PhoneAgreement(
      version: ref.read(termsVersionProvider),
      agreedAt: ref.read(clockProvider).now(),
    );
    // Not waited for without end: a phone that does not answer leaves him
    // a page he can use, to try again or to sign out. The save itself goes
    // on, and the store makes the next one after it.
    await ref
        .read(phoneAgreementStoreProvider)
        .save(agreement)
        .timeout(phoneAgreementSaveWait);
    state = agreement;
    return agreement;
  }
}
