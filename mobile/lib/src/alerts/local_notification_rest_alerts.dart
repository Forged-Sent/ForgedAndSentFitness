import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'rest_alerts.dart';

/// [RestAlerts] on Android and iOS: a local notification the phone is
/// asked to show at a set moment, through `flutter_local_notifications`.
///
/// The only file in the app that imports that package (a test holds this).
///
/// **On time or late.** On Android the phone is asked with an alarm. An
/// alarm is on time only when the app may set exact alarms. Android 11 and
/// earlier need no permission for that. On Android 12 and later it is the
/// permission `SCHEDULE_EXACT_ALARM`, which the app declares and which, on
/// Android 14 and later, he must switch on himself under "Alarms &
/// reminders" ([openOnTimeSetting] takes him there). Until he does, the
/// alarm is an inexact one and the phone may give the alert late. While
/// the app itself is running it does not wait for a late alarm:
/// `RestAlertKeeper` gives the alert with [show]. See ADR-0011 and the
/// feature contract, FNS-004, for what was measured.
///
/// **One alert for one rest.** On Android a notification is known by a
/// tag and a number. The number is the exercise's; the tag is the stored
/// end of the rest. So:
///
/// * the alert of a new rest is another notification than the alert of an
///   earlier rest of the same exercise still on the screen, and is heard;
/// * the same alert given twice (by the phone's alarm and by the app) is
///   one notification, and with `onlyAlertOnce` the second is not heard;
/// * the plugin's `cancel` without a tag takes back the waiting alarm and
///   leaves the alert on the screen alone, which has a tag.
///
/// The alarm itself is known by the number only, so one alert waits per
/// exercise, and setting it again replaces it.
///
/// **iOS has no tags.** There the end travels in the payload, one
/// notification is known by its number alone, and taking back a waiting
/// alert also removes the one on the screen. The app giving an alert
/// that iOS gives at the same moment could therefore be heard twice.
/// None of the iOS side has been run.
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

  /// Starts the payload of every alert of this kind, so that these and
  /// nothing else in the app's future notifications are told apart. The
  /// stored end follows it. Never shown.
  static const String marker = 'fs-rest-alert';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  /// The stored end as the alert carries it: a whole number, the
  /// microseconds since 1970 in UTC. Nothing else is ever put in a tag.
  static String tagFor(DateTime endsAtUtc) =>
      '${endsAtUtc.toUtc().microsecondsSinceEpoch}';

  static String payloadFor(DateTime endsAtUtc) =>
      '$marker:${tagFor(endsAtUtc)}';

  static DateTime? _endFromTag(String? tag) {
    final microseconds = tag == null ? null : int.tryParse(tag);
    return microseconds == null
        ? null
        : DateTime.fromMicrosecondsSinceEpoch(microseconds, isUtc: true);
  }

  static DateTime? _endFromPayload(String payload) =>
      payload.startsWith('$marker:')
      ? _endFromTag(payload.substring(marker.length + 1))
      : null;

  static bool _isOurs(String? payload) =>
      payload != null && (payload == marker || payload.startsWith('$marker:'));

  static NotificationDetails _details(DateTime endsAtUtc) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          // Sound, vibration and a banner, as the phone's settings allow.
          importance: Importance.high,
          priority: Priority.high,
          // The line holds nothing private, so the lock screen may show it.
          visibility: NotificationVisibility.public,
          // The rest this alert is for. See the class comment.
          tag: tagFor(endsAtUtc),
          // The same alert given a second time while the first is on the
          // screen changes nothing he can hear.
          onlyAlertOnce: true,
        ),
        // Shown also while the app is open; no number on the app's icon.
        iOS: const DarwinNotificationDetails(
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
  Future<bool> onTime() async {
    await _setUp();
    final android = _android;
    // iOS gives a local notification at its moment.
    if (android == null) return true;
    return await android.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> openOnTimeSetting() async {
    await _setUp();
    final android = _android;
    if (android == null) return true;
    // Opens "Alarms & reminders" for this app and completes when he is
    // back. Where no permission is needed it opens nothing.
    await android.requestExactAlarmsPermission();
    return await android.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<void> schedule(
    int id, {
    required DateTime endsAtUtc,
    required DateTime atUtc,
  }) async {
    await _setUp();
    final at = _wholeSecondNotBefore(atUtc.toUtc());
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    try {
      // Nothing is taken back first: the phone replaces the alarm it
      // holds under this number, and keeps it if it will not take this.
      await _plugin.zonedSchedule(
        id: id,
        title: alertText,
        // A moment in UTC needs no time zone database.
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: _details(endsAtUtc),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payloadFor(endsAtUtc),
      );
    } on ArgumentError {
      // The moment passed while this was on its way: the plugin takes no
      // moment in the past. The rest is over, so the alert is given now.
      await show(id, endsAtUtc: endsAtUtc);
    }
  }

  @override
  Future<void> show(int id, {required DateTime endsAtUtc}) async {
    await _setUp();
    // The alarm still waiting under this number goes first, so it cannot
    // come later. On Android an alert the alarm has just put on the screen
    // stays (it has a tag, and this names none), and the line below is
    // then the same alert again, which is not heard.
    await _plugin.cancel(id: id);
    await _plugin.show(
      id: id,
      title: alertText,
      notificationDetails: _details(endsAtUtc),
      payload: payloadFor(endsAtUtc),
    );
  }

  @override
  Future<void> takeBack(int id) async {
    await _setUp();
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> clear(ShownRestAlert alert) async {
    await _setUp();
    final end = alert.endsAtUtc;
    // The plugin takes back the alarm waiting under the number as well.
    await _plugin.cancel(id: alert.id, tag: end == null ? null : tagFor(end));
  }

  @override
  Future<Map<int, DateTime?>> waiting() async {
    await _setUp();
    return <int, DateTime?>{
      for (final waiting in await _plugin.pendingNotificationRequests())
        if (_isOurs(waiting.payload))
          waiting.id: _endFromPayload(waiting.payload!),
    };
  }

  @override
  Future<List<ShownRestAlert>> shown() async {
    await _setUp();
    final alerts = <ShownRestAlert>[];
    for (final shown in await _plugin.getActiveNotifications()) {
      final id = shown.id;
      if (id == null) continue;
      final payload = shown.payload;
      if (_isOurs(payload)) {
        // iOS gives a shown notification's payload.
        alerts.add((id: id, endsAtUtc: _endFromPayload(payload!)));
      } else if (shown.channelId == channelId) {
        // Android gives its channel and its tag, and not its payload.
        alerts.add((id: id, endsAtUtc: _endFromTag(shown.tag)));
      }
    }
    return alerts;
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
