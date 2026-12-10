import 'phone_agreement_store.dart';

/// The web preview keeps nothing (ADR-0005): the agreement lasts as long as
/// the page.
Future<PhoneAgreementStore> openPhoneAgreementStore() async =>
    MemoryPhoneAgreementStore();
