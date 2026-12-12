import '../domain/terms.dart';
import 'phone_agreement_store_memory.dart'
    if (dart.library.io) 'phone_agreement_store_native.dart'
    as platform;

/// Where the phone keeps the agreement made on it: a small file of the
/// app's own, outside every database file (FNS-005, "The terms before
/// sign-in"). It belongs to the phone, not to an account: sign-in,
/// sign-out and erasing his file leave it where it is. Removing the app
/// removes it.
abstract interface class PhoneAgreementStore {
  /// The agreement kept on this phone, or null if there is none, or if what
  /// is kept cannot be read.
  Future<PhoneAgreement?> read();

  /// Keeps [agreement] in place of whatever was kept. When this returns,
  /// it is on disk.
  Future<void> save(PhoneAgreement agreement);
}

/// The store this platform has: the app's own file on a phone, memory in
/// the web preview, which saves nothing (ADR-0005).
Future<PhoneAgreementStore> openPhoneAgreementStore() =>
    platform.openPhoneAgreementStore();

/// Keeps the agreement in memory only. The web preview and the widget
/// tests use it.
class MemoryPhoneAgreementStore implements PhoneAgreementStore {
  MemoryPhoneAgreementStore([this._kept]);

  PhoneAgreement? _kept;

  /// What it holds now.
  PhoneAgreement? get kept => _kept;

  /// How many times [save] was called.
  int saves = 0;

  @override
  Future<PhoneAgreement?> read() async => _kept;

  @override
  Future<void> save(PhoneAgreement agreement) async {
    saves++;
    _kept = agreement;
  }
}
