import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/alerts/open_rest_alerts.dart';
import 'src/alerts/rest_alerts.dart';
import 'src/app/active_store.dart';
import 'src/app/forged_sent_app.dart';
import 'src/app/local_store.dart';
import 'src/app/open_local_store.dart';
import 'src/app/startup_session.dart';
import 'src/core/clock.dart';
import 'src/features/session/application/session.dart';
import 'src/features/terms/application/startup_agreement.dart';
import 'src/features/terms/application/terms_gate.dart';
import 'src/features/terms/data/phone_agreement_store.dart';
import 'src/features/terms/domain/terms.dart';
import 'src/features/workout/application/rest_alert_keeper.dart';
import 'src/firebase/forged_firebase_runtime.dart';

/// The app as the phone starts it: on the phone's own clock.
Future<void> main() => startApp();

/// The clock the app starts with: [requested], or null for the phone's own.
///
/// A clock can be requested only by Dart code that calls [startApp] with
/// one, and the only such code is the restart test under
/// `integration_test/`, which is not part of an app build. No setting,
/// build flag, link or stored value reaches this.
///
/// A release build refuses a requested clock outright: it throws, so the
/// app cannot start on anything but the phone's clock. [releaseMode] is
/// `kReleaseMode` in the app; it is a parameter so a test can prove the
/// refusal, which a test run can never be in release mode to see.
Clock? clockForStart(Clock? requested, {required bool releaseMode}) {
  if (requested != null && releaseMode) {
    throw StateError('A release build runs on the phone’s clock only.');
  }
  return requested;
}

/// Whether the app starts with an agreement to the current terms already
/// on the phone: the terms seam for the device tests.
///
/// The first-launch terms page (FNS-005, S4a-Q1) comes before every other
/// screen, so a device test that starts the app and goes to Today asks for
/// this. It is asked for only by Dart code that calls [startApp] with it:
/// the support files of the device tests under `integration_test/`, which
/// are not part of an app build. A release build refuses it outright, as
/// it refuses a requested clock.
bool termsAgreedForStart(bool requested, {required bool releaseMode}) {
  if (requested && releaseMode) {
    throw StateError('A release build asks for the terms on the page only.');
  }
  return requested;
}

/// Starts the app. [testClock] is for the restart test on the emulator,
/// which has to run on a lifting day whatever day it really is; see
/// [clockForStart] for why a release build can never be given one.
/// [testTermsAgreed] keeps an agreement to the current terms on the phone
/// before the first frame, at the start's own time; see
/// [termsAgreedForStart].
Future<void> startApp({Clock? testClock, bool testTermsAgreed = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final clock = clockForStart(testClock, releaseMode: kReleaseMode);
  final agreeFirst = termsAgreedForStart(
    testTermsAgreed,
    releaseMode: kReleaseMode,
  );
  const mode = String.fromEnvironment('FS_ENV', defaultValue: 'preview');

  // The agreement kept on the phone is read before the first frame, so the
  // first screen is the terms page when it should be, and only then.
  // Neither its folder nor its file is waited for without end.
  final phone = await phoneAgreementForStart(
    openPhoneAgreementStore,
    agreeFirst: agreeFirst
        ? PhoneAgreement(
            version: currentTermsVersion,
            agreedAt: (clock ?? const SystemClock()).now(),
          )
        : null,
  );
  final agreements = phone.store;
  final agreement = phone.agreement;
  // The phone's own storage did not answer: no file of anyone is opened
  // beside it, and the app says that nothing is saved (FNS-002). What he
  // agrees to in such a run is not kept, and the next start asks again.
  Future<StartupStore> openOrNone([Future<LocalStore> Function()? open]) =>
      phone.failed
      ? Future<StartupStore>.value((
          store: LocalStore.inMemory(),
          storageFailed: true,
        ))
      : open == null
      ? openLocalStoreOrFallback()
      : openLocalStoreOrFallback(open);

  // The rest timer's alert: local notifications on Android and iOS, none
  // in the web preview. Nothing is asked of him here. He is asked, once,
  // when he first starts a rest timer.
  final restAlerts = openRestAlerts();

  void start(
    String mode,
    StartupStore startup,
    SessionRepository sessions, {
    String? startupError,
  }) {
    runApp(
      ProviderScope(
        overrides: [
          startupStoreProvider.overrideWithValue(startup.store),
          startupStorageFailedProvider.overrideWithValue(startup.storageFailed),
          accountStoreOpenerProvider.overrideWithValue(openAccountStore),
          profileStoreOpenerProvider.overrideWithValue(openLocalStore),
          sessionRepositoryProvider.overrideWithValue(sessions),
          phoneAgreementStoreProvider.overrideWithValue(agreements),
          startupPhoneAgreementProvider.overrideWithValue(agreement),
          restAlertsProvider.overrideWithValue(restAlerts),
          if (clock != null) ...[
            clockProvider.overrideWithValue(clock),
            // A test's clock stands on another day than the phone's. The
            // phone's alarm for a rest is set by the phone's clock, so it
            // is told how far apart the two are. On the phone's own clock
            // there is nothing to tell.
            restAlertClockAheadProvider.overrideWithValue(
              () => clock.now().difference(DateTime.now()),
            ),
          ],
        ],
        child: ForgedSentApp(mode: mode, startupError: startupError),
      ),
    );
  }

  // The member's local storage is opened, and read from once, before the
  // first frame, so a box he checked yesterday is checked when Today first
  // appears. If it cannot be opened or read the app still starts, saves
  // nothing, and says so.
  if (mode == 'preview') {
    start('preview', await openOrNone(), const PreviewSessionRepository());
    return;
  }
  if (mode != 'emulator') {
    // In this development foundation, cloud DEV/PROD modes are deliberately
    // unavailable. Never silently fall back from emulator to cloud.
    start(
      'unsupported',
      await openOrNone(),
      const PreviewSessionRepository(),
      startupError: 'Cloud Firebase modes are disabled in this build.',
    );
    return;
  }

  await _connectAndStart(
    start,
    (SessionState session) =>
        phone.failed ? openOrNone() : openStartupStore(session),
  );
}

/// Connects to the emulators and starts the app on the session Auth
/// restored.
///
/// If Auth cannot start, nobody's file is opened: the phone may hold a
/// session Auth could not read, and his file must not be shown as the
/// signed-out profile's, nor the profile's in place of his. The app shows
/// only that sign-in could not start, with Try again, which runs this
/// again.
Future<void> _connectAndStart(
  void Function(
    String mode,
    StartupStore startup,
    SessionRepository sessions, {
    String? startupError,
  })
  start,
  Future<StartupStore> Function(SessionState session) open,
) async {
  final SessionRepository sessions;
  final String? healthError;
  try {
    (:sessions, :healthError) = await ForgedFirebaseRuntime.connectEmulators();
  } catch (error) {
    runApp(SessionStartFailedApp(onRetry: () => _connectAndStart(start, open)));
    return;
  }
  // A session the phone kept opens his own file, never the signed-out
  // profile's (FNS-005: "locked to his account"), also when the emulators'
  // check failed. The session is read again once the file is open: if it
  // changed meanwhile, that file is closed and the right one opened, so the
  // app never starts on the previous owner's file.
  // Every open is checked again, the last one too (H3).
  final startup = await openStartupForSession(() => sessions.current, open);
  start('emulator', startup, sessions, startupError: healthError);
}

/// The store the app starts with for [session]: his own file, or the
/// signed-out profile's; a store that keeps nothing if neither opens.
Future<StartupStore> openStartupStore(SessionState session) =>
    openLocalStoreOrFallback(
      session is SignedIn
          ? () => openAccountStore(session.uid)
          : openLocalStore,
    );
