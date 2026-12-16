/// How the app looks: his choice in Settings (record
/// `2026-12-06-settings-appearance`, choice B, open). Kept on this phone.
enum Appearance {
  dark,
  light,

  /// As the phone is set. What the app does until he chooses.
  phone;

  /// The stored name, or [phone] for none or one the app does not know.
  static Appearance named(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return phone;
  }
}
