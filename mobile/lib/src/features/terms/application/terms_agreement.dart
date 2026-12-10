import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../session/application/session.dart';
import 'terms_gate.dart';

/// How long a record on the server is waited for before it is taken as
/// owed. With Firestore's own cache off, a write the server cannot be
/// reached for would otherwise wait for as long as the network is gone.
const Duration agreementRecordWait = Duration(seconds: 10);

/// He agreed to the version of the terms this build asks for, on the terms
/// page (FNS-005, "The terms before sign-in", and K16 as fixed on
/// 2026-12-09).
///
/// Signed in, his account's own record of that version comes first: made
/// on the server, or, when the server cannot be reached, noted in his
/// account's own file as owed (the version and nothing else). The phone's
/// own copy is kept last, so an app killed between the two asks again at
/// the next start, and agreeing again records nothing twice. Signed out,
/// only the phone's copy is kept: an agreement made on the phone is never
/// sent, and an account makes its own at its sign-in.
Future<void> agreeToCurrentTerms(WidgetRef ref) async {
  final version = ref.read(termsVersionProvider);
  if (ref.read(currentSessionProvider) is SignedIn) {
    await recordAgreementOrNoteIt(ref, version);
  }
  await ref.read(phoneAgreementProvider.notifier).agree();
}

/// Makes the signed-in account's record of [version] on the server; if the
/// server cannot be reached, notes in his own file that it is owed.
Future<void> recordAgreementOrNoteIt(WidgetRef ref, String version) async {
  final settings = ref.read(localStoreProvider).settings;
  final result = await ref
      .read(sessionRepositoryProvider)
      .recordAgreement(version)
      .timeout(
        agreementRecordWait,
        onTimeout: () => AgreementRecord.unreachable,
      );
  if (result == AgreementRecord.recorded) {
    await settings.clearOwedAgreement(version);
  } else {
    await settings.setOwedAgreement(version);
  }
}

/// Makes the record his account's own file notes as owed, if there is one
/// and he is signed in. Run at every start and every return to the app,
/// so the record is made when the server is next reached. Making it twice
/// changes nothing: a record already on the server counts as made.
///
/// Which part of the app holds the sync worker back until this is done is
/// known problem K36 of FNS-005: no sync worker exists yet.
Future<void> settleOwedAgreement(WidgetRef ref) async {
  if (ref.read(currentSessionProvider) is! SignedIn) return;
  final owed = await ref.read(localStoreProvider).settings.owedAgreement();
  if (owed == null) return;
  await recordAgreementOrNoteIt(ref, owed);
}
