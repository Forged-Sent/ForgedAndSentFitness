import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/session/application/session_actions.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/terms/application/terms_gate.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';

import '../../support/fs_test_support.dart';

/// Settings whose file fails when the test says so.
class _Settings extends MemorySettingsRepository {
  /// The mark that he must agree again cannot be written.
  bool failMark = false;

  /// Once the mark has been written, no read of the file answers.
  bool failReadsAfterMark = false;
  bool _markWritten = false;

  void _read() {
    if (failReadsAfterMark && _markWritten) {
      throw StateError('The test refused this read.');
    }
  }

  @override
  Future<bool> mustAgreeAgain() async {
    _read();
    return super.mustAgreeAgain();
  }

  @override
  Future<List<String>> owedAgreements() async {
    _read();
    return super.owedAgreements();
  }

  @override
  Future<String?> recordedAgreement() async {
    _read();
    return super.recordedAgreement();
  }

  @override
  Future<void> markAgreementRefused(String version) async {
    if (failMark) throw StateError('The test refused this write.');
    await super.markAgreementRefused(version);
    _markWritten = true;
  }
}

/// The review of S4a slice 2 at `87df3a8` (2026-12-23), the three High
/// findings about a record the server refuses for good: a refusal, once it
/// is known, closes the app to him whatever his file does next, and only
/// an agreement he makes after it opens it again.
void main() {
  late FakeSessionRepository sessions;
  late ProviderContainer container;
  late _Settings settings;

  AccountAgreementState shown() =>
      container.read(accountAgreementProvider).state;

  setUp(() {
    sessions = FakeSessionRepository(
      signedInAs: const SignedIn(uid: 'man1', method: SignInMethod.apple),
    );
    settings = _Settings();
    final plain = testStore(ownerId: 'man1');
    final man1 = LocalStore(
      ownerId: 'man1',
      days: plain.days,
      journal: plain.journal,
      settings: settings,
      workouts: plain.workouts,
      close: () async {},
    );
    container = ProviderContainer(
      overrides: [
        startupStoreProvider.overrideWithValue(man1),
        accountStoreOpenerProvider.overrideWithValue(
          (String uid) async => testStore(ownerId: uid),
        ),
        profileStoreOpenerProvider.overrideWithValue(() async => testStore()),
        sessionRepositoryProvider.overrideWithValue(sessions),
        phoneAgreementStoreProvider.overrideWithValue(
          MemoryPhoneAgreementStore(),
        ),
        startupPhoneAgreementProvider.overrideWithValue(
          PhoneAgreement(
            version: currentTermsVersion,
            agreedAt: DateTime(2026, 12, 9),
          ),
        ),
      ],
    );
  });
  tearDown(() => container.dispose());

  test('two versions owed, the older refused for good and the current one '
      'not: he must agree again, and the current one\'s record, agreed to '
      'before the refusal, does not take the mark away (K73)', () async {
    await settings.setOwedAgreement('placeholder-0');
    await settings.setOwedAgreement(currentTermsVersion);
    sessions.refusedVersions.add('placeholder-0');
    final actions = container.read(sessionActionsProvider);
    await actions.settleOwedAgreement();

    expect(await settings.mustAgreeAgain(), isTrue);
    expect(shown(), AccountAgreementState.refused);
    expect(container.read(termsAgreedProvider), isFalse);

    // Coming back to the app, or a later try, does not open it either.
    await actions.settleOwedAgreement();
    expect(await settings.mustAgreeAgain(), isTrue);
    expect(shown(), AccountAgreementState.refused);
    expect(container.read(termsAgreedProvider), isFalse);

    // Only his agreement after the refusal does.
    await actions.agreeToCurrentTerms();
    expect(await settings.mustAgreeAgain(), isFalse);
    expect(shown(), AccountAgreementState.agreed);
    expect(container.read(termsAgreedProvider), isTrue);
    expect(sessions.agreements, contains(('man1', currentTermsVersion)));
  });

  test('past the terms already, a later try is refused for good and his '
      'file then cannot be written: the app is closed to him at once, not '
      'left open as after a read that failed', () async {
    sessions.reachable = false;
    await settings.setOwedAgreement(currentTermsVersion);
    final actions = container.read(sessionActionsProvider);
    await actions.settleOwedAgreement();
    expect(shown(), AccountAgreementState.owed);
    expect(container.read(termsAgreedProvider), isTrue);

    sessions
      ..reachable = true
      ..refuseRecords = true;
    settings.failMark = true;
    await expectLater(actions.settleOwedAgreement(), throwsStateError);
    expect(shown(), AccountAgreementState.refused);
    expect(container.read(termsAgreedProvider), isFalse);
  });

  test('past the terms already, a later try is refused for good and his '
      'file cannot be read after the mark is written: the app is closed to '
      'him', () async {
    sessions.reachable = false;
    await settings.setOwedAgreement(currentTermsVersion);
    final actions = container.read(sessionActionsProvider);
    await actions.settleOwedAgreement();
    expect(container.read(termsAgreedProvider), isTrue);

    sessions
      ..reachable = true
      ..refuseRecords = true;
    settings.failReadsAfterMark = true;
    await actions.settleOwedAgreement().catchError((Object _) {});
    expect(shown(), AccountAgreementState.refused);
    expect(container.read(termsAgreedProvider), isFalse);
  });

  test('refused for good a second time, and his file cannot be read right '
      'after the mark is written: he is told it was the second time, and is '
      'not offered a third try in this run (K72, choice A)', () async {
    await settings.markAgreementRefused(currentTermsVersion);
    final actions = container.read(sessionActionsProvider);
    await actions.settleOwedAgreement();
    expect(shown(), AccountAgreementState.refused);

    sessions.refuseRecords = true;
    // From the mark of this second refusal on.
    settings
      .._markWritten = false
      ..failReadsAfterMark = true;
    await actions.agreeToCurrentTerms().catchError((Object _) {});
    expect(shown(), AccountAgreementState.refusedAgain);

    // His file answers again: coming back does not offer a third try.
    settings.failReadsAfterMark = false;
    await actions.settleOwedAgreement().catchError((Object _) {});
    expect(shown(), AccountAgreementState.refusedAgain);
  });
}
