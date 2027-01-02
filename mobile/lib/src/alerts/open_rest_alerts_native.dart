import 'devotional_reminders.dart';
import 'local_notification_devotional_reminders.dart';
import 'local_notification_open_workout_reminders.dart';
import 'local_notification_rest_alerts.dart';
import 'open_workout_reminders.dart';
import 'phone_notifications.dart';
import 'rest_alerts.dart';

/// The one set-up of the notification package all adapters work through.
final PhoneNotifications _phone = PhoneNotifications();

/// Local notifications on Android and iOS. Desktop is not a target of
/// this app yet (ADR-0003) and the adapter has never run there, so it
/// gets none.
RestAlerts openRestAlerts() {
  final alerts = LocalNotificationRestAlerts(phone: _phone);
  return alerts.supported ? alerts : const UnsupportedRestAlerts();
}

/// As [openRestAlerts], for the morning devotional's reminders.
DevotionalReminders openDevotionalReminders() {
  final reminders = LocalNotificationDevotionalReminders(phone: _phone);
  return reminders.supported
      ? reminders
      : const UnsupportedDevotionalReminders();
}

OpenWorkoutReminders openWorkoutReminders() {
  final reminders = LocalNotificationOpenWorkoutReminders(phone: _phone);
  return reminders.supported
      ? reminders
      : const UnsupportedOpenWorkoutReminders();
}
