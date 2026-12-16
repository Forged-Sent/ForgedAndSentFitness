import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/active_store.dart';
import '../../../app/local_store.dart';
import '../../terms/application/terms_gate.dart';
import 'send_gate.dart';
import 'session.dart';

/// One way in: one of the repository's sign-in calls.
typedef SignInAttempt = Future<SignedIn> Function(SessionRepository sessions);

/// The 18+ terms box on the sign-in screen, ticked for the visit to the
/// sign-in screens under way. The email screens and the sign-in itself need
/// it. It is cleared once he is signed in, when the sign-in screens are
/// left, and whenever the owner shown changes, so the next person to open
/// them ticks it himself.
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

  /// The account whose sign-in is under way, if one is: one at a time.
  String? _signingIn;
  bool _attempting = false;

  /// Signs him in with [attempt], then opens his own file and records his
  /// agreement on his account (FNS-005, "Sign-in and the session").
  ///
  /// In this order: the box must be ticked when the attempt starts; the
  /// sign-in, after which the tick is cleared; his own file opened, or made at his
  /// first sign-in on this phone, in place of the signed-out profile's,
  /// only while the session is still his; a note in that file that his
  /// agreement to the current version is owed, so that nothing can lose it;
  /// the record on the server, for that account and no other, and the note
  /// taken away once it is made. Nothing is copied from the phone's own
  /// agreement, so on a phone two men share, one man's agreement is never
  /// recorded against the other's account. One sign-in at a time.
  ///
  /// A sign-in that fails or is cancelled throws [SessionFailure] before
  /// anything is opened or recorded: he is where he was. A session that changed while the sign-in finished
  /// throws [SessionProblem.unknown]: whoever the session now names is the
  /// one shown. A record the server refuses for good does not undo the
  /// sign-in: a mark that he must agree again takes the note's place and
  /// the terms page asks him, and says why (see
  /// [AccountAgreementState.refused]).
  Future<SignedIn> signIn(SignInAttempt attempt) async {
    if (!_ref.read(signInAssentProvider)) {
      throw const SessionFailure(SessionProblem.termsNotAgreed);
    }
    if (_attempting) {
      throw const SessionFailure(SessionProblem.alreadyUnderWay);
    }
    _attempting = true;
    try {
      final sessions = _ref.read(sessionRepositoryProvider);
      final signedIn = await attempt(sessions);
      // The session is the one authority on whose file is shown: if it
      // moved on while the sign-in finished, this sign-in opens nothing.
      if (!_isCurrent(signedIn.uid)) {
        throw const SessionFailure(SessionProblem.unknown);
      }
      _signingIn = signedIn.uid;
      // He is in: the tick was his, and is not left for anyone after him.
      _ref.read(signInAssentProvider.notifier).set(false);
      await _ref.read(activeStoreProvider.notifier).showAccount(signedIn.uid);
      final store = _ownStore(signedIn.uid);
      if (store == null) {
        throw const SessionFailure(SessionProblem.unknown);
      }
      final version = _ref.read(termsVersionProvider);
      await _inTurn(store, () async {
        await _noteOwed(store, version);
        final result = await _record(store, signedIn.uid, version);
        await _settleState(store, signedIn.uid, version, result);
      });
      return signedIn;
    } finally {
      _signingIn = null;
      _attempting = false;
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
  /// good is not taken as made: a mark that he must agree again takes the
  /// note's place, the phone's copy is not kept, and this throws. Signed out, only the phone's copy is kept:
  /// an agreement made on the phone is never sent, and an account makes its
  /// own at its sign-in.
  Future<void> agreeToCurrentTerms() async {
    final version = _ref.read(termsVersionProvider);
    final session = _ref.read(currentSessionProvider);
    if (session is SignedIn) {
      final store = _ownStore(session.uid);
      if (store == null) {
        throw const SessionFailure(SessionProblem.unknown);
      }
      final result = await _inTurn(store, () async {
        await _noteOwed(store, version);
        final result = await _record(store, session.uid, version);
        await _settleState(store, session.uid, version, result);
        return result;
      });
      if (result == AgreementRecord.refused) {
        throw const SessionFailure(SessionProblem.refused);
      }
    }
    await _ref.read(phoneAgreementProvider.notifier).agree();
  }

  /// Reads what his own file holds of his agreement, makes the record it
  /// notes as owed, if any, and says what the terms page must do: at every
  /// start, every return to the app and every new store shown. Calls at once
  /// for one store share one settle, so one note is sent once.
  ///
  /// Only his own file counts as evidence that this account agreed on this
  /// phone: a note that a record is owed, or a mark that one was made, for
  /// the current version. A file with neither (a new one, or a sign-in cut
  /// short before its note was written) is not given the phone's agreement,
  /// which may be another man's: the terms page asks him. On a failure to
  /// reach the server the note is left as it is, and he goes on. A file that
  /// cannot be read shows nothing of his, and the app offers to try again.
  ///
  /// A mark that he must agree again comes before what else the file shows:
  /// the terms page asks him, also where the phone's agreement and his
  /// file's are current (K78). Until a record is made, [SendGate] holds back
  /// everything of his.
  Future<void> settleOwedAgreement() {
    final session = _ref.read(currentSessionProvider);
    if (session is! SignedIn) {
      _setState(AccountAgreement.notKnown);
      return Future<void>.value();
    }
    // A sign-in under way for him settles his agreement itself.
    if (_signingIn == session.uid) return Future<void>.value();
    final store = _ownStore(session.uid);
    if (store == null) return Future<void>.value();
    return _settling[store] ??= _settle(store, session.uid).whenComplete(() {
      // A block, not an arrow: the removed value is this very future, and
      // whenComplete would wait for it.
      _settling.remove(store);
    });
  }

  final Map<LocalStore, Future<void>> _settling =
      Map<LocalStore, Future<void>>.identity();

  Future<void> _settle(LocalStore store, String uid) async {
    try {
      await _inTurn(store, () async {
        final version = _ref.read(termsVersionProvider);
        final owed = await store.settings.owedAgreement();
        if (owed != null) {
          final result = await _record(store, uid, owed, current: version);
          if (owed == version) {
            await _settleState(store, uid, version, result);
            return;
          }
          // An older version refused for good is not sent again; his
          // account must agree anew all the same.
          if (result == AgreementRecord.refused) {
            await store.settings.markAgreementRefused(owed);
          }
        }
        if (await store.settings.mustAgreeAgain() &&
            await store.settings.owedAgreement() == null) {
          if (!_stores.isShownAndReady(store)) return;
          // Told already that it was refused a second time: coming back to
          // the app does not offer a third try. The next start asks.
          final shown = _ref.read(accountAgreementProvider);
          if (shown.uid == uid &&
              shown.state == AccountAgreementState.refusedAgain) {
            return;
          }
          _setState(AccountAgreement(uid, AccountAgreementState.refused));
          return;
        }
        final recorded = await store.settings.recordedAgreement();
        if (!_stores.isShownAndReady(store)) return;
        _setState(
          AccountAgreement(
            uid,
            recorded == version
                ? AccountAgreementState.agreed
                : AccountAgreementState.needed,
          ),
        );
      });
    } catch (_) {
      if (_stores.isShownAndReady(store)) {
        _setState(AccountAgreement(uid, AccountAgreementState.unreadable));
      }
      rethrow;
    }
  }

  /// Runs [work] on his agreement in [store], which it holds open, once any
  /// other such work on the same file is done: a return to the app and his
  /// tap on "I agree" never answer for the same note twice, and one refusal
  /// is never taken for two.
  Future<T> _inTurn<T>(LocalStore store, Future<T> Function() work) {
    final before = _turns[store] ?? Future<void>.value();
    final result = _stores.hold(store, () => before.then((_) => work()));
    late final Future<void> turn;
    turn = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_turns[store], turn)) _turns.remove(store);
    });
    _turns[store] = turn;
    return result;
  }

  final Map<LocalStore, Future<void>> _turns =
      Map<LocalStore, Future<void>>.identity();

  /// Ends his session on this phone, from a page that cannot go on with it:
  /// the terms page when the server refuses his account's record for good.
  /// "Sign out of this phone", with its warning, is slice 9's.
  Future<void> signOut() => _ref.read(sessionRepositoryProvider).signOut();

  /// What [result] of the record of [version] leaves for the terms page,
  /// once his file is in step with it. A refusal for good puts the mark that
  /// he must agree again in place of the note in his own file, whichever
  /// store is shown by then. If the mark was there already, he had agreed
  /// again and was refused again.
  Future<void> _settleState(
    LocalStore store,
    String uid,
    String version,
    AgreementRecord result,
  ) async {
    if (result == AgreementRecord.refused) {
      final again = await store.settings.mustAgreeAgain();
      await store.settings.markAgreementRefused(version);
      if (!_stores.isShownAndReady(store)) return;
      _setState(
        AccountAgreement(
          uid,
          again
              ? AccountAgreementState.refusedAgain
              : AccountAgreementState.refused,
        ),
      );
      return;
    }
    if (!_stores.isShownAndReady(store)) return;
    _setState(
      AccountAgreement(
        uid,
        result == AgreementRecord.recorded
            ? AccountAgreementState.agreed
            : AccountAgreementState.owed,
      ),
    );
  }

  /// Notes in his file that the record of [version] is owed, through the
  /// send gate: nothing of his is let through after it.
  Future<void> _noteOwed(LocalStore store, String version) => _ref
      .read(sendGateProvider)
      .close(store, () => store.settings.setOwedAgreement(version));

  void _setState(AccountAgreement agreement) =>
      _ref.read(accountAgreementProvider.notifier).set(agreement);

  ActiveStore get _stores => _ref.read(activeStoreProvider.notifier);

  /// Whether the repository says [uid] is signed in now.
  bool _isCurrent(String uid) {
    final now = _ref.read(sessionRepositoryProvider).current;
    return now is SignedIn && now.uid == uid;
  }

  /// His own store, if it is the one shown and ready; otherwise null.
  LocalStore? _ownStore(String uid) {
    final store = _ref.read(activeStoreProvider);
    if (store.ownerId != uid) return null;
    if (_ref.read(storeStatusProvider) != StoreStatus.ready) return null;
    return store;
  }

  /// The record of [version] on [uid]'s account. When it is made, the version
  /// is marked as recorded and the note taken away in one step, in his own
  /// [store], which the caller holds open, whichever store is shown by then. How long the server is waited for is the repository's
  /// own (FNS-005, "Sign-in and the session"): this waits for its answer,
  /// so a refusal that comes after a slow write is still a refusal.
  Future<AgreementRecord> _record(
    LocalStore store,
    String uid,
    String version, {
    String? current,
  }) async {
    final result = await _ref
        .read(sessionRepositoryProvider)
        .recordAgreement(version, uid: uid);
    if (result == AgreementRecord.recorded) {
      if (current == null || version == current) {
        await store.settings.markAgreementRecorded(version);
      } else {
        // An older version's late record never takes the place of the
        // current version's mark: only its note is taken away.
        await store.settings.clearOwedAgreement(version);
      }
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
