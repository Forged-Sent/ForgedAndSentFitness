import 'dart:async';

import '../data/phone_agreement_store.dart';
import '../domain/terms.dart';

/// What the start found of the agreement kept on this phone: the store it
/// is kept in, the agreement read from it, and whether that failed.
typedef StartupAgreement = ({
  PhoneAgreementStore store,
  PhoneAgreement? agreement,
  bool failed,
});

/// How long the start waits for the phone's own agreement, for its folder
/// and its file together.
const Duration phoneAgreementWait = Duration(seconds: 10);

/// Opens the store of the phone's own agreement with [open] and reads it,
/// before the first frame, so that the first screen is the terms page when
/// it should be, and only then. [agreeFirst] is kept first: the terms seam
/// of the device tests.
///
/// Neither is waited for longer than [wait] in all. If the folder cannot be
/// reached, or nothing answers in time, [StartupAgreement.failed] is true
/// and the store given keeps nothing: the app then starts as when no file
/// can be opened (FNS-002), on the status page, and an agreement made in
/// that run is not taken for one kept on the phone.
Future<StartupAgreement> phoneAgreementForStart(
  Future<PhoneAgreementStore> Function() open, {
  PhoneAgreement? agreeFirst,
  Duration wait = phoneAgreementWait,
}) async {
  try {
    return await () async {
      final store = await open();
      if (agreeFirst != null) await store.save(agreeFirst);
      return (store: store, agreement: await store.read(), failed: false);
    }().timeout(wait);
  } catch (_) {
    return (store: MemoryPhoneAgreementStore(), agreement: null, failed: true);
  }
}
