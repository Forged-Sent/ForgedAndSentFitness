import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'session_contract.dart';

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

/// The Authentication emulator's mock tokens. Each tap names a new made-up
/// person, with an address that cannot be delivered to, so two people who
/// try Apple or Google against one emulator are never the same account.
class EmulatorIdentityTokens implements ProviderIdentityTokens {
  EmulatorIdentityTokens([Random? random])
    : _random = random ?? Random.secure();

  final Random _random;

  String _token(String provider) {
    final id = List<String>.generate(
      16,
      (_) => _random.nextInt(16).toRadixString(16),
    ).join();
    return '{"sub": "emulator-$provider-$id", '
        '"email": "$provider-$id@example.invalid", "email_verified": true}';
  }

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
       _tokens = tokens ?? EmulatorIdentityTokens() {
    _current = _stateOf(_auth.currentUser);
    _subscription = _auth.userChanges().listen(
      (User? user) => _publish(_stateOf(user)),
    );
  }

  /// How long a write or a read of the agreement record is waited for.
  static const Duration _wait = Duration(seconds: 10);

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

  Future<SignedIn> _signedIn(Future<UserCredential> Function() attempt) async {
    try {
      final credential = await attempt();
      final state = _stateOf(credential.user);
      if (state is! SignedIn) {
        throw const SessionFailure(SessionProblem.unknown);
      }
      _publish(state);
      return state;
    } on FirebaseAuthException catch (error) {
      throw SessionFailure(_problemOf(error.code));
    }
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
    var state = await _signedIn(
      () => _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
    // His name is his display name. The account is made either way: a name
    // that could not be saved is not a reason to undo it.
    try {
      await _auth.currentUser?.updateDisplayName(name.trim());
      state = SignedIn(
        uid: state.uid,
        method: state.method,
        email: state.email,
        displayName: name.trim(),
      );
      _publish(state);
    } on FirebaseAuthException {
      // Left without a name; he can give one when a profile screen exists.
    }
    // The link that verifies the address. Nothing in S4a waits for it, so
    // a failure to send it does not undo the account.
    try {
      await _auth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException {
      // He can ask for it again once the screen for it exists.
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
      await record
          .set(<String, Object>{
            'version': version,
            'owner': state.uid,
            'receivedAt': FieldValue.serverTimestamp(),
          })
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
    } on FirebaseException {
      return AgreementRecord.unreachable;
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Stops listening to Firebase. The app never needs to; tests do.
  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }
}
