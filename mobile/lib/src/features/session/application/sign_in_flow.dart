import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/active_store.dart';
import '../../terms/application/terms_agreement.dart';
import '../../terms/application/terms_gate.dart';
import 'session.dart';

/// One way in: one of the repository's sign-in calls.
typedef SignInAttempt = Future<SignedIn> Function(SessionRepository sessions);

/// Signs him in with [attempt], then opens his own file and records his
/// agreement on his account (FNS-005, "Sign-in and the session").
///
/// In this order: the sign-in; his own file opened, or made at his first
/// sign-in on this phone, in place of the signed-out profile's; then the
/// agreement he made by ticking the box on the sign-in screen, recorded to
/// this account on the server, or noted as owed in his own file when the
/// server cannot be reached. Nothing is copied from the phone's own
/// agreement, so on a phone two men share, one man's agreement is never
/// recorded against the other's account.
///
/// A sign-in that fails or is cancelled throws [SessionFailure] before
/// anything is opened or recorded: he is where he was, with the signed-out
/// profile untouched.
Future<SignedIn> signIn(WidgetRef ref, SignInAttempt attempt) async {
  final signedIn = await attempt(ref.read(sessionRepositoryProvider));
  await ref.read(activeStoreProvider.notifier).showAccount(signedIn.uid);
  await recordAgreementOrNoteIt(ref, ref.read(termsVersionProvider));
  return signedIn;
}

/// What the screens say for each [SessionProblem]. Null: say nothing.
String? sessionProblemText(SessionProblem problem) => switch (problem) {
  SessionProblem.cancelled => null,
  SessionProblem.wrongCredentials =>
    'That email and password do not match an account.',
  SessionProblem.emailInUse =>
    'An account with that email exists already. Sign in instead.',
  SessionProblem.weakPassword => 'Choose a stronger password.',
  SessionProblem.tooManyAttempts =>
    'Too many tries. Sign-in is paused for a while; try again later.',
  SessionProblem.invalidEmail => 'That is not an email address.',
  SessionProblem.network =>
    'The server could not be reached. Try again when you are online.',
  SessionProblem.notAvailable =>
    'Sign-in needs the local emulator suite in this build.',
  SessionProblem.unknown => 'That did not work. Try again.',
};
