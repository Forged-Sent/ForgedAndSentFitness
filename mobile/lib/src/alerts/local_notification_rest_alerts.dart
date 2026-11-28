import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'rest_alerts.dart';

/// [RestAlerts] on Android and iOS: a local notification the phone is
/// asked to show at a set moment, through `flutter_local_notifications`.
///
/// The only file in the app that imports that package (a test holds this).
///
/// On Android the phone is asked with an alarm. An alarm is on time only
/// when the app may set exact alarms; that needs a permission on Android
/// 12 and later which this app does not declare, so there the alarm is an
/// inexact one and the phone may give the alert late. Where exact alarms
/// are allowed (Android 11 and earlier need no permission) an exact one is
/// used. While the app itself is running it does not wait for a late
/// alarm: `RestAlertKeeper` gives the alert with [show]. See the feature
/// contract, FNS-004, for what was measured.
class LocalNotificationRestAlerts implements RestAlerts {
  LocalNotificationRestAlerts({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Everything an alert says. It names no exercise, weight or number.
  static const String alertText = 'Rest is over';

  /// The Android channel the alerts are shown on. He can change its sound
  /// and vibration in the phone's settings; the app cannot once it exists.
  static const String channelId = 'rest_timer';
  static const String channelName = 'Rest timer';
  static const String channelDescription = 'An alert when a rest is over.';

  /// Carried by every alert of this kind, so that [held] and nothing else
  /// in the app's future notifications are told apart. Never shown.
  static const String marker = 'fs-rest-alert';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      // Sound, vibration and a banner, as the phone's settings allow.
      importance: Importance.high,
      priority: Priority.high,
      // The line holds nothing private, so the lock screen may show it.
      visibility: NotificationVisibility.public,
      // A late alarm for an alert that is already on the screen changes
      // nothing he can hear. [schedule] and [show] clear the old alert
      // first, so every new alert is heard.
      onlyAlertOnce: true,
    ),
    // Shown also while the app is open; no number on the app's icon.
    iOS: DarwinNotificationDetails(
      presentBanner: true,
      presentList: true,
      presentSound: true,
      presentBadge: false,
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  /// Sets the plugin up, once. This asks him nothing: on iOS the plugin
  /// would otherwise prompt for permission here, at app launch.
  Future<void> _setUp() {
    final ready = _ready ??= _plugin
        .initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
              defaultPresentBadge: false,
            ),
          ),
        )
        .then<void>((_) {});
    // A set-up that failed is tried again by the next call.
    ready.then<void>((_) {}, onError: (Object _) => _ready = null);
    return ready;
  }

  @override
  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<bool> allowed() async {
    await _setUp();
    final android = _android;
    if (android != null)
      return await android.areNotificationsEnabled() ?? false;
    final options = await _ios?.checkPermissions();
    return options?.isEnabled ?? false;
  }

  @override
  Future<bool> ask() async {
    await _setUp();
    final android = _android;
    if (android != null) {
      // Android 13 and later show the system prompt; earlier versions have
      // none and answer how the phone's settings stand.
      return await android.requestNotificationsPermission() ?? false;
    }
    return await _ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<void> schedule(int id, DateTime atUtc) async {
    await _setUp();
    final at = _wholeSecondNotBefore(atUtc.toUtc());
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    // An alert of an earlier rest still on the screen goes first.
    await _plugin.cancel(id: id);
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: alertText,
        // A moment in UTC needs no time zone database.
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: marker,
      );
    } on ArgumentError {
      // The moment passed while this was on its way: the plugin takes no
      // moment in the past. The rest is over, so the alert is given now.
      await _showNow(id);
    }
  }

  @override
  Future<void> show(int id) async {
    await _setUp();
    // Also takes back the alarm still waiting under this number.
    await _plugin.cancel(id: id);
    await _showNow(id);
  }

  Future<void> _showNow(int id) => _plugin.show(
    id: id,
    title: alertText,
    notificationDetails: _details,
    payload: marker,
  );

  @override
  Future<void> cancel(int id) async {
    await _setUp();
    await _plugin.cancel(id: id);
  }

  @override
  Future<Set<int>> waiting() async {
    await _setUp();
    return <int>{
      for (final waiting in await _plugin.pendingNotificationRequests())
        if (waiting.payload == marker) waiting.id,
    };
  }

  @override
  Future<Set<int>> shown() async {
    await _setUp();
    final ids = <int>{};
    for (final shown in await _plugin.getActiveNotifications()) {
      final id = shown.id;
      // Android gives a shown notification's channel and not its payload.
      if (id != null &&
          (shown.payload == marker || shown.channelId == channelId)) {
        ids.add(id);
      }
    }
    return ids;
  }

  /// The plugin hands the phone a moment in whole seconds and drops the
  /// rest. Dropping would alert up to a second before the timer on screen
  /// reads zero, so the moment is moved up to the next whole second.
  static DateTime _wholeSecondNotBefore(DateTime utc) {
    final ms = utc.millisecondsSinceEpoch;
    final exact = ms % 1000 == 0 && utc.microsecond == 0;
    return DateTime.fromMillisecondsSinceEpoch(
      exact ? ms : (ms ~/ 1000 + 1) * 1000,
      isUtc: true,
    );
  }
}
