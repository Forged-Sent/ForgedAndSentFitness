import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/active_store.dart';
import '../../../app/local_store.dart';
import '../../settings/data/settings_repository.dart';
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
  SessionActions(this._ref) {
    _ref.onDispose(() => _retry?.cancel());
  }

  final Ref _ref;

  /// The account whose sign-in is under way, if one is: one at a time.
  String? _signingIn;
  bool _attempting = false;

  /// Who was signed in when the attempt under way began: null when nobody
  /// was. A session that names someone else while it runs is the attempt's
  /// own, published before the attempt has returned (a new account is,
  /// while his name and the email are still being sent).
  String? _attemptFrom;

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
  /// one shown. When no file could be opened at the start it throws
  /// [SessionProblem.storageFailed] before anything is tried. If his file
  /// fails after the sign-in itself, this throws and what his file shows is
  /// settled again at once, so he is asked, or offered to try again or sign
  /// out, and never left waiting. A record the server refuses for good does not undo the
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
    if (_ref.read(startupStorageFailedProvider)) {
      throw const SessionFailure(SessionProblem.storageFailed);
    }
    _attempting = true;
    final before = _ref.read(sessionRepositoryProvider).current;
    _attemptFrom = before is SignedIn ? before.uid : null;
    var settled = false;
    // The handle his agreement was settled on, once it was.
    LocalStore? settledOn;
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
      await _inTurn(store, () => _agree(store, signedIn.uid, version));
      settled = true;
      settledOn = store;
      return signedIn;
    } finally {
      _signingIn = null;
      _attempting = false;
      _attemptFrom = null;
      // While he was signing in, nothing else settled an agreement. So
      // whoever is signed in now, his file is settled here unless it is the
      // very handle this sign-in settled, and still shows so: a sign-in
      // that failed after its session was published, a session that left
      // and came back to him meanwhile, and a file that became ready while
      // this ran, are all settled by it. A file not ready yet is settled
      // when it is.
      final now = _ref.read(sessionRepositoryProvider).current;
      if (now is SignedIn) {
        final shown = _ownStore(now.uid);
        final known = _ref.read(accountAgreementProvider);
        final stands =
            settled &&
            identical(shown, settledOn) &&
            known.uid == now.uid &&
            known.state != AccountAgreementState.notKnown;
        if (!stands) _settleAgain();
      }
    }
  }

  /// He agreed to [version]: the note in his own file first, then the record
  /// on the server, then what the app shows.
  Future<AgreementRecord> _agree(
    LocalStore store,
    String uid,
    String version,
  ) async {
    // Whether the server had refused him before this agreement: read
    // before anything is sent, so that a second refusal is known for the
    // second whatever his file does after it.
    final again = await _file(store, (s) => s.mustAgreeAgain());
    await _noteOwed(store, version);
    final result = await _record(store, uid, version);
    await _settleState(store, uid, version, result, again: again);
    return result;
  }

  /// The server refused the record of [version] for good. He is told at
  /// once, before his file is asked for anything more: the app is closed to
  /// him from here whatever his file does next ([again]: it was refused
  /// before, and he had agreed again). Then every note still owed is taken
  /// away, and the mark that he must agree again is put in his file. The
  /// other notes go first, so that a note found beside the mark is always
  /// of an agreement he made after the refusal, and its record alone takes
  /// the mark away (K73): a file closed in between keeps the refused note,
  /// which is refused again at the next try.
  Future<void> _refused(
    LocalStore store,
    String uid,
    String version, {
    required bool again,
  }) async {
    if (_stores.isShownAndReady(store)) {
      final shown = _ref.read(accountAgreementProvider);
      final toldTwice =
          shown.uid == uid && shown.state == AccountAgreementState.refusedAgain;
      _planRetry(owed: false);
      _setState(
        AccountAgreement(
          uid,
          again || toldTwice
              ? AccountAgreementState.refusedAgain
              : AccountAgreementState.refused,
        ),
      );
    }
    for (final other in await _file(store, (s) => s.owedAgreements())) {
      if (other == version) continue;
      await _file(store, (s) => s.clearOwedAgreement(other));
    }
    await _file(store, (s) => s.markAgreementRefused(version));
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
      final result = await _inTurn(
        store,
        () => _agree(store, session.uid, version),
      );
      if (result == AgreementRecord.refused) {
        throw const SessionFailure(SessionProblem.refused);
      }
    }
    await _ref.read(phoneAgreementProvider.notifier).agree();
  }

  /// Reads what his own file holds of his agreement, makes each record it
  /// notes as owed, in the order he agreed, and says what the terms page
  /// must do: at every start, every return to the app and every new store
  /// shown, and, while a record is owed, again after a while, so that it is
  /// made also when the network comes back while he stays in the app. Calls
  /// at once for one store share one settle, so one note is sent once.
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
  /// file's are current (K78), and where he agreed again before this start
  /// and the server has still not been reached. Until a record is made,
  /// [SendGate] holds back everything of his.
  Future<void> settleOwedAgreement() {
    _retryIn = firstRetry;
    return _settleNow();
  }

  Future<void> _settleNow() {
    final session = _ref.read(currentSessionProvider);
    if (session is! SignedIn) {
      _setState(AccountAgreement.notKnown);
      return Future<void>.value();
    }
    // A sign-in under way for him settles his agreement itself, also while
    // it has not yet returned who he is.
    if (_signingIn == session.uid) return Future<void>.value();
    if (_attempting && _signingIn == null && session.uid != _attemptFrom) {
      return Future<void>.value();
    }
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

  /// How long after a record could not be made it is tried again, at first
  /// and at most: each wait is twice the one before.
  static const Duration firstRetry = Duration(seconds: 15);
  static const Duration longestRetry = Duration(minutes: 5);
  Duration _retryIn = firstRetry;
  Timer? _retry;

  /// Plans the next try while a record is [owed], in place of any planned
  /// before; with nothing owed, none.
  void _planRetry({required bool owed}) {
    _retry?.cancel();
    _retry = null;
    if (!owed || !_ref.mounted) {
      _retryIn = firstRetry;
      return;
    }
    _retry = Timer(_retryIn, _settleAgain);
    final next = _retryIn * 2;
    _retryIn = next > longestRetry ? longestRetry : next;
  }

  /// Settles with nobody waiting for it: what fails is told by the state.
  void _settleAgain() => unawaited(_settleNow().catchError((Object _) {}));

  /// Already past the terms in this run, he is not taken off the page he is
  /// on, where he may be writing, because his file could not be read this
  /// time, on a planned try or on coming back to the app: it is tried again,
  /// and [SendGate] reads the file for itself.
  Future<void> _settle(LocalStore store, String uid) async {
    // Once the server has refused him in this pass, nothing that fails
    // after it is taken for a file that could not be read for a moment.
    var refusedNow = false;
    try {
      await _inTurn(store, () async {
        final version = _ref.read(termsVersionProvider);
        // Whether the server had refused him before this pass.
        final marked = await _file(store, (s) => s.mustAgreeAgain());
        for (final owed in await _file(store, (s) => s.owedAgreements())) {
          final result = await _record(store, uid, owed, current: version);
          // Out of reach for one is out of reach for the rest.
          if (result == AgreementRecord.unreachable) break;
          if (result != AgreementRecord.refused) continue;
          // A version refused for good is not sent again; his account must
          // agree anew, whichever version it was, and nothing he agreed to
          // before the refusal stands in for that.
          refusedNow = true;
          await _refused(store, uid, owed, again: marked);
          return;
        }
        final must = await _file(store, (s) => s.mustAgreeAgain());
        final left = await _file(store, (s) => s.owedAgreements());
        final recorded = await _file(store, (s) => s.recordedAgreement());
        if (!_stores.isShownAndReady(store)) return;
        _planRetry(owed: left.isNotEmpty);
        if (must) {
          final shown = _ref.read(accountAgreementProvider);
          // Told already that it was refused a second time: coming back to
          // the app does not offer a third try. The next start asks.
          final toldTwice = shown.state == AccountAgreementState.refusedAgain;
          // He agreed again in this run of the app, and that record is on
          // its way: he is not asked twice before the next start.
          final agreedNow =
              shown.state == AccountAgreementState.owed &&
              left.contains(version);
          if (shown.uid == uid && (toldTwice || agreedNow)) return;
          _setState(AccountAgreement(uid, AccountAgreementState.refused));
          return;
        }
        final AccountAgreementState state;
        if (left.contains(version)) {
          state = AccountAgreementState.owed;
        } else if (recorded != version) {
          state = AccountAgreementState.needed;
        } else {
          state = left.isEmpty
              ? AccountAgreementState.agreed
              : AccountAgreementState.owed;
        }
        _setState(AccountAgreement(uid, state));
      });
    } catch (_) {
      if (refusedNow) {
        // He has been told. His file did not take the mark: the note is
        // still there, and the next try is refused and marks it.
        if (_stores.isShownAndReady(store)) _planRetry(owed: true);
        rethrow;
      }
      if (_stores.isShownAndReady(store)) {
        if (_ref.read(accountAgreementProvider).settledFor(uid)) {
          _planRetry(owed: true);
        } else {
          _setState(AccountAgreement(uid, AccountAgreementState.unreadable));
        }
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
  /// store is shown by then: see [_refused]. [again]: the mark was there
  /// before he agreed, so he had agreed again and was refused again.
  Future<void> _settleState(
    LocalStore store,
    String uid,
    String version,
    AgreementRecord result, {
    required bool again,
  }) async {
    if (result == AgreementRecord.refused) {
      try {
        await _refused(store, uid, version, again: again);
      } catch (_) {
        // He has been told. The note is still in his file: the next try
        // is refused and marks it.
        if (_stores.isShownAndReady(store)) _planRetry(owed: true);
        rethrow;
      }
      return;
    }
    // An older version may still be owed beside this one.
    final left = await _file(store, (s) => s.owedAgreements());
    if (!_stores.isShownAndReady(store)) return;
    _planRetry(owed: left.isNotEmpty);
    _setState(
      AccountAgreement(
        uid,
        left.isEmpty
            ? AccountAgreementState.agreed
            : AccountAgreementState.owed,
      ),
    );
  }

  /// One read or write of his own file, which is never waited for without
  /// end: see [ActiveStore.within].
  Future<T> _file<T>(
    LocalStore store,
    Future<T> Function(SettingsRepository settings) operation,
  ) => _stores.within(store, () => operation(store.settings));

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
        await _file(store, (s) => s.markAgreementRecorded(version));
      } else {
        // An older version's late record never takes the place of the
        // current version's mark: only its note is taken away.
        await _file(store, (s) => s.clearOwedAgreement(version));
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
  SessionProblem.storageFailed =>
    'Nothing can be saved on this phone right now, so you cannot sign in. '
        'Close the app and open it again.',
  SessionProblem.alreadyUnderWay => 'A sign-in is already under way.',
  SessionProblem.refused => 'The server refused that. Try again later.',
  SessionProblem.unknown => 'That did not work. Try again.',
};
