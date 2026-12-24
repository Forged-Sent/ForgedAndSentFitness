import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'firebase_session_repository.dart';
import 'session_contract.dart';

/// Explicitly local-only developer configuration. It never reads real
/// google-services.json, GoogleService-Info.plist, or cloud Firebase options.
class ForgedFirebaseRuntime {
  static const projectId = 'demo-forgedandsent';

  /// The name of the second Firebase app the start-up health check signs in
  /// on, so that its anonymous session never takes the place of a man's own
  /// session on the default app.
  static const healthCheckAppName = 'forged-health-check';

  static const FirebaseOptions _demoOptions = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:1234567890:web:forgedandsentdemo',
    messagingSenderId: '1234567890',
    projectId: projectId,
    storageBucket: 'demo-forgedandsent.appspot.com',
  );

  /// Whether the default app's Auth and Firestore were pointed at the
  /// emulators, all of it, by an earlier try in this process.
  static bool _pointedAtEmulators = false;

  static bool get emulatorRequested =>
      const String.fromEnvironment('FS_ENV', defaultValue: 'preview') ==
      'emulator';

  static String get emulatorHost {
    const override = String.fromEnvironment('FNS_EMULATOR_HOST');
    if (override.isNotEmpty) return override;
    if (kIsWeb) return '127.0.0.1';
    if (defaultTargetPlatform == TargetPlatform.android) return '10.0.2.2';
    return '127.0.0.1';
  }

  /// Connects to the local emulator suite, checks that each of its three
  /// emulators answers, and returns the session repository on it, with what
  /// the check found: null when every emulator answered.
  ///
  /// The session the phone kept is known before the check, and is returned
  /// whatever the check finds, so a check that fails never hides a man's
  /// session or opens the signed-out profile in place of his file.
  ///
  /// Firestore's own offline cache is turned off before the first Firestore
  /// call (FNS-005: the outbox is in his own file, and nothing of his is
  /// kept on the phone outside it). A session the phone kept from before is
  /// restored, not replaced: the health check signs in anonymously on a
  /// second app of its own, which is deleted when the check is done.
  static Future<({SessionRepository sessions, String? healthError})>
  connectEmulators() async {
    const configuredProject = String.fromEnvironment(
      'FNS_FIREBASE_PROJECT',
      defaultValue: projectId,
    );
    if (!configuredProject.startsWith('demo-') ||
        configuredProject != projectId) {
      throw StateError(
        'Emulator mode requires demo-forgedandsent, not a live Firebase project.',
      );
    }

    // A second try, after Auth could not start, finds the app made by the
    // first. It is pointed at the emulators again unless the first try did
    // all of that: it never goes on with an app not pointed at them.
    final made = Firebase.apps.any((app) => app.name == defaultFirebaseAppName);
    // Auth is what the app cannot start without: neither step is waited
    // for without end. One that does not answer throws, and the app shows
    // that sign-in could not start, with Try again.
    final app = made
        ? Firebase.app()
        : await Firebase.initializeApp(
            options: _demoOptions,
          ).timeout(startWait);
    final auth = FirebaseAuth.instanceFor(app: app);
    final firestore = FirebaseFirestore.instanceFor(app: app);
    if (!_pointedAtEmulators) {
      firestore.settings = const Settings(persistenceEnabled: false);
      await auth.useAuthEmulator(emulatorHost, 9099).timeout(startWait);
      firestore.useFirestoreEmulator(emulatorHost, 8080);
      _pointedAtEmulators = true;
    }
    // The session the phone kept, if any, is known once Auth has read it.
    await auth.authStateChanges().first.timeout(startWait);

    final sessions = FirebaseSessionRepository(
      auth: auth,
      firestore: firestore,
    );
    return (
      sessions: sessions,
      healthError: await checkWithin(_checkEmulators),
    );
  }

  /// How long each step Auth needs at the start is waited for.
  static const Duration startWait = Duration(seconds: 15);

  /// How long the whole check of the three emulators is waited for, its
  /// own tidying up included.
  static const Duration checkWait = Duration(seconds: 45);

  /// Runs [check] and says what it found: null when it passed. A check that
  /// fails, or that has not ended within [checkWait], whichever of its
  /// steps is waiting, is given up: the start goes on with the session the
  /// phone kept, and the status page says the check failed.
  @visibleForTesting
  static Future<String?> checkWithin(Future<void> Function() check) async {
    try {
      await check().timeout(checkWait);
      return null;
    } catch (_) {
      return 'Emulator startup check failed.';
    }
  }

  /// Real round-trips against all three emulators, not only configuration,
  /// on an app of its own, signed in anonymously and deleted afterwards.
  static Future<void> _checkEmulators() async {
    final check = await Firebase.initializeApp(
      name: healthCheckAppName,
      options: _demoOptions,
    );
    try {
      final auth = FirebaseAuth.instanceFor(app: check);
      final firestore = FirebaseFirestore.instanceFor(app: check);
      final storage = FirebaseStorage.instanceFor(app: check);
      firestore.settings = const Settings(persistenceEnabled: false);
      await auth.useAuthEmulator(emulatorHost, 9099);
      firestore.useFirestoreEmulator(emulatorHost, 8080);
      await storage.useStorageEmulator(emulatorHost, 9199);

      final credential = await auth.signInAnonymously().timeout(
        const Duration(seconds: 15),
      );
      final user = credential.user;
      if (user == null) {
        throw StateError('Anonymous emulator sign-in returned no user.');
      }
      await firestore
          .collection('developer_smoke')
          .doc(user.uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      try {
        await storage
            .ref('developer_smoke/${user.uid}/__healthcheck_missing__.txt')
            .getMetadata()
            .timeout(const Duration(seconds: 15));
      } on FirebaseException catch (error) {
        if (error.code != 'object-not-found') rethrow;
      }
    } finally {
      // The anonymous session ends with the check, whatever happened.
      try {
        await FirebaseAuth.instanceFor(app: check).signOut();
      } catch (_) {
        // Nothing to sign out of.
      }
      await check.delete();
    }
  }
}
