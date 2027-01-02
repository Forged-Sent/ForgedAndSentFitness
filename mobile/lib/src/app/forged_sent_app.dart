import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../alerts/devotional_reminders.dart';
import '../alerts/open_workout_reminders.dart';
import '../core/clock.dart';
import '../design/fs_theme.dart';
import '../features/settings/application/devotional_reminder_keeper.dart';
import '../features/settings/domain/appearance.dart';
import '../features/settings/presentation/appearance_card.dart';
import '../features/workout/application/open_workout_reminder_keeper.dart';
import '../features/workout/application/rest_alert_keeper.dart';
import '../features/workout/domain/workout_session.dart';
import 'fs_router.dart';
import 'local_store.dart';

/// The app. It must sit under a `ProviderScope` that supplies
/// `localStoreProvider`; `main` and the tests each do that.
class ForgedSentApp extends ConsumerStatefulWidget {
  const ForgedSentApp({
    super.key,
    this.mode = 'preview',
    this.startupError,
    this.storageFailed = false,
    this.themeMode = ThemeMode.system,
  });

  final String mode;
  final String? startupError;

  /// True when the member's local storage could not be opened. The app
  /// then runs without saving, says so, and opens on the status page.
  final bool storageFailed;

  /// The look while he has not chosen one in Settings: the phone's dark or
  /// light setting, unless a test fixes it.
  final ThemeMode themeMode;

  @override
  ConsumerState<ForgedSentApp> createState() => _ForgedSentAppState();
}

class _ForgedSentAppState extends ConsumerState<ForgedSentApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _trainScroll = ScrollController();

  late final GoRouter _router = buildFsRouter(
    mode: widget.mode,
    startupError: widget.startupError,
    storageFailed: widget.storageFailed,
    trainScroll: _trainScroll,
  );

  /// Coming back to the app after midnight: Today must not still show
  /// yesterday. Timers do not run while the app is in the background.
  ///
  /// He may also have turned the app's notifications on or off in the
  /// phone's settings while he was away: the rest alerts follow that.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      ref.read(todayDateProvider.notifier).refresh();
      _syncRestAlerts();
      _syncReminders();
      _reconcileWorkoutReminders();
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
    // Reconcile at startup and when a new store takes over the phone's alarms.
    ref.listenManual(
      devotionalReminderKeeperProvider,
      (_, keeper) => unawaited(keeper.sync()),
      fireImmediately: true,
    );
    // The row is made full again also when the app stays open for days.
    ref.listenManual(todayDateProvider, (_, _) => _syncReminders());
    unawaited(_followReminders());
    _reconcileWorkoutReminders();
    ref.listenManual(localStoreProvider, (_, _) {
      _workoutCheck = Object();
      _workoutBannerToken = null;
      _dismissTrainReminder();
      _reconcileWorkoutReminders();
    });
    unawaited(_followWorkoutReminders());
  }

  void _syncRestAlerts() => ref.read(restAlertKeeperProvider).sync();

  /// He may be in another time zone than when he last had the app open.
  void _syncReminders() => ref.read(devotionalReminderKeeperProvider).sync();

  StreamSubscription<void>? _reminderTaps;
  StreamSubscription<String>? _workoutReminderTaps;
  StreamSubscription<WorkoutSession?>? _deferredWorkout;
  Object? _workoutCheck;
  Object? _workoutBannerToken;

  void _reconcileWorkoutReminders() {
    final store = ref.read(localStoreProvider);
    unawaited(ref.read(openWorkoutReminderKeeperProvider).reconcile(store));
  }

  Future<void> _followWorkoutReminders() async {
    final reminders = ref.read(openWorkoutRemindersProvider);
    if (!reminders.supported || widget.startupError != null) return;
    _workoutReminderTaps = reminders.taps.listen((key) {
      if (!mounted) return;
      unawaited(_openTrain(ref.read(localStoreProvider), key));
    });
    final store = ref.read(localStoreProvider);
    final launchCheck = _workoutCheck = Object();
    try {
      final key = await reminders.startedTheApp();
      if (key != null &&
          mounted &&
          identical(launchCheck, _workoutCheck) &&
          identical(store, ref.read(localStoreProvider))) {
        unawaited(_openTrain(store, key));
      }
    } on Object {
      // Train is still available from the tab bar.
    }
  }

  Future<void> _openTrain(
    LocalStore store,
    String key, {
    Object? bannerToken,
  }) async {
    if (!mounted ||
        !identical(store, ref.read(localStoreProvider)) ||
        (bannerToken != null && !identical(bannerToken, _workoutBannerToken)))
      return;
    final check = _workoutCheck = Object();
    final String sessionId;
    try {
      final ids = await store.workouts.openSessionIds(store.ownerId);
      if (!mounted ||
          !identical(check, _workoutCheck) ||
          !identical(store, ref.read(localStoreProvider)) ||
          (bannerToken != null &&
              !identical(bannerToken, _workoutBannerToken))) {
        return;
      }
      final match = ids
          .where((id) => openWorkoutAlarmKey(store.ownerId, id) == key)
          .firstOrNull;
      if (match == null) {
        if (bannerToken != null) unawaited(_dismissTrainReminder());
        return;
      }
      sessionId = match;
    } on Object {
      return;
    }
    ref.read(todayDateProvider.notifier).refresh();
    final messenger = _messengerKey.currentState;
    if (openTrainFromReminder(_router)) {
      if (_trainScroll.hasClients) _trainScroll.jumpTo(0);
      _dismissTrainReminder();
    } else if (messenger != null) {
      if (_deferredTrainReminder != null || _trainReminderExit != null) {
        // A controller can only close the first banner. Wait for the old
        // one to leave before showing another, then recheck the latest tap.
        await _dismissTrainReminder();
        if (!mounted ||
            !identical(check, _workoutCheck) ||
            !identical(store, ref.read(localStoreProvider)))
          return;
        await _openTrain(store, key);
        return;
      }
      final token = _workoutBannerToken = Object();
      final banner = messenger.showMaterialBanner(
        MaterialBanner(
          content: const Text(
            'Finish or close what you’re working on, then open Train.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                if (identical(token, _workoutBannerToken))
                  _dismissTrainReminder();
              },
              child: const Text('Dismiss'),
            ),
            TextButton(
              onPressed: () =>
                  unawaited(_openTrain(store, key, bannerToken: token)),
              child: const Text('Open Train'),
            ),
          ],
        ),
      );
      _deferredTrainReminder = banner;
      _deferredWorkout = store.workouts.watchSessionById(sessionId).listen(
        (session) {
          if (!mounted ||
              !identical(token, _workoutBannerToken) ||
              !identical(store, ref.read(localStoreProvider))) {
            return;
          }
          if (session == null ||
              session.finished ||
              session.ownerId != store.ownerId) {
            unawaited(_dismissTrainReminder());
          }
        },
        // A failed read does not establish that the workout closed.
        onError: (Object _) {},
      );
      unawaited(
        banner.closed.then<void>((_) {
          if (identical(_deferredTrainReminder, banner)) {
            _deferredTrainReminder = null;
            if (identical(_workoutBannerToken, token)) {
              _workoutBannerToken = null;
              _stopWatchingDeferredWorkout();
            }
          }
        }),
      );
    }
  }

  ScaffoldFeatureController<MaterialBanner, MaterialBannerClosedReason>?
  _deferredTrainReminder;

  Future<void>? _trainReminderExit;

  void _stopWatchingDeferredWorkout() {
    unawaited(_deferredWorkout?.cancel());
    _deferredWorkout = null;
  }

  Future<void> _dismissTrainReminder() {
    _workoutBannerToken = null;
    _stopWatchingDeferredWorkout();
    final banner = _deferredTrainReminder;
    _deferredTrainReminder = null;
    if (banner == null) return _trainReminderExit ?? Future<void>.value();
    final exit = banner.closed.then<void>((_) {});
    _trainReminderExit = exit;
    unawaited(
      exit.then<void>((_) {
        if (identical(_trainReminderExit, exit)) _trainReminderExit = null;
      }),
    );
    banner.close();
    return exit;
  }

  /// A tap on a reminder opens today's reading, also when it is what started
  /// the app.
  Future<void> _followReminders() async {
    final reminders = ref.read(devotionalRemindersProvider);
    if (!reminders.supported) return;
    _reminderTaps = reminders.taps.listen((_) => _openReading());
    // A start that failed shows its own page first.
    if (widget.startupError != null) return;
    try {
      if (await reminders.startedTheApp()) _openReading();
    } on Object {
      // The phone did not say. The app opens on Today, one tap away.
    }
  }

  void _openReading() {
    if (!mounted) return;
    // The app may have been away since yesterday.
    ref.read(todayDateProvider.notifier).refresh();
    openTodaysReading(_router);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_reminderTaps?.cancel());
    unawaited(_workoutReminderTaps?.cancel());
    _stopWatchingDeferredWorkout();
    _router.dispose();
    _trainScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(shownAppearanceProvider);
    return MaterialApp.router(
      title: 'Forged & Sent',
      // The corner ribbon would sit on top of the brand bar.
      debugShowCheckedModeBanner: false,
      theme: FsTheme.light,
      darkTheme: FsTheme.dark,
      themeMode: switch (appearance) {
        Appearance.dark => ThemeMode.dark,
        Appearance.light => ThemeMode.light,
        Appearance.phone => widget.themeMode,
      },
      routerConfig: _router,
      scaffoldMessengerKey: _messengerKey,
    );
  }
}

/// The developer status page: which mode this build runs in, and whether the
/// local emulator check passed. Reached from Today, and shown first when the
/// start-up check fails.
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
