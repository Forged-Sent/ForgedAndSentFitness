/// The terms a man agrees to before anything else (FNS-005; the maintainer's
/// answer to S4a-Q1, choice A, 2026-12-08).
///
/// No terms text exists yet. Until it does, every screen that would show
/// the documents shows the marked placeholder of decision O5 (2026-11-28:
/// "checkbox built, placeholder text, emulator only"), and S4a runs in the
/// emulator only.
library;

/// The version of the terms this build asks him to agree to.
///
/// It is also the id of his account's agreement record on the server,
/// `users/{uid}/agreements/{version}`, so it keeps the form the rules
/// accept: lowercase letters, digits, dots, underscores and hyphens.
const String currentTermsVersion = 'placeholder-1';

/// Said wherever the documents of the terms belong, until they exist.
const String termsPlaceholder =
    'Placeholder. The terms are not written yet. This build runs on the '
    'local emulator only, and nothing you agree to here is final.';

/// The agreement kept on this phone: the version of the terms and the time
/// he agreed, and nothing else. It belongs to the phone, not to an account,
/// and it is never sent (FNS-005, "The terms before sign-in").
class PhoneAgreement {
  const PhoneAgreement({required this.version, required this.agreedAt});

  final String version;

  /// When he tapped "I agree", by the phone's clock.
  final DateTime agreedAt;

  /// Whether this agreement is to [version], so that the app may go on.
  bool covers(String version) => this.version == version;

  Map<String, Object> toJson() => <String, Object>{
    'version': version,
    'agreedAt': agreedAt.toUtc().toIso8601String(),
  };

  /// Reads what [toJson] wrote. Anything else is no agreement: the page is
  /// shown again, which is the safe way to be wrong.
  static PhoneAgreement? fromJson(Object? json) {
    if (json is! Map) return null;
    final version = json['version'];
    final agreedAt = json['agreedAt'];
    if (version is! String || version.isEmpty || agreedAt is! String) {
      return null;
    }
    final time = DateTime.tryParse(agreedAt);
    if (time == null) return null;
    return PhoneAgreement(version: version, agreedAt: time.toLocal());
  }

  @override
  bool operator ==(Object other) =>
      other is PhoneAgreement &&
      other.version == version &&
      other.agreedAt.isAtSameMomentAs(agreedAt);

  @override
  int get hashCode => Object.hash(version, agreedAt.millisecondsSinceEpoch);
}
