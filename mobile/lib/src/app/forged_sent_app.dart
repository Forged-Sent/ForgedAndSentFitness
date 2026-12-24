import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/clock.dart';
import '../design/fs_button.dart';
import '../design/fs_colors.dart';
import '../design/fs_theme.dart';
import '../design/fs_tokens.dart';
import '../design/fs_typography.dart';
import '../features/session/application/session.dart';
import '../features/session/application/session_actions.dart';
import '../features/terms/application/terms_gate.dart';
import '../features/workout/application/rest_alert_keeper.dart';
import 'active_store.dart';
import 'fs_router.dart';
import 'local_store.dart';
import 'shell_destinations.dart';

/// The app. It must sit under a `ProviderScope` that supplies the store it
/// starts with, the session repository and the agreement kept on the phone;
/// `main` and the tests each do that.
class ForgedSentApp extends ConsumerStatefulWidget {
  const ForgedSentApp({
    super.key,
    this.mode = 'preview',
    this.startupError,
    this.themeMode = ThemeMode.system,
  });

  final String mode;
  final String? startupError;

  /// Follows the phone's dark or light setting unless a test fixes it.
  final ThemeMode themeMode;

  @override
  ConsumerState<ForgedSentApp> createState() => _ForgedSentAppState();
}

class _ForgedSentAppState extends ConsumerState<ForgedSentApp> {
  /// True when no file could be opened at the start. The app then runs
  /// without saving, says so, opens on the status page, and nobody can sign
  /// in, so no account's file is ever opened behind it. A man whose session
  /// the phone restored sees the status page and nothing else.
  late final bool _storageFailed = ref.read(startupStorageFailedProvider);

  /// Whether the phone holds an agreement to the current terms, and whether
  /// the box on the sign-in screen is ticked, for the router, which reads
  /// both on every navigation and when they change.
  late final ValueNotifier<bool> _termsAgreed = ValueNotifier<bool>(
    ref.read(termsAgreedProvider),
  );
  late final ValueNotifier<bool> _signInAssent = ValueNotifier<bool>(
    ref.read(signInAssentProvider),
  );
  late final ValueNotifier<bool> _signedIn = ValueNotifier<bool>(
    ref.read(currentSessionProvider) is SignedIn,
  );
  late final Listenable _routerRefresh = Listenable.merge(<Listenable>[
    _termsAgreed,
    _signInAssent,
    _signedIn,
  ]);

  /// The router, and the owner whose screens it holds. A new owner gets a
  /// new router: every tab's stack, and every page's state in it (a journal
  /// entry being written, a set being typed), goes with the old owner.
  late GoRouter _router = _newRouter();
  late String _routerOwner = ref.read(activeStoreProvider).ownerId;

  GoRouter _newRouter() {
    final router = buildFsRouter(
      mode: widget.mode,
      startupError: widget.startupError,
      storageFailed: _storageFailed,
      termsAgreed: () => _termsAgreed.value,
      signInAssented: () => _signInAssent.value,
      signedIn: () => _signedIn.value,
      refresh: _routerRefresh,
    );
    router.routerDelegate.addListener(() => _clearAssentIfLeft(router));
    return router;
  }

  /// The 18+ box is ticked for one visit to the sign-in screens. A tab he
  /// leaves keeps its pages, so going to another tab ends the visit as Back
  /// does: whoever comes back to them ticks the box himself.
  void _clearAssentIfLeft(GoRouter router) {
    final path = router.routerDelegate.currentConfiguration.uri.path;
    const signIn = ShellDestinations.signInPath;
    if (path == signIn || path.startsWith('$signIn/')) return;
    // The router may tell this while the tree is being built, when no
    // provider may change: it waits one turn.
    Future<void>.microtask(() {
      if (!mounted || !ref.read(signInAssentProvider)) return;
      ref.read(signInAssentProvider.notifier).set(false);
    });
  }

  /// Coming back to the app after midnight: Today must not still show
  /// yesterday. Timers do not run while the app is in the background.
  ///
  /// He may also have turned the app's notifications on or off in the
  /// phone's settings while he was away: the rest alerts follow that.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      ref.read(todayDateProvider.notifier).refresh();
      _syncRestAlerts();
      _followSession(ref.read(currentSessionProvider));
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
    // The app may have been killed during a rest. What the phone holds is
    // put in line with the stored rest timers: one alert for each that is
    // still running, none for any other. This asks him nothing.
    _syncRestAlerts();
    ref.listenManual<bool>(termsAgreedProvider, (bool? before, bool now) {
      _termsAgreed.value = now;
    });
    ref.listenManual<bool>(signInAssentProvider, (bool? before, bool now) {
      _signInAssent.value = now;
    });
    // A new owner's store shown: his screens start afresh.
    ref.listenManual<LocalStore>(activeStoreProvider, (
      LocalStore? before,
      LocalStore now,
    ) {
      if (now.ownerId == _routerOwner) return;
      // What was known of the last owner's agreement, and the box he may
      // have ticked on the sign-in screen, are not the next owner's.
      ref
          .read(accountAgreementProvider.notifier)
          .set(AccountAgreement.notKnown);
      ref.read(signInAssentProvider.notifier).set(false);
      final old = _router;
      setState(() {
        _routerOwner = now.ownerId;
        _router = _newRouter();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    });
    // A store is ready: anything his file notes as owed is made. This is
    // told by the status, which follows the store, so that a file that opens
    // late, after its wait was given up, is settled too.
    ref.listenManual<StoreStatus>(storeStatusProvider, (
      StoreStatus? before,
      StoreStatus now,
    ) {
      if (now == StoreStatus.ready) _settleOwedAgreement();
    });
    // Whoever is signed in, his own file is the one shown; when nobody is,
    // the signed-out profile's (FNS-005). This follows every change of
    // session, from a screen or from Firebase, and the one the phone
    // restored.
    ref.listenManual<SessionState>(currentSessionProvider, (
      SessionState? before,
      SessionState now,
    ) {
      _signedIn.value = now is SignedIn;
      _followSession(now);
    }, fireImmediately: true);
  }

  void _syncRestAlerts() => ref.read(restAlertKeeperProvider).sync();

  Future<void> _followSession(SessionState session) async {
    // The first call comes while the app is being built, when no provider
    // may change: it waits one turn of the event loop.
    await Future<void>.value();
    if (!mounted) return;
    // No file could be opened at start: the app runs on a store that keeps
    // nothing and shows the status page (FNS-002). Whoever the session
    // names, no file is opened again behind it.
    if (_storageFailed) return;
    final stores = ref.read(activeStoreProvider.notifier);
    try {
      switch (session) {
        case SignedIn(:final uid):
          await stores.showAccount(uid);
        case SignedOut():
          await stores.showProfile();
      }
      await _settleOwedAgreement();
    } catch (_) {
      // His file could not be opened: the status says so, nothing of anyone
      // is shown, and the app offers to try again.
    }
  }

  /// Makes the record of the terms his file notes as owed, if any (FNS-005,
  /// K16).
  Future<void> _settleOwedAgreement() async {
    try {
      await ref.read(sessionActionsProvider).settleOwedAgreement();
    } catch (_) {
      // The note stays, and is tried again next time.
    }
  }

  /// Ends his session from a screen that cannot show him his file: the
  /// phone's signed-out profile is shown again, and his file stays.
  Future<void> _signOut() async {
    try {
      await ref.read(sessionActionsProvider).signOut();
    } catch (_) {
      // Still signed in: the screen stays, and he can try again.
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    _termsAgreed.dispose();
    _signInAssent.dispose();
    _signedIn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(storeStatusProvider);
    final session = ref.watch(currentSessionProvider);
    final account = ref.watch(accountAgreementProvider);
    // Signed in, his file is shown only once it is known to hold his own
    // agreement: until it has been read, nothing of his is shown, and if it
    // cannot be read the app offers to try again. The terms page is the
    // router's when his file holds none.
    final accountUnsettled =
        !_storageFailed &&
        session is SignedIn &&
        !account.asksForTerms &&
        !account.settledFor(session.uid);
    return MaterialApp.router(
      title: 'Forged & Sent',
      // The corner ribbon would sit on top of the brand bar.
      debugShowCheckedModeBanner: false,
      theme: FsTheme.light,
      darkTheme: FsTheme.dark,
      themeMode: widget.themeMode,
      routerConfig: _router,
      // While a new owner's file opens, nothing of anyone is shown: the
      // terms page excepted, which holds nothing of an owner. If it cannot
      // be opened, the app says so and offers to try again, on the terms
      // page too, where agreeing needs his file.
      builder: (BuildContext context, Widget? child) {
        if (_storageFailed) return child ?? const SizedBox.shrink();
        if (status == StoreStatus.ready && accountUnsettled) {
          return _StoreNotReady(
            failed:
                account.state == AccountAgreementState.unreadable &&
                account.uid == session.uid,
            onRetry: _settleOwedAgreement,
            onSignOut: _signOut,
          );
        }
        if (status == StoreStatus.ready ||
            (status == StoreStatus.opening && !_termsAgreed.value)) {
          return child ?? const SizedBox.shrink();
        }
        return _StoreNotReady(
          failed: status == StoreStatus.failed,
          onRetry: () => _followSession(ref.read(currentSessionProvider)),
          onSignOut: session is SignedIn ? _signOut : null,
        );
      },
    );
  }
}

/// Shown in place of every screen while his file opens, or if it cannot.
/// Then he can try again and, signed in, leave his account on this phone and
/// use it signed out; nothing of his is shown either way.
class _StoreNotReady extends StatelessWidget {
  const _StoreNotReady({
    required this.failed,
    required this.onRetry,
    required this.onSignOut,
  });

  final bool failed;
  final VoidCallback onRetry;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          // On a short screen or at a large text size the way out is
          // scrolled to, never off the screen.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(FsSpacing.page),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    failed
                        ? 'Your file on this phone could not be opened.'
                        : 'Opening your file on this phone…',
                    key: const ValueKey<String>('fs-store-not-ready'),
                    textAlign: TextAlign.center,
                    style: FsText.body.copyWith(color: colors.text),
                  ),
                ),
                if (failed) ...<Widget>[
                  const SizedBox(height: 16),
                  FsButton(
                    key: const ValueKey<String>('fs-store-retry'),
                    label: 'Try again',
                    onPressed: onRetry,
                  ),
                  if (onSignOut != null) ...<Widget>[
                    const SizedBox(height: 10),
                    FsButton.ghost(
                      key: const ValueKey<String>('fs-store-sign-out'),
                      label: 'Sign out of this phone',
                      onPressed: onSignOut,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The whole app when Firebase Authentication could not start in emulator
/// mode: no file of anyone is opened or shown, since whether the phone
/// holds a session is not known. Try again starts it again.
class SessionStartFailedApp extends StatefulWidget {
  const SessionStartFailedApp({
    super.key,
    required this.onRetry,
    this.themeMode = ThemeMode.system,
  });

  final Future<void> Function() onRetry;
  final ThemeMode themeMode;

  @override
  State<SessionStartFailedApp> createState() => _SessionStartFailedAppState();
}

class _SessionStartFailedAppState extends State<SessionStartFailedApp> {
  bool _trying = false;

  Future<void> _retry() async {
    if (_trying) return;
    setState(() => _trying = true);
    try {
      await widget.onRetry();
    } finally {
      if (mounted) setState(() => _trying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Forged & Sent',
      debugShowCheckedModeBanner: false,
      theme: FsTheme.light,
      darkTheme: FsTheme.dark,
      themeMode: widget.themeMode,
      home: Builder(
        builder: (BuildContext context) {
          final colors = FsColors.of(context);
          return Scaffold(
            backgroundColor: colors.background,
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(FsSpacing.page),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Sign-in could not start on this phone, so nothing '
                          'of yours is shown. Start the Firebase emulators, '
                          'then try again.',
                          key: const ValueKey<String>(
                            'fs-session-start-failed',
                          ),
                          textAlign: TextAlign.center,
                          style: FsText.body.copyWith(color: colors.text),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FsButton(
                        key: const ValueKey<String>('fs-session-start-retry'),
                        label: 'Try again',
                        onPressed: _trying ? null : _retry,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The developer status page: which mode this build runs in, and whether the
/// local emulator check passed. Reached from Today, and shown first when the
/// start-up check fails.
///
/// When no file could be opened at the start, the app opens on it at every
/// start while that lasts. If he is signed in then, it is all the app shows
/// him (see `buildFsRouter`): the file is his own, so he can sign out here,
/// and the next start then opens the phone's signed-out profile. His file
/// stays on the phone, closed.
class FoundationHomeScreen extends StatelessWidget {
  const FoundationHomeScreen({
    super.key,
    this.mode = 'preview',
    this.startupError,
    this.storageFailed = false,
  });

  final String mode;
  final String? startupError;
  final bool storageFailed;

  @override
  Widget build(BuildContext context) {
    final status = storageFailed
        ? 'Local storage could not be opened. Nothing is saved on this device.'
        : startupError != null
        ? 'Local emulator not available. No cloud fallback was attempted.'
        : mode == 'emulator'
        ? 'Verified local Auth, Firestore and Storage emulators (demo-forgedandsent).'
        : 'Preview mode. No Firebase cloud connection configured.';

    return Scaffold(
      appBar: AppBar(title: const Text('Build status')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.fitness_center, size: 64),
                const SizedBox(height: 24),
                const Text(
                  'Faith. Training. Brotherhood.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Flutter foundation is ready for the first devotional workout.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  status,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
                if (storageFailed) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Close the app and open it again.',
                    textAlign: TextAlign.center,
                  ),
                  const _StatusSignOut(),
                ] else if (startupError != null) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Start the Firebase emulators and relaunch the app.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Sign out of this phone" on the status page, while someone is signed in.
class _StatusSignOut extends ConsumerWidget {
  const _StatusSignOut();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(currentSessionProvider) is! SignedIn) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: FsButton.ghost(
        key: const ValueKey<String>('fs-status-sign-out'),
        label: 'Sign out of this phone',
        onPressed: () async {
          try {
            await ref.read(sessionActionsProvider).signOut();
          } catch (_) {
            // Still signed in: the button stays, and he can try again.
          }
        },
      ),
    );
  }
}
