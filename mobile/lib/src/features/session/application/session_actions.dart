import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/active_store.dart';
import '../../../app/local_store.dart';
import '../../terms/application/terms_gate.dart';
import 'session.dart';

/// How long a record on the server is waited for before it is taken as
/// owed. With Firestore's own cache off, a write the server cannot be
/// reached for would otherwise wait for as long as the network is gone.
const Duration agreementRecordWait = Duration(seconds: 10);

/// One way in: one of the repository's sign-in calls.
typedef SignInAttempt = Future<SignedIn> Function(SessionRepository sessions);

/// The 18+ terms box on the sign-in screen, ticked for the sign-in under
/// way. The email screens and the sign-in itself need it; it is cleared
/// once he is signed in.
final signInAssentProvider = NotifierProvider<SignInAssent, bool>(
  SignInAssent.new,
);

class SignInAssent extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool ticked) => state = ticked;
}

/// What the app does about his session and his agreement, from the app's
/// own scope: a page that is left halfway does not cut a sign-in short.
final sessionActionsProvider = Provider<SessionActions>(SessionActions.new);

class SessionActions {
  SessionActions(this._ref);

  final Ref _ref;
  bool _signingIn = false;

  /// Signs him in with [attempt], then opens his own file and records his
  /// agreement on his account (FNS-005, "Sign-in and the session").
  ///
  /// In this order: the box must be ticked; the sign-in; his own file
  /// opened, or made at his first sign-in on this phone, in place of the
  /// signed-out profile's; a note in that file that his agreement to the
  /// current version is owed, so that nothing can lose it; the record on
  /// the server, for that account and no other, and the note taken away
  /// once it is made. Nothing is copied from the phone's own agreement, so
  /// on a phone two men share, one man's agreement is never recorded
  /// against the other's account. One sign-in at a time.
  ///
  /// A sign-in that fails or is cancelled throws [SessionFailure] before
  /// anything is opened or recorded: he is where he was.
  Future<SignedIn> signIn(SignInAttempt attempt) async {
    if (!_ref.read(signInAssentProvider)) {
      throw const SessionFailure(SessionProblem.termsNotAgreed);
    }
    if (_signingIn) {
      throw const SessionFailure(SessionProblem.alreadyUnderWay);
    }
    _signingIn = true;
    try {
      final signedIn = await attempt(_ref.read(sessionRepositoryProvider));
      await _ref.read(activeStoreProvider.notifier).showAccount(signedIn.uid);
      final store = _ownStore(signedIn.uid);
      if (store != null) {
        final version = _ref.read(termsVersionProvider);
        await store.settings.setOwedAgreement(version);
        await _record(store, signedIn.uid, version);
      }
      _ref.read(signInAssentProvider.notifier).set(false);
      return signedIn;
    } finally {
      _signingIn = false;
    }
  }

  /// He agreed to the version of the terms this build asks for, on the
  /// terms page (FNS-005, "The terms before sign-in", and K16 as fixed on
  /// 2026-12-09).
  ///
  /// Signed in, his account comes first: the note in his own file that the
  /// record of this version is owed, then the record on the server, which
  /// takes the note away once it is made. The phone's own copy is kept
  /// last, so an app killed before it asks again at the next start, and
  /// agreeing again records nothing twice. A record the server refuses for
  /// good is not taken as made: the phone's copy is not kept, and this
  /// throws. Signed out, only the phone's copy is kept: an agreement made
  /// on the phone is never sent, and an account makes its own at its
  /// sign-in.
  Future<void> agreeToCurrentTerms() async {
    final version = _ref.read(termsVersionProvider);
    final session = _ref.read(currentSessionProvider);
    if (session is SignedIn) {
      final store = _ownStore(session.uid);
      if (store == null) {
        throw const SessionFailure(SessionProblem.unknown);
      }
      await store.settings.setOwedAgreement(version);
      final result = await _record(store, session.uid, version);
      if (result == AgreementRecord.refused) {
        throw const SessionFailure(SessionProblem.refused);
      }
    }
    await _ref.read(phoneAgreementProvider.notifier).agree();
  }

  /// Makes the record his own file notes as owed, if there is one: at every
  /// start, every return to the app and every new store shown. A sign-in
  /// cut short after the sign-in and before the note was written leaves
  /// neither a note nor a mark that a record was made: that, too, is owed,
  /// for the version the phone holds an agreement to. On any failure the
  /// note is left as it is.
  ///
  /// Which part of the app holds the sync worker back until this is done is
  /// known problem K36 of FNS-005: no sync worker exists yet.
  Future<void> settleOwedAgreement() async {
    final session = _ref.read(currentSessionProvider);
    if (session is! SignedIn) return;
    final store = _ownStore(session.uid);
    if (store == null) return;
    var owed = await store.settings.owedAgreement();
    if (owed == null && await store.settings.recordedAgreement() == null) {
      final phone = _ref.read(phoneAgreementProvider);
      final version = _ref.read(termsVersionProvider);
      if (phone != null && phone.covers(version)) owed = version;
    }
    if (owed == null) return;
    await _record(store, session.uid, owed);
  }

  /// His own store, if it is the one shown and ready; otherwise null.
  LocalStore? _ownStore(String uid) {
    final store = _ref.read(activeStoreProvider);
    if (store.ownerId != uid) return null;
    if (_ref.read(storeStatusProvider) != StoreStatus.ready) return null;
    return store;
  }

  /// The record of [version] on [uid]'s account. When it is made, the note
  /// in [store] is taken away and the version marked as recorded, if
  /// [store] is still the one shown; otherwise the note stays for the next
  /// time his file is open.
  Future<AgreementRecord> _record(
    LocalStore store,
    String uid,
    String version,
  ) async {
    final result = await _ref
        .read(sessionRepositoryProvider)
        .recordAgreement(version, uid: uid)
        .timeout(
          agreementRecordWait,
          onTimeout: () => AgreementRecord.unreachable,
        );
    if (result == AgreementRecord.recorded &&
        identical(_ref.read(activeStoreProvider), store)) {
      await store.settings.setRecordedAgreement(version);
      await store.settings.clearOwedAgreement(version);
    }
    return result;
  }
}

/// What the screens say for each [SessionProblem]. Null: say nothing.
String? sessionProblemText(SessionProblem problem) => switch (problem) {
  SessionProblem.cancelled => null,
  SessionProblem.wrongCredentials =>
    'That email and password do not match an account.',
  SessionProblem.emailInUse =>
    'That did not work. If you already have an account, sign in, or use '
        'Forgot password.',
  SessionProblem.weakPassword => 'Choose a stronger password.',
  SessionProblem.tooManyAttempts =>
    'Too many tries. Sign-in is paused for a while; try again later.',
  SessionProblem.invalidEmail => 'That is not an email address.',
  SessionProblem.network =>
    'The server could not be reached. Try again when you are online.',
  SessionProblem.notAvailable =>
    'Sign-in needs the local emulator suite in this build.',
  SessionProblem.termsNotAgreed => 'Tick the box first.',
  SessionProblem.alreadyUnderWay => 'A sign-in is already under way.',
  SessionProblem.refused => 'The server refused that. Try again later.',
  SessionProblem.unknown => 'That did not work. Try again.',
};
