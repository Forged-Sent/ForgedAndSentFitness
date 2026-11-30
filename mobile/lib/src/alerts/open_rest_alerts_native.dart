import 'local_notification_rest_alerts.dart';
import 'rest_alerts.dart';

/// Local notifications on Android and iOS. Desktop is not a target of
/// this app yet (ADR-0003) and the adapter has never run there, so it
/// gets none.
RestAlerts openRestAlerts() {
  final alerts = LocalNotificationRestAlerts();
  return alerts.supported ? alerts : const UnsupportedRestAlerts();
}
