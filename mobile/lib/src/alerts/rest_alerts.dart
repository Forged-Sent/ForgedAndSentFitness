import 'package:flutter_riverpod/flutter_riverpod.dart';

/// An alert on the screen: the number it is held under, and the stored end
/// of the rest it was given for. The end is null for an alert that carries
/// none (one set by a build that knew no better).
typedef ShownRestAlert = ({int id, DateTime? endsAtUtc});

/// The phone's part in the rest timer's alert: an alert the phone itself
/// gives at a set moment, also while the app is in the background or the
/// phone is locked.
///
/// This is a capability interface (`docs/knowledge/FLUTTER-PLATFORMS.md`,
/// ADR-0011). The app uses the adapter in
/// `local_notification_rest_alerts.dart` on Android and iOS, and
/// [UnsupportedRestAlerts] everywhere else. Tests use a fake. Screens and
/// view models see only this interface; no file outside `lib/src/alerts/`
/// imports the notification package.
///
/// **An alert carries no words from the app.** [schedule] and [show] take
/// a number and moments, and nothing else, so nothing about a workout, a
/// weight, reps, his body or his journal can be put in an alert. The
/// adapter's one fixed line says that the rest is over.
///
/// **An alert is for one rest.** Every alert carries the stored end of the
/// rest it is for. The phone alerts once for one number and one end:
/// giving the same alert a second time while the first is still on the
/// screen changes nothing he can hear. (On iOS this is not so; see the
/// adapter.) That is what lets the app and the phone both try to give an
/// alert without his hearing it twice.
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

  /// Whether the phone gives a waiting alert at its moment. False where
  /// the phone decides for itself how late it comes: Android 12 and
  /// later, until he allows "Alarms & reminders" for this app. One read.
  Future<bool> onTime();

  /// Opens the phone's own setting where he allows alerts on time
  /// ("Alarms & reminders" on Android), waits until he is back, and
  /// answers [onTime]. Called only when he asks for it on the page.
  Future<bool> openOnTimeSetting();

  /// Has the phone alert at [atUtc], for the rest that ends at
  /// [endsAtUtc]. The two are the same instant except in a device test
  /// whose clock is moved.
  ///
  /// An alert already waiting under [id] is replaced in one step: if the
  /// phone will not take the new one, the old one still waits. An alert on
  /// the screen is left alone.
  Future<void> schedule(
    int id, {
    required DateTime endsAtUtc,
    required DateTime atUtc,
  });

  /// Alerts now, for the rest that ended at [endsAtUtc], and takes back
  /// the alert still waiting under [id]. If the phone has given this very
  /// alert in the meantime, he hears nothing more.
  Future<void> show(int id, {required DateTime endsAtUtc});

  /// Takes back the alert waiting under [id]. Nothing happens if there is
  /// none. An alert on the screen is left alone.
  Future<void> takeBack(int id);

  /// Takes an alert off the screen. The alert waiting under the same
  /// number may go with it: whoever calls this sets that one again.
  Future<void> clear(ShownRestAlert alert);

  /// The rest alerts still waiting for their moment: the number each is
  /// held under, and the stored end it is for (null if it carries none).
  ///
  /// This is the adapter's own record. A phone that was told to stop the
  /// app may have dropped an alarm that is still listed here.
  Future<Map<int, DateTime?>> waiting();

  /// The rest alerts the phone has shown and he has not yet cleared.
  Future<List<ShownRestAlert>> shown();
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
  Future<bool> onTime() async => false;

  @override
  Future<bool> openOnTimeSetting() async => false;

  @override
  Future<void> schedule(
    int id, {
    required DateTime endsAtUtc,
    required DateTime atUtc,
  }) async {}

  @override
  Future<void> show(int id, {required DateTime endsAtUtc}) async {}

  @override
  Future<void> takeBack(int id) async {}

  @override
  Future<void> clear(ShownRestAlert alert) async {}

  @override
  Future<Map<int, DateTime?>> waiting() async => const <int, DateTime?>{};

  @override
  Future<List<ShownRestAlert>> shown() async => const <ShownRestAlert>[];
}

/// App-scoped. `main` supplies the adapter for the platform; without it,
/// and in tests that pass none, there are no alerts.
final restAlertsProvider = Provider<RestAlerts>(
  (ref) => const UnsupportedRestAlerts(),
);
