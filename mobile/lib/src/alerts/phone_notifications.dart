import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Shared by the rest alarm and the rest-permission check for workouts.
const String androidRestAlertChannel = 'rest_timer';

/// The notification package, set up once for everything in this folder that
/// uses it.
///
/// The package holds one set-up and one listener for taps in the whole app:
/// a second set-up without the listener would silence the first. So each
/// adapter works through one of these, and the app has a single one.
class PhoneNotifications {
  PhoneNotifications({FlutterLocalNotificationsPlugin? plugin})
    : plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin plugin;
  Future<void>? _ready;
  final StreamController<String> _taps = StreamController<String>.broadcast();

  /// The payload of each notification he taps while the app is running.
  Stream<String> get taps => _taps.stream;

  AndroidFlutterLocalNotificationsPlugin? get android => plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get ios => plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  /// Sets the package up, once. This asks him nothing: on iOS the package
  /// would otherwise prompt for permission here, at app launch.
  Future<void> setUp() {
    final ready = _ready ??= plugin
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
          onDidReceiveNotificationResponse: (NotificationResponse response) {
            final payload = response.payload;
            if (payload != null) _taps.add(payload);
          },
        )
        .then<void>((_) {});
    // A set-up that failed is tried again by the next call.
    ready.then<void>((_) {}, onError: (Object _) => _ready = null);
    return ready;
  }

  /// Whether the phone shows this app's notifications now.
  Future<bool> allowed() async {
    await setUp();
    if (android case final android?) {
      return await android.areNotificationsEnabled() ?? false;
    }
    final options = await ios?.checkPermissions();
    return options?.isEnabled ?? false;
  }

  /// Shows the phone's own prompt. Android 13 and later have one; earlier
  /// versions answer how the phone's settings stand.
  Future<bool> ask() async {
    await setUp();
    if (android case final android?) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }
}
