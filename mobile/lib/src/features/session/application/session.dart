import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase/session_contract.dart';

export '../../../firebase/session_contract.dart';

/// App-scoped: the session repository. `main` gives the Firebase adapter in
/// emulator mode and [PreviewSessionRepository] otherwise; tests give their
/// own.
final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => throw StateError('sessionRepositoryProvider was not given one.'),
);

/// Who is signed in, as it changes.
///
/// It listens to the repository's changes before it reads who is signed in
/// now, so no change can fall between the two; a change that only repeats
/// the last value is not told again.
final sessionStateProvider = StreamProvider<SessionState>((ref) {
  final repository = ref.watch(sessionRepositoryProvider);
  final controller = StreamController<SessionState>();
  SessionState? last;
  void tell(SessionState next) {
    if (next == last) return;
    last = next;
    controller.add(next);
  }

  final subscription = repository.changes.listen(
    tell,
    onError: controller.addError,
  );
  tell(repository.current);
  ref.onDispose(() {
    subscription.cancel();
    controller.close();
  });
  return controller.stream;
});

/// The session as it is now: signed out until the repository says more.
final currentSessionProvider = Provider<SessionState>((ref) {
  return ref.watch(sessionStateProvider).value ??
      ref.watch(sessionRepositoryProvider).current;
});

/// The web preview and any build without the local emulator suite: nobody
/// can sign in, and the app says why. The app works signed out, as it does
/// today (decision Q10).
class PreviewSessionRepository implements SessionRepository {
  const PreviewSessionRepository();

  static const SessionFailure _notHere = SessionFailure(
    SessionProblem.notAvailable,
  );

  @override
  SessionState get current => const SignedOut();

  @override
  Stream<SessionState> get changes => const Stream<SessionState>.empty();

  @override
  Future<SignedIn> signInWithApple() async => throw _notHere;

  @override
  Future<SignedIn> signInWithGoogle() async => throw _notHere;

  @override
  Future<SignedIn> signInWithEmail(String email, String password) async =>
      throw _notHere;

  @override
  Future<SignedIn> createAccount(
    String email,
    String password,
    String name,
  ) async => throw _notHere;

  @override
  Future<void> sendPasswordReset(String email) async => throw _notHere;

  @override
  Future<AgreementRecord> recordAgreement(
    String version, {
    required String uid,
  }) async => AgreementRecord.unreachable;

  @override
  Future<void> signOut() async {}
}
