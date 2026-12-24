import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'session_contract.dart';

import 'shared_writes.dart';

/// Where an Apple or Google ID token comes from.
///
/// A real one comes from the provider's own sheet on the phone, which needs
/// a package and a cloud project: Apple's package is not one the
/// maintainer's decision D4 covers (an open record asks about it), and no
/// cloud project exists. So no real source is built. In the local emulator
/// suite the Authentication emulator takes an unsigned "mock" ID token, a
/// line of JSON naming the user (Firebase's emulator documentation): that is
/// [EmulatorIdentityTokens].
abstract interface class ProviderIdentityTokens {
  /// An Apple ID token, or null if he closed the sheet.
  Future<String?> apple();

  /// A Google ID token, or null if he closed the sheet.
  Future<String?> google();
}

/// The Authentication emulator's mock tokens: one made-up test person for
/// each provider, with an address that cannot be delivered to. The same
/// person every time, so signing out and in again with Apple, or with
/// Google, is the same account, and opens the same file on the phone, as it
/// would with the real provider. [person] names another test person, for a
/// test that needs two.
class EmulatorIdentityTokens implements ProviderIdentityTokens {
  const EmulatorIdentityTokens({this.person = 'tester'});

  /// Letters and digits only.
  final String person;

  String _token(String provider) =>
      '{"sub": "emulator-$provider-$person", '
      '"email": "$provider-$person@example.invalid", "email_verified": true}';

  @override
  Future<String?> apple() async => _token('apple');

  @override
  Future<String?> google() async => _token('google');
}

/// The session repository on Firebase Authentication, with the agreement
/// record in Firestore. Only this file and `forged_firebase_runtime.dart`
/// touch the Firebase SDK; neither imports any code of the app.
///
/// A session with no account behind it (the anonymous one the start-up
/// health check makes) is a signed-out phone here, as it is to the rules.
class FirebaseSessionRepository implements SessionRepository {
  FirebaseSessionRepository({
    required FirebaseAuth auth,
    required FirebaseFirestore firestore,
    ProviderIdentityTokens? tokens,
  }) : _auth = auth,
       _firestore = firestore,
       _tokens = tokens ?? const EmulatorIdentityTokens() {
    _current = _stateOf(_auth.currentUser);
    _subscription = _auth.userChanges().listen(
      (User? user) => _publish(_stateOf(user)),
    );
  }

  /// How long a write or a read of the agreement record is waited for.
  static const Duration _wait = Duration(seconds: 10);

  /// How long making an account waits for his name to be saved, and for
  /// the email that verifies his address to be sent: neither is needed for
  /// him to be signed in, so neither holds his sign-in up.
  static const Duration followUpWait = Duration(seconds: 10);

  /// The record writes on their way, one per account and version (H2).
  final SharedWrites _recordWrites = SharedWrites();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final ProviderIdentityTokens _tokens;
  final StreamController<SessionState> _changes =
      StreamController<SessionState>.broadcast();
  late SessionState _current;
  late final StreamSubscription<User?> _subscription;

  static SignInMethod? _methodOf(String providerId) => switch (providerId) {
    'apple.com' => SignInMethod.apple,
    'google.com' => SignInMethod.google,
    'password' => SignInMethod.password,
    _ => null,
  };

  static SessionState _stateOf(User? user) {
    if (user == null || user.isAnonymous) return const SignedOut();
    for (final info in user.providerData) {
      final method = _methodOf(info.providerId);
      if (method != null) {
        return SignedIn(
          uid: user.uid,
          method: method,
          email: user.email,
          displayName: user.displayName,
        );
      }
    }
    return const SignedOut();
  }

  @override
  SessionState get current => _current;

  /// The one way the session changes here: from a sign-in that returned,
  /// or from Firebase's own stream, whichever comes first. Each change is
  /// told once.
  void _publish(SessionState next) {
    if (next == _current) return;
    _current = next;
    _changes.add(next);
  }

  @override
  Stream<SessionState> get changes => _changes.stream;

  Future<SignedIn> _signedIn(Future<UserCredential> Function() attempt) async =>
      (await _signedInUser(attempt)).state;

  /// Signs in with [attempt], and returns the user it signed in with that
  /// user's state. The session is told only while that user is still the
  /// one Firebase holds: a session that changed while the attempt finished
  /// is told by Firebase's own stream, never overwritten from here.
  Future<({User user, SignedIn state})> _signedInUser(
    Future<UserCredential> Function() attempt,
  ) async {
    try {
      final credential = await attempt();
      final user = credential.user;
      final state = _stateOf(user);
      if (user == null || state is! SignedIn) {
        throw const SessionFailure(SessionProblem.unknown);
      }
      _publishIfCurrent(user, state);
      return (user: user, state: state);
    } on FirebaseAuthException catch (error) {
      throw SessionFailure(_problemOf(error.code));
    }
  }

  void _publishIfCurrent(User user, SignedIn state) {
    if (_auth.currentUser?.uid == user.uid) _publish(state);
  }

  static SessionProblem _problemOf(String code) => switch (code) {
    'wrong-password' ||
    'user-not-found' ||
    'invalid-credential' ||
    'invalid-login-credentials' => SessionProblem.wrongCredentials,
    'email-already-in-use' => SessionProblem.emailInUse,
    'weak-password' => SessionProblem.weakPassword,
    'invalid-email' => SessionProblem.invalidEmail,
    'too-many-requests' => SessionProblem.tooManyAttempts,
    'network-request-failed' => SessionProblem.network,
    'web-context-cancelled' ||
    'popup-closed-by-user' ||
    'canceled' => SessionProblem.cancelled,
    _ => SessionProblem.unknown,
  };

  @override
  Future<SignedIn> signInWithApple() async {
    final token = await _tokens.apple();
    if (token == null) throw const SessionFailure(SessionProblem.cancelled);
    return _signedIn(
      () => _auth.signInWithCredential(
        OAuthProvider('apple.com').credential(idToken: token),
      ),
    );
  }

  @override
  Future<SignedIn> signInWithGoogle() async {
    final token = await _tokens.google();
    if (token == null) throw const SessionFailure(SessionProblem.cancelled);
    return _signedIn(
      () => _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: token),
      ),
    );
  }

  @override
  Future<SignedIn> signInWithEmail(String email, String password) => _signedIn(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<SignedIn> createAccount(
    String email,
    String password,
    String name,
  ) async {
    final made = await _signedInUser(
      () => _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
    // Everything after this acts on the user the account was made for,
    // never on whoever Firebase holds by then.
    final user = made.user;
    var state = made.state;
    // His name is his display name. The account is made either way: a name
    // that could not be saved is not a reason to undo it.
    try {
      await user.updateDisplayName(name.trim()).timeout(followUpWait);
      state = SignedIn(
        uid: state.uid,
        method: state.method,
        email: state.email,
        displayName: name.trim(),
      );
      _publishIfCurrent(user, state);
    } on FirebaseAuthException {
      // Left without a name; he can give one when a profile screen exists.
    } on TimeoutException {
      // The same: the account is made, and his sign-in is not held up.
    }
    // The link that verifies the address. Nothing in S4a waits for it, so
    // a failure to send it does not undo the account.
    try {
      await user.sendEmailVerification().timeout(followUpWait);
    } on FirebaseAuthException {
      // He can ask for it again once the screen for it exists.
    } on TimeoutException {
      // The same.
    }
    return state;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      // Whether an account has this address is not told: the same answer
      // for every address.
      if (error.code == 'user-not-found') return;
      throw SessionFailure(_problemOf(error.code));
    }
  }

  @override
  Future<AgreementRecord> recordAgreement(
    String version, {
    required String uid,
  }) async {
    final state = _current;
    if (state is! SignedIn || state.uid != uid) {
      return AgreementRecord.unreachable;
    }
    final record = _firestore
        .collection('users')
        .doc(state.uid)
        .collection('agreements')
        .doc(version);
    try {
      // A write of this record still on its way, after a wait that timed
      // out, is waited for again rather than made a second time (H2).
      await _recordWrites
          .run(
            '${state.uid}/$version',
            () => record.set(<String, Object>{
              'version': version,
              'owner': state.uid,
              'receivedAt': FieldValue.serverTimestamp(),
            }),
          )
          .timeout(_wait);
      return AgreementRecord.recorded;
    } on TimeoutException {
      return AgreementRecord.unreachable;
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') {
        return AgreementRecord.unreachable;
      }
    }
    // Refused: a record is made once, so a second create is refused the same
    // way as any other. It is settled by reading it back from the server,
    // never from a cache: there, it was made before; not there, it was
    // refused, and there is nothing to retry.
    try {
      final read = await record
          .get(const GetOptions(source: Source.server))
          .timeout(_wait);
      // Only what the server holds counts: not a write of this phone still
      // waiting to be sent, and not a record of another owner.
      if (read.metadata.hasPendingWrites) return AgreementRecord.unreachable;
      final owner = read.data()?['owner'];
      if (read.exists && owner == state.uid) return AgreementRecord.recorded;
      return AgreementRecord.refused;
    } on TimeoutException {
      return AgreementRecord.unreachable;
    } on FirebaseException catch (error) {
      // The server answered both the write and the read with a refusal,
      // while this account is still the one signed in: it refuses this
      // account its record (one being deleted, or a session the server no
      // longer accepts). A session that changed meanwhile is nothing known.
      if (error.code == 'permission-denied' && _isStill(uid)) {
        return AgreementRecord.refused;
      }
      return AgreementRecord.unreachable;
    }
  }

  bool _isStill(String uid) {
    final now = _current;
    return now is SignedIn && now.uid == uid && _auth.currentUser?.uid == uid;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Stops listening to Firebase. The app never needs to; tests do.
  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }
}
