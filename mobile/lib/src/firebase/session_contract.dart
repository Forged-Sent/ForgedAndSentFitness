/// What the app knows of a sign-in, and what it may ask of it.
///
/// This file is the session repository's interface (FNS-005, "Where the
/// Firebase types stop"). It imports nothing: no Firebase package and no
/// code of the app. It sits in `lib/src/firebase/` so that the Firebase
/// adapter beside it can implement it while importing no app code, as a
/// guard test requires of every file in this folder. The
/// app reaches it through `features/session/application/session.dart`,
/// which exports it; screens and view models never see a Firebase type.
library;

/// The three ways in of the approved sign-in design.
enum SignInMethod { apple, google, password }

/// Who is signed in on this phone.
sealed class SessionState {
  const SessionState();
}

/// Nobody: the phone shows its signed-out profile (decision Q10).
final class SignedOut extends SessionState {
  const SignedOut();

  @override
  bool operator ==(Object other) => other is SignedOut;

  @override
  int get hashCode => 0;
}

/// A man signed in with an account of S4a's.
final class SignedIn extends SessionState {
  const SignedIn({
    required this.uid,
    required this.method,
    this.email,
    this.displayName,
  });

  /// His account's id, which names his own path on the server and his own
  /// file on the phone.
  final String uid;

  final SignInMethod method;
  final String? email;
  final String? displayName;

  @override
  bool operator ==(Object other) =>
      other is SignedIn &&
      other.uid == uid &&
      other.method == method &&
      other.email == email &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(uid, method, email, displayName);
}

/// Why a sign-in, an account or a request was not made. The screens say
/// each in words; nothing here is shown as it is.
enum SessionProblem {
  /// He closed the provider's sheet. Nothing is said: he is where he was.
  cancelled,

  /// The email address or the password is not right.
  wrongCredentials,

  /// An account with that email address exists already.
  emailInUse,

  /// The provider refused the password as too weak.
  weakPassword,

  /// Too many wrong tries: Firebase pauses sign-in for a while.
  tooManyAttempts,

  /// What was typed is not an email address.
  invalidEmail,

  /// The server could not be reached.
  network,

  /// The 18+ terms box on the sign-in screen is not ticked.
  termsNotAgreed,

  /// Another sign-in is under way.
  alreadyUnderWay,

  /// No file could be opened on this phone at the start, so his own could
  /// not be kept either.
  storageFailed,

  /// The server answered, and refused it for good.
  refused,

  /// This build cannot do it: no local emulator suite in the preview, or
  /// a provider's own sheet, which needs a cloud project.
  notAvailable,

  /// Anything else.
  unknown,
}

class SessionFailure implements Exception {
  const SessionFailure(this.problem);

  final SessionProblem problem;

  @override
  String toString() => 'SessionFailure(${problem.name})';
}

/// What became of recording his agreement to a version of the terms on his
/// account (`users/{uid}/agreements/{version}`).
enum AgreementRecord {
  /// The server holds it now: made by this call, or there already.
  recorded,

  /// The server answered: it refused the record, and it does not hold it.
  refused,

  /// The server could not be reached, or the session is not that account's
  /// any more. Nothing is known of it.
  unreachable,
}

/// The session repository. One adapter talks to Firebase Authentication
/// and Firestore; the tests use their own.
abstract interface class SessionRepository {
  /// Who is signed in now.
  SessionState get current;

  /// Every change of [current], from now on.
  Stream<SessionState> get changes;

  /// Signs in with Apple. Throws [SessionFailure].
  Future<SignedIn> signInWithApple();

  /// Signs in with Google. Throws [SessionFailure].
  Future<SignedIn> signInWithGoogle();

  /// Signs in with an email address and a password. Throws [SessionFailure].
  Future<SignedIn> signInWithEmail(String email, String password);

  /// Makes an account with an email address and a password, with the name
  /// he gave (his display name, apart from the email address, which is his
  /// account's id), signs him in with it, and sends the link that verifies
  /// the address. Nothing in S4a waits for him to follow it. Throws
  /// [SessionFailure].
  Future<SignedIn> createAccount(String email, String password, String name);

  /// Sends the "Forgot password" email. Throws [SessionFailure].
  Future<void> sendPasswordReset(String email);

  /// Records on the account [uid] that he agreed to [version], once, with
  /// the server's time, if [uid] is the account signed in now; otherwise
  /// nothing is written and the answer is [AgreementRecord.unreachable]. A
  /// record already there is read back from the server and counts as
  /// recorded. The repository owns how long the server is waited for, and
  /// always answers: a server it cannot reach in that time is
  /// [AgreementRecord.unreachable]. The app adds no wait of its own, so a
  /// refusal that comes after a slow write is still told as a refusal.
  Future<AgreementRecord> recordAgreement(
    String version, {
    required String uid,
  });

  /// Ends the session on this phone. "Sign out of this phone", with its
  /// warning, is slice 9's; this is the step it ends with.
  Future<void> signOut();
}
