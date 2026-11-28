import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone's part in the rest timer's alert: an alert the phone itself
/// gives at a set moment, also while the app is in the background or the
/// phone is locked.
///
/// This is a capability interface (`docs/knowledge/FLUTTER-PLATFORMS.md`).
/// The app uses the adapter in `local_notification_rest_alerts.dart` on
/// Android and iOS, and [UnsupportedRestAlerts] everywhere else. Tests use
/// a fake. Screens and view models see only this interface; no file
/// outside `lib/src/alerts/` imports the notification package.
///
/// **An alert carries no words from the app.** [schedule] takes a number
/// and a moment, [show] a number, and nothing else, so nothing about a
/// workout, a weight, reps, his body or his journal can be put in an
/// alert. The adapter's one fixed line says that the rest is over.
abstract interface class RestAlerts {
  /// False where the platform has no such alert (the web preview). Nothing
  /// else here is called then.
  bool get supported;

  /// Whether the phone shows this app's alerts now. One read; it never
  /// asks him anything.
  Future<bool> allowed();

  /// Asks him, with the phone's own prompt, to allow alerts, and answers
  /// whether they are allowed afterwards. On a phone that needs no prompt
  /// this is [allowed].
  ///
  /// Whoever calls this decides when and how often: see `RestAlertKeeper`.
  Future<bool> ask();

  /// Has the phone alert at [atUtc]. An alert already held under [id],
  /// waiting or shown, is replaced, so asking twice leaves one.
  Future<void> schedule(int id, DateTime atUtc);

  /// Alerts now. An alert already held under [id], waiting or shown, is
  /// replaced, so he is alerted once.
  Future<void> show(int id);

  /// Takes back the alert held under [id], whether it is still waiting or
  /// already shown. Nothing happens if there is none.
  Future<void> cancel(int id);

  /// The ids of the rest alerts still waiting for their moment.
  Future<Set<int>> waiting();

  /// The ids of the rest alerts the phone has shown and he has not yet
  /// cleared.
  Future<Set<int>> shown();
}

/// Where there are no rest alerts: the web preview, and any platform the
/// adapter has not been run on. The rest timer works on screen as it
/// always has.
class UnsupportedRestAlerts implements RestAlerts {
  const UnsupportedRestAlerts();

  @override
  bool get supported => false;

  @override
  Future<bool> allowed() async => false;

  @override
  Future<bool> ask() async => false;

  @override
  Future<void> schedule(int id, DateTime atUtc) async {}

  @override
  Future<void> show(int id) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<Set<int>> waiting() async => const <int>{};

  @override
  Future<Set<int>> shown() async => const <int>{};
}

/// App-scoped. `main` supplies the adapter for the platform; without it,
/// and in tests that pass none, there are no alerts.
final restAlertsProvider = Provider<RestAlerts>(
  (ref) => const UnsupportedRestAlerts(),
);
