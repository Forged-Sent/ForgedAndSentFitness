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
/// for: the app may go past the terms page.
final termsAgreedProvider = Provider<bool>((ref) {
  final agreement = ref.watch(phoneAgreementProvider);
  return agreement != null && agreement.covers(ref.watch(termsVersionProvider));
});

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
    await ref.read(phoneAgreementStoreProvider).save(agreement);
    state = agreement;
    return agreement;
  }
}
