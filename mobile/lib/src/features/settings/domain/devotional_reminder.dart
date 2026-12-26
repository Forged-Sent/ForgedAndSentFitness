/// The morning devotional's reminder as he has set it: whether it is on, and
/// at what time of his day (record `2026-12-06-settings-reminders`, B).
class DevotionalReminder {
  const DevotionalReminder({this.on = false, this.hour = 6, this.minute = 0})
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  /// Reads [stored]. Anything else, or nothing, is a reminder that is off.
  factory DevotionalReminder.fromStored(String? stored) {
    final match = stored == null ? null : _pattern.firstMatch(stored);
    if (match == null) return const DevotionalReminder();
    return DevotionalReminder(
      on: match.group(1) == 'on',
      hour: int.parse(match.group(2)!),
      minute: int.parse(match.group(3)!),
    );
  }

  static final RegExp _pattern = RegExp(
    r'^(on|off) ([01]\d|2[0-3]):([0-5]\d)$',
  );

  final bool on;
  final int hour;
  final int minute;

  /// "on 06:00" or "off 06:00".
  String get stored =>
      '${on ? 'on' : 'off'} ${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';

  DevotionalReminder copyWith({bool? on, int? hour, int? minute}) =>
      DevotionalReminder(
        on: on ?? this.on,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  @override
  bool operator ==(Object other) =>
      other is DevotionalReminder &&
      other.on == on &&
      other.hour == hour &&
      other.minute == minute;

  @override
  int get hashCode => Object.hash(on, hour, minute);
}
