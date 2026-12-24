import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/terms/application/startup_agreement.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';

class _NeverRead extends MemoryPhoneAgreementStore {
  @override
  Future<PhoneAgreement?> read() => Completer<PhoneAgreement?>().future;
}

/// The review of S4a slice 2 at `87df3a8` (2026-12-23): the phone's own
/// agreement is opened and read before the first frame, and neither is
/// waited for without end, nor is a store that keeps nothing taken for the
/// phone's.
void main() {
  final kept = PhoneAgreement(
    version: currentTermsVersion,
    agreedAt: DateTime(2026, 12, 9),
  );

  test('opened and read: the agreement the phone holds', () async {
    final start = await phoneAgreementForStart(
      () async => MemoryPhoneAgreementStore(kept),
    );
    expect(start.failed, isFalse);
    expect(start.agreement, kept);
  });

  test('an agreement asked for by a device test is kept first', () async {
    final store = MemoryPhoneAgreementStore();
    final start = await phoneAgreementForStart(
      () async => store,
      agreeFirst: kept,
    );
    expect(start.failed, isFalse);
    expect(start.agreement, kept);
    expect(store.kept, kept);
  });

  testWidgets('its folder is never found: the start goes on after the wait, '
      'and says no storage could be opened', (tester) async {
    StartupAgreement? start;
    unawaited(
      phoneAgreementForStart(
        () => Completer<PhoneAgreementStore>().future,
      ).then((value) => start = value),
    );
    await tester.pump(const Duration(seconds: 9));
    expect(start, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(start?.failed, isTrue);
    expect(start?.agreement, isNull);
  });

  testWidgets('its file is never read: the same', (tester) async {
    StartupAgreement? start;
    unawaited(
      phoneAgreementForStart(
        () async => _NeverRead(),
      ).then((value) => start = value),
    );
    await tester.pump(const Duration(seconds: 11));
    expect(start?.failed, isTrue);
  });

  test('its folder cannot be reached: no storage, not an agreement kept in '
      'memory as if it were on the phone', () async {
    final start = await phoneAgreementForStart(
      () async => throw StateError('The test has no folder.'),
    );
    expect(start.failed, isTrue);
    expect(start.agreement, isNull);
  });
}
