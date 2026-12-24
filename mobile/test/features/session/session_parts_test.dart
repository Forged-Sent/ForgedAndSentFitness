import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/main.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/features/session/application/send_gate.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/session/application/session_actions.dart';
import 'package:forged_and_sent/src/features/session/domain/password_rules.dart';
import 'package:forged_and_sent/src/features/terms/application/terms_gate.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';

import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_view_model.dart';
import 'package:forged_and_sent/src/firebase/firebase_session_repository.dart';

import '../../support/fs_test_support.dart';
import '../workout/workout_repository_contract.dart' show newSession;

/// Settings whose agreement cannot be read.
class _UnreadableSettings extends MemorySettingsRepository {
  @override
  Future<List<String>> owedAgreements() async => throw StateError('unreadable');
}

/// Settings a test can hold, refuse and follow.
class _GatedSettings extends MemorySettingsRepository {
  bool unreadable = false;

  /// While set, a read of the recorded agreement waits for it.
  Completer<void>? holdReads;

  /// While set, a note that a record is owed waits for it.
  Completer<void>? holdNotes;

  /// What happened, in order.
  final List<String> trace = <String>[];

  @override
  Future<String?> recordedAgreement() async {
    await holdReads?.future;
    if (unreadable) throw StateError('unreadable');
    return super.recordedAgreement();
  }

  @override
  Future<void> setOwedAgreement(String version) async {
    await holdNotes?.future;
    await super.setOwedAgreement(version);
    trace.add('note written');
  }
}

LocalStore _storeWith(String uid, SettingsRepository settings) {
  final plain = testStore(ownerId: uid);
  return LocalStore(
    ownerId: uid,
    days: plain.days,
    journal: plain.journal,
    settings: settings,
    workouts: plain.workouts,
    close: plain.close,
  );
}

/// A container whose shown store is [shown], signed in as [sessions] says.
ProviderContainer _containerOn(
  LocalStore shown,
  FakeSessionRepository sessions,
) => ProviderContainer(
  overrides: [
    startupStoreProvider.overrideWithValue(shown),
    accountStoreOpenerProvider.overrideWithValue(
      (String uid) async => testStore(ownerId: uid),
    ),
    profileStoreOpenerProvider.overrideWithValue(() async => testStore()),
    sessionRepositoryProvider.overrideWithValue(sessions),
    phoneAgreementStoreProvider.overrideWithValue(MemoryPhoneAgreementStore()),
    startupPhoneAgreementProvider.overrideWithValue(
      PhoneAgreement(
        version: currentTermsVersion,
        agreedAt: DateTime(2026, 12, 9),
      ),
    ),
  ],
);

/// Signed in as man1; its record waits for the test to answer.
class _SlowRefusal extends FakeSessionRepository {
  _SlowRefusal()
    : super(
        signedInAs: const SignedIn(uid: 'man1', method: SignInMethod.apple),
      );

  final Completer<AgreementRecord> answer = Completer<AgreementRecord>();

  @override
  Future<AgreementRecord> recordAgreement(
    String version, {
    required String uid,
  }) => answer.future;
}

/// The parts of S4a slice 2 that need no screen.
void main() {
  group('a new password (the sign-in design: at least 8 characters and a '
      'common-password check)', () {
    test('fewer than 8 characters is refused', () {
      expect(newPasswordProblem('seven77'), 'Use at least 8 characters.');
      expect(newPasswordProblem('eight888'), isNull);
    });

    test('a common password is refused in any case', () {
      for (final common in <String>[
        'password',
        'PASSWORD1',
        'Qwerty123',
        '12345678',
      ]) {
        expect(isCommonPassword(common), isTrue, reason: common);
        expect(newPasswordProblem(common), isNotNull, reason: common);
      }
      expect(isCommonPassword('iron sharpens iron 27'), isFalse);
    });
  });

  group('the terms seam: an agreement on the phone before the first frame', () {
    test('a release build refuses it', () {
      expect(
        () => termsAgreedForStart(true, releaseMode: true),
        throwsStateError,
      );
      expect(termsAgreedForStart(false, releaseMode: true), isFalse);
      expect(termsAgreedForStart(true, releaseMode: false), isTrue);
    });

    test('nothing in the app asks for it: only the device tests do', () {
      final asks = RegExp(r'testTermsAgreed\s*:\s*true');
      final callers = <String>[
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              asks.hasMatch(file.readAsStringSync()))
            file.path,
      ];
      expect(callers, isEmpty);
      expect(
        // A checkout on Windows may have CRLF line endings.
        File('lib/main.dart').readAsStringSync().replaceAll('\r\n', '\n'),
        contains(
          'final agreeFirst = termsAgreedForStart(\n'
          '    testTermsAgreed,\n'
          '    releaseMode: kReleaseMode,\n'
          '  );',
        ),
      );
    });
  });

  group('his own file', () {
    late Directory folder;
    setUp(() async {
      folder = await Directory.systemTemp.createTemp('fs-account-');
    });
    tearDown(() async {
      if (await folder.exists()) await folder.delete(recursive: true);
    });

    test('is made at his first sign-in, apart from the profile\'s, and '
        'opened again later', () async {
      final store = await openAccountStoreIn(
        folder,
        'abcDEF123',
        background: false,
      );
      expect(store.ownerId, 'abcDEF123');
      await store.settings.setOwedAgreement('placeholder-1');
      await store.close();

      final again = await openAccountStoreIn(
        folder,
        'abcDEF123',
        background: false,
      );
      expect(await again.settings.owedAgreement(), 'placeholder-1');
      await again.settings.clearOwedAgreement('another');
      expect(await again.settings.owedAgreement(), 'placeholder-1');
      await again.settings.clearOwedAgreement('placeholder-1');
      expect(await again.settings.owedAgreement(), isNull);
      await again.close();
      expect(
        folder.listSync().map((entry) => entry.uri.pathSegments.last),
        contains('forged_abcDEF123.sqlite'),
      );
    });

    test('an id that is not an account\'s names no file', () async {
      for (final uid in <String>['../profile', 'local-x', 'a b', '']) {
        await expectLater(
          openAccountStoreIn(folder, uid, background: false),
          throwsArgumentError,
          reason: uid,
        );
      }
      expect(folder.listSync(), isEmpty);
    });
  });

  group('the store shown', () {
    late LocalStore profile;
    late Map<String, Completer<LocalStore>> pending;
    late List<String> opened;
    late List<String> closed;
    late ProviderContainer container;

    LocalStore closing(String uid) {
      final store = testStore(ownerId: uid);
      return LocalStore(
        ownerId: store.ownerId,
        days: store.days,
        journal: store.journal,
        settings: store.settings,
        workouts: store.workouts,
        close: () async => closed.add(uid),
      );
    }

    setUp(() {
      profile = testStore();
      pending = <String, Completer<LocalStore>>{};
      opened = <String>[];
      closed = <String>[];
      container = ProviderContainer(
        overrides: [
          startupStoreProvider.overrideWithValue(profile),
          accountStoreOpenerProvider.overrideWithValue((String uid) {
            opened.add(uid);
            return (pending[uid] = Completer<LocalStore>()).future;
          }),
          profileStoreOpenerProvider.overrideWithValue(() async => profile),
        ],
      );
    });
    tearDown(() => container.dispose());

    ActiveStore stores() => container.read(activeStoreProvider.notifier);
    // An open starts one turn of the event loop after it is asked for.
    Future<void> turn() => Future<void>.delayed(Duration.zero);
    String shown() => container.read(localStoreProvider).ownerId;
    StoreStatus status() => container.read(storeStatusProvider);

    test(
      'a sign-in shows his own store; asked again, nothing new is opened; '
      'the end of the session shows the profile again and closes his',
      () async {
        final first = stores().showAccount('man1');
        // While his file opens, nothing of anyone is shown.
        expect(shown(), isNot('local-test'));
        expect(status(), StoreStatus.opening);
        await turn();
        pending['man1']!.complete(closing('man1'));
        await first;
        expect(shown(), 'man1');
        expect(status(), StoreStatus.ready);

        await stores().showAccount('man1');
        expect(opened, <String>['man1']);

        await stores().showProfile();
        expect(container.read(localStoreProvider), same(profile));
        expect(closed, <String>['man1']);
      },
    );

    test('a session that ends while his file opens: the file is closed and '
        'never shown', () async {
      final opening = stores().showAccount('man1');
      // The open is under way before the session ends.
      await turn();
      expect(opened, <String>['man1']);
      await stores().showProfile();
      expect(container.read(localStoreProvider), same(profile));

      await turn();

      pending['man1']!.complete(closing('man1'));
      await opening;
      expect(container.read(localStoreProvider), same(profile));
      expect(closed, <String>['man1']);
    });

    test(
      'a slow open of one man\'s file never replaces the next man\'s',
      () async {
        final first = stores().showAccount('man1');
        // His open is under way before the next man signs in.
        await turn();
        final second = stores().showAccount('man2');
        await turn();
        pending['man2']!.complete(closing('man2'));
        await second;
        expect(shown(), 'man2');

        await turn();

        pending['man1']!.complete(closing('man1'));
        await first;
        expect(shown(), 'man2');
        expect(closed, <String>['man1']);
      },
    );

    test('two asks for the same man share one open', () async {
      final first = stores().showAccount('man1');
      final second = stores().showAccount('man1');
      await turn();
      pending['man1']!.complete(closing('man1'));
      await Future.wait(<Future<void>>[first, second]);
      expect(opened, <String>['man1']);
      expect(shown(), 'man1');
      expect(closed, isEmpty);
    });

    test('a file that cannot be opened: nothing of anyone is shown, the status '
        'says so, and the previous man\'s file is closed', () async {
      final first = stores().showAccount('man1');
      await turn();
      pending['man1']!.complete(closing('man1'));
      await first;

      final second = stores().showAccount('man2');
      await turn();
      pending['man2']!.completeError(StateError('corrupt'));
      await expectLater(second, throwsStateError);
      expect(status(), StoreStatus.failed);
      expect(shown(), isNot('man1'));
      expect(shown(), isNot('local-test'));
      expect(closed, <String>['man1']);
    });

    test(
      'A, then B, then A again while both open: his file is opened once, '
      'shown once, B\'s is closed, and the handle shown stays open',
      () async {
        // Each open is under way before the session moves again.
        final a1 = stores().showAccount('man1');
        await turn();
        final b = stores().showAccount('man2');
        await turn();
        final a2 = stores().showAccount('man1');
        await turn();
        expect(opened, <String>['man1', 'man2']);
        pending['man1']!.complete(closing('man1'));
        pending['man2']!.complete(closing('man2'));
        await Future.wait(<Future<void>>[a1, b, a2]);
        expect(shown(), 'man1');
        expect(status(), StoreStatus.ready);
        expect(closed, <String>['man2']);
      },
    );

    test('A, then B, then A again before any open has started: B, whom '
        'nobody wants by then, has no file opened at all', () async {
      final a1 = stores().showAccount('man1');
      final b = stores().showAccount('man2');
      final a2 = stores().showAccount('man1');
      await turn();
      expect(opened, <String>['man1']);
      pending['man1']!.complete(closing('man1'));
      await Future.wait(<Future<void>>[a1, b, a2]);
      expect(shown(), 'man1');
      expect(status(), StoreStatus.ready);
      expect(closed, isEmpty);
    });

    test('A, then B, then A again while A\'s discarded handle is still '
        'closing: A is opened again once that close ends and is shown, never '
        'left on "Opening" (H1)', () async {
      final closeA = Completer<void>();
      LocalStore slowClosing(String uid) {
        final store = testStore(ownerId: uid);
        return LocalStore(
          ownerId: store.ownerId,
          days: store.days,
          journal: store.journal,
          settings: store.settings,
          workouts: store.workouts,
          close: () async {
            await closeA.future;
            closed.add(uid);
          },
        );
      }

      final a1 = stores().showAccount('man1');
      await turn();
      final firstA = pending['man1']!;
      final b = stores().showAccount('man2');
      // A's open finishes after the session moved to B: it is discarded,
      // and its close is held up.
      firstA.complete(slowClosing('man1'));
      await turn();
      // Back to A while that close still runs.
      final a2 = stores().showAccount('man1');
      await turn();
      pending['man2']!.complete(closing('man2'));
      await b;
      expect(status(), StoreStatus.opening);

      closeA.complete();
      await a1;
      await turn();
      await turn();
      // A's file is opened again after the discarded handle closed.
      expect(opened, <String>['man1', 'man2', 'man1']);
      expect(identical(pending['man1'], firstA), isFalse);
      pending['man1']!.complete(closing('man1'));
      await a2;
      expect(shown(), 'man1');
      expect(status(), StoreStatus.ready);
      // B's, discarded at once; then A's old handle, once its close ended.
      expect(closed, <String>['man2', 'man1']);
    });

    test('a profile that cannot be opened: the status says failed, so the '
        'app offers Try again, and Try again shows it', () async {
      var profileFails = true;
      final c = ProviderContainer(
        overrides: [
          startupStoreProvider.overrideWithValue(closing('man1')),
          accountStoreOpenerProvider.overrideWithValue(
            (String uid) async => closing(uid),
          ),
          profileStoreOpenerProvider.overrideWithValue(() async {
            if (profileFails) throw StateError('disk');
            return profile;
          }),
        ],
      );
      addTearDown(c.dispose);
      final s = c.read(activeStoreProvider.notifier);
      await expectLater(s.showProfile(), throwsStateError);
      expect(c.read(storeStatusProvider), StoreStatus.failed);
      expect(c.read(localStoreProvider).ownerId, isNot('man1'));

      profileFails = false;
      await s.showProfile();
      expect(c.read(storeStatusProvider), StoreStatus.ready);
      expect(c.read(localStoreProvider), same(profile));
    });

    test('a file taken away is closed only once the work that holds it is '
        'done, and opened again only after that', () async {
      final first = stores().showAccount('man1');
      await turn();
      final man1 = closing('man1');
      pending['man1']!.complete(man1);
      await first;

      final release = Completer<void>();
      final work = stores().hold(man1, () async {
        await release.future;
        // Still open, though no longer shown.
        expect(closed, isEmpty);
        expect(stores().isShownAndReady(man1), isFalse);
      });
      await stores().showProfile();
      expect(container.read(localStoreProvider), same(profile));
      expect(closed, isEmpty);

      // He signs in again while the work still holds his old handle.
      final again = stores().showAccount('man1');
      await turn();
      expect(opened, <String>['man1']);

      release.complete();
      await work;
      await turn();
      expect(closed, <String>['man1']);
      await turn();
      expect(opened, <String>['man1', 'man1']);
      pending['man1']!.complete(closing('man1'));
      await again;
      expect(shown(), 'man1');
    });

    test('the profile id starts with local-, the store that keeps nothing is '
        'preview; any other owner is an account', () {
      expect(ActiveStore.isAccountOwner('local-test'), isFalse);
      expect(ActiveStore.isAccountOwner('abc123'), isTrue);
      // The store that stands in when no file opened (the Mac's finding of
      // 2026-12-10): never taken for an account, so its file is never
      // opened a second time.
      expect(
        ActiveStore.isAccountOwner(LocalStore.inMemory().ownerId),
        isFalse,
      );
    });

    test('two asks for the profile at once open its file once', () async {
      var opens = 0;
      final gate = Completer<LocalStore>();
      final c = ProviderContainer(
        overrides: [
          startupStoreProvider.overrideWithValue(closing('man1')),
          accountStoreOpenerProvider.overrideWithValue(
            (String uid) async => closing(uid),
          ),
          profileStoreOpenerProvider.overrideWithValue(() {
            opens++;
            return gate.future;
          }),
        ],
      );
      addTearDown(c.dispose);
      final s = c.read(activeStoreProvider.notifier);
      final first = s.showProfile();
      final second = s.showProfile();
      await turn();
      gate.complete(profile);
      await Future.wait(<Future<void>>[first, second]);
      expect(opens, 1);
      expect(c.read(localStoreProvider), same(profile));
    });

    test('a workout change made before his session ended is stored in his '
        'own file: the file is closed only after it', () async {
      final first = stores().showAccount('man1');
      await turn();
      final man1 = closing('man1');
      pending['man1']!.complete(man1);
      await first;

      final writes = container.read(workoutWritesProvider);
      final release = Completer<void>();
      const day = LocalDate(2026, 12, 10);
      // A real change to his workouts, as a screen queues it: the store it
      // goes to is the one shown when it was made.
      final his = container.read(localStoreProvider);
      expect(his, same(man1));
      final change = writes.add(day, () async {
        await release.future;
        await his.workouts.startSession(
          newSession('held', DateTime(2026, 12, 10, 18), owner: 'man1'),
        );
      });
      await stores().showProfile();
      expect(closed, isEmpty);
      expect(await man1.workouts.readSession('man1', day), isNull);

      release.complete();
      expect(await change, isTrue);
      // In his own file, and not in the one shown after him.
      expect((await man1.workouts.readSession('man1', day))?.id, 'held');
      final after = container.read(localStoreProvider);
      expect(after, same(profile));
      expect(await after.workouts.readSession('man1', day), isNull);
      expect(await after.workouts.readSession(after.ownerId, day), isNull);
      await turn();
      expect(closed, <String>['man1']);
    });
  });

  group('the agreement and the session', () {
    late FakeSessionRepository sessions;
    late ProviderContainer container;
    late LocalStore man1;

    setUp(() async {
      sessions = FakeSessionRepository(
        signedInAs: const SignedIn(uid: 'man1', method: SignInMethod.apple),
      );
      man1 = testStore(ownerId: 'man1');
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

    test('a file with neither a note nor a mark (a new file, or a sign-in '
        'cut short): the phone\'s agreement, which may be another man\'s, is '
        'not recorded for him; the terms page asks him', () async {
      final actions = container.read(sessionActionsProvider);
      await actions.settleOwedAgreement();
      expect(sessions.agreements, isEmpty);
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.needed,
      );
      expect(container.read(termsAgreedProvider), isFalse);

      // Once his file marks the version as recorded, the app goes on.
      await man1.settings.setRecordedAgreement(currentTermsVersion);
      await actions.settleOwedAgreement();
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.agreed,
      );
      expect(container.read(termsAgreedProvider), isTrue);
      expect(sessions.agreements, isEmpty);
    });

    test('an owed record of the current version the server refuses for '
        'good: a mark that his account must agree again takes the note\'s '
        'place, and the terms page asks again, saying why', () async {
      await man1.settings.setOwedAgreement(currentTermsVersion);
      sessions.refuseRecords = true;
      await container.read(sessionActionsProvider).settleOwedAgreement();
      expect(await man1.settings.owedAgreement(), isNull);
      expect(await man1.settings.mustAgreeAgain(), isTrue);
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.refused,
      );
      expect(container.read(termsAgreedProvider), isFalse);
    });

    test('an owed record of an older version refused for good leaves the '
        'same mark', () async {
      await man1.settings.setOwedAgreement('placeholder-0');
      await man1.settings.setRecordedAgreement(currentTermsVersion);
      sessions.refuseRecords = true;
      await container.read(sessionActionsProvider).settleOwedAgreement();
      expect(await man1.settings.owedAgreement(), isNull);
      expect(await man1.settings.mustAgreeAgain(), isTrue);
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.refused,
      );
    });

    test('a start with the mark asks him though the phone\'s agreement and '
        'his file\'s are current, and asks the server nothing until he '
        'agrees (K78)', () async {
      await man1.settings.setRecordedAgreement(currentTermsVersion);
      await man1.settings.markAgreementRefused(currentTermsVersion);
      final actions = container.read(sessionActionsProvider);
      await actions.settleOwedAgreement();
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.refused,
      );
      expect(container.read(termsAgreedProvider), isFalse);
      expect(sessions.recordCalls, 0);

      // He agrees, and the server takes it: the mark is gone.
      await actions.agreeToCurrentTerms();
      expect(await man1.settings.mustAgreeAgain(), isFalse);
      expect(container.read(termsAgreedProvider), isTrue);
    });

    test('he agrees again with the server out of reach: the mark stays '
        'beside the note until the record is made', () async {
      await man1.settings.markAgreementRefused(currentTermsVersion);
      sessions.reachable = false;
      final actions = container.read(sessionActionsProvider);
      await actions.agreeToCurrentTerms();
      expect(await man1.settings.mustAgreeAgain(), isTrue);
      expect(await man1.settings.owedAgreement(), currentTermsVersion);
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.owed,
      );

      sessions.reachable = true;
      await actions.settleOwedAgreement();
      expect(await man1.settings.mustAgreeAgain(), isFalse);
      expect(await man1.settings.owedAgreement(), isNull);
    });

    test('refused for good again: the mark stays, and coming back to the app '
        'does not offer to agree a third time (K72, choice A)', () async {
      await man1.settings.markAgreementRefused(currentTermsVersion);
      sessions.refuseRecords = true;
      final actions = container.read(sessionActionsProvider);
      await expectLater(
        actions.agreeToCurrentTerms(),
        throwsA(isA<SessionFailure>()),
      );
      expect(await man1.settings.mustAgreeAgain(), isTrue);
      expect(await man1.settings.owedAgreement(), isNull);
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.refusedAgain,
      );
      await actions.settleOwedAgreement();
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.refusedAgain,
      );
    });

    test('coming back to the app while his agreement is on its way: one '
        'refusal is told as one, and he may agree again', () async {
      sessions
        ..refuseRecords = true
        ..heldRecords = Completer<void>();
      final actions = container.read(sessionActionsProvider);
      final agreeing = expectLater(
        actions.agreeToCurrentTerms(),
        throwsA(isA<SessionFailure>()),
      );
      await pumpEventQueue();
      final settling = actions.settleOwedAgreement();
      await pumpEventQueue();
      sessions.heldRecords!.complete();
      await agreeing;
      await settling;
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.refused,
      );
      expect(sessions.recordCalls, 1);
    });

    group('the send gate', () {
      late SendGate gate;
      late List<String> sent;
      Future<bool> send(String name, {LocalStore? store}) =>
          gate.admit(store ?? man1, () => sent.add(name));

      setUp(() {
        gate = container.read(sendGateProvider);
        sent = <String>[];
      });

      test('is open once his account\'s agreement is on record', () async {
        await man1.settings.markAgreementRecorded(currentTermsVersion);
        expect(await send('a'), isTrue);
        expect(sent, <String>['a']);
      });

      test('is closed while his file shows no recorded agreement, while one '
          'is owed, and while he must agree again (K73, choice A)', () async {
        expect(await send('no agreement'), isFalse);
        await man1.settings.markAgreementRecorded(currentTermsVersion);
        await man1.settings.setOwedAgreement(currentTermsVersion);
        expect(await send('owed'), isFalse);
        await man1.settings.markAgreementRefused(currentTermsVersion);
        expect(await send('must agree again'), isFalse);
        await man1.settings.markAgreementRecorded(currentTermsVersion);
        expect(await send('agreed again'), isTrue);
        expect(sent, <String>['agreed again']);
      });

      test('is closed while only an older version is on record: he has not '
          'agreed to this one yet', () async {
        await man1.settings.markAgreementRecorded('placeholder-0');
        expect(await send('older'), isFalse);
        expect(sent, isEmpty);
      });

      test('is closed for the file the app shows when it cannot be read, '
          'whatever it holds', () async {
        final settings = _GatedSettings();
        await settings.setRecordedAgreement(currentTermsVersion);
        final shown = _storeWith('man1', settings);
        final c = _containerOn(shown, sessions);
        addTearDown(c.dispose);
        expect(c.read(localStoreProvider), same(shown));
        final g = c.read(sendGateProvider);
        // Readable, it is open: the store is the one shown, and his.
        expect(await g.admit(shown, () => sent.add('readable')), isTrue);
        settings.unreadable = true;
        expect(await g.admit(shown, () => sent.add('unreadable')), isFalse);
        expect(sent, <String>['readable']);
      });

      test('is closed for the file the app shows once another man is the one '
          'signed in, though the handle is the same and its agreement is on '
          'record', () async {
        await man1.settings.markAgreementRecorded(currentTermsVersion);
        expect(await send('his'), isTrue);
        sessions.setCurrent(
          const SignedIn(uid: 'man2', method: SignInMethod.google),
        );
        // The same handle, still the one shown: only the session moved.
        expect(container.read(localStoreProvider), same(man1));
        expect(await send('after the session moved'), isFalse);
        expect(sent, <String>['his']);
      });

      test(
        'a note asked for after the worker looked, before its send is '
        'admitted, is written first and stops that send (K71, K90)',
        () async {
          final settings = _GatedSettings();
          await settings.markAgreementRecorded(currentTermsVersion);
          final shown = _storeWith('man1', settings);
          final c = _containerOn(shown, sessions);
          addTearDown(c.dispose);
          final g = c.read(sendGateProvider);
          // The worker's own look: open.
          expect(await g.admit(shown, () => sent.add('looked')), isTrue);
          // The note is on its way to the file, and held there.
          settings.holdNotes = Completer<void>();
          final noting = g.close(shown, () {
            settings.trace.add('note asked');
            return settings.setOwedAgreement(currentTermsVersion);
          });
          // The send is asked for while the note is still being written.
          final admitted = g.admit(
            shown,
            () => settings.trace.add('handed off'),
          );
          await pumpEventQueue();
          expect(settings.trace, <String>['note asked']);
          settings.holdNotes!.complete();
          await noting;
          expect(await admitted, isFalse);
          expect(settings.trace, <String>['note asked', 'note written']);
        },
      );

      test(
        'a note asked for while a send is being let through waits until '
        'that send is handed over, and stops every later one (K71, K90)',
        () async {
          final settings = _GatedSettings();
          await settings.markAgreementRecorded(currentTermsVersion);
          final shown = _storeWith('man1', settings);
          final c = _containerOn(shown, sessions);
          addTearDown(c.dispose);
          final g = c.read(sendGateProvider);
          // The gate's own read of his file is held: the send is between its
          // look and its hand-off.
          settings.holdReads = Completer<void>();
          final admitted = g.admit(
            shown,
            () => settings.trace.add('handed off'),
          );
          await pumpEventQueue();
          final noting = g.close(shown, () {
            settings.trace.add('note asked');
            return settings.setOwedAgreement(currentTermsVersion);
          });
          await pumpEventQueue();
          expect(settings.trace, isEmpty);
          settings.holdReads!.complete();
          settings.holdReads = null;
          expect(await admitted, isTrue);
          await noting;
          expect(settings.trace, <String>[
            'handed off',
            'note asked',
            'note written',
          ]);
          expect(
            await g.admit(shown, () => settings.trace.add('later')),
            isFalse,
          );
          expect(settings.trace, hasLength(3));
        },
      );

      test('a send the server never answers holds up no note, and the note '
          'stops every later send (K71, K90)', () async {
        await man1.settings.markAgreementRecorded(currentTermsVersion);
        final answer = Completer<void>();
        expect(
          await gate.admit(man1, () {
            sent.add('admitted');
            unawaited(answer.future);
          }),
          isTrue,
        );
        sessions.reachable = false;
        await container.read(sessionActionsProvider).agreeToCurrentTerms();
        expect(await man1.settings.owedAgreement(), currentTermsVersion);
        expect(await send('later'), isFalse);
        expect(sent, <String>['admitted']);
      });

      test('is closed for an old handle on his file, which the app no longer '
          'shows', () async {
        await man1.settings.markAgreementRecorded(currentTermsVersion);
        final old = testStore(ownerId: 'man1');
        await old.settings.markAgreementRecorded(currentTermsVersion);
        expect(await send('old handle', store: old), isFalse);
        expect(await send('shown'), isTrue);
        expect(sent, <String>['shown']);
      });

      test(
        'a hand-off that fails says so and leaves the gate working',
        () async {
          await man1.settings.markAgreementRecorded(currentTermsVersion);
          await expectLater(
            gate.admit(man1, () => throw StateError('not handed off')),
            throwsStateError,
          );
          expect(await send('next'), isTrue);
        },
      );
    });

    test('an owed record the server cannot be reached for: he goes on, and '
        'the note stays', () async {
      await man1.settings.setOwedAgreement(currentTermsVersion);
      sessions.reachable = false;
      await container.read(sessionActionsProvider).settleOwedAgreement();
      expect(await man1.settings.owedAgreement(), currentTermsVersion);
      expect(container.read(termsAgreedProvider), isTrue);
    });

    test('settles asked for at once send one record', () async {
      await man1.settings.setOwedAgreement(currentTermsVersion);
      final actions = container.read(sessionActionsProvider);
      await Future.wait(<Future<void>>[
        actions.settleOwedAgreement(),
        actions.settleOwedAgreement(),
      ]);
      expect(sessions.recordCalls, 1);
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.agreed,
      );
    });

    test('a late record of an older version never takes the place of the '
        'current version\'s mark', () async {
      await man1.settings.setRecordedAgreement(currentTermsVersion);
      await man1.settings.setOwedAgreement('placeholder-0');
      await container.read(sessionActionsProvider).settleOwedAgreement();
      expect(await man1.settings.recordedAgreement(), currentTermsVersion);
      expect(await man1.settings.owedAgreement(), isNull);
      expect(container.read(termsAgreedProvider), isTrue);
    });

    test('a note owed, the server unreachable: the state says owed, so '
        'Settings does not say it is recorded', () async {
      await man1.settings.setOwedAgreement(currentTermsVersion);
      sessions.reachable = false;
      await container.read(sessionActionsProvider).settleOwedAgreement();
      expect(
        container.read(accountAgreementProvider).state,
        AccountAgreementState.owed,
      );
    });

    test('a file that cannot be read: nothing of his is known to be agreed, '
        'and the state says so for the app to offer Try again', () async {
      final broken = LocalStore(
        ownerId: 'man1',
        days: man1.days,
        journal: man1.journal,
        settings: _UnreadableSettings(),
        workouts: man1.workouts,
        close: () async {},
      );
      final c = ProviderContainer(
        overrides: [
          startupStoreProvider.overrideWithValue(broken),
          sessionRepositoryProvider.overrideWithValue(sessions),
          phoneAgreementStoreProvider.overrideWithValue(
            MemoryPhoneAgreementStore(),
          ),
          startupPhoneAgreementProvider.overrideWithValue(null),
        ],
      );
      addTearDown(c.dispose);
      await expectLater(
        c.read(sessionActionsProvider).settleOwedAgreement(),
        throwsStateError,
      );
      final state = c.read(accountAgreementProvider);
      expect(state.state, AccountAgreementState.unreadable);
      expect(state.settledFor('man1'), isFalse);
    });

    test('a refusal that comes after a slow write is still a refusal: the '
        'app adds no wait of its own', () async {
      final slow = _SlowRefusal();
      final c = ProviderContainer(
        overrides: [
          startupStoreProvider.overrideWithValue(man1),
          sessionRepositoryProvider.overrideWithValue(slow),
          phoneAgreementStoreProvider.overrideWithValue(
            MemoryPhoneAgreementStore(),
          ),
          startupPhoneAgreementProvider.overrideWithValue(null),
        ],
      );
      addTearDown(c.dispose);
      final agreeing = c.read(sessionActionsProvider).agreeToCurrentTerms();
      // Far longer than any wait the app once added; the adapter's own
      // answer decides.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      slow.answer.complete(AgreementRecord.refused);
      await expectLater(
        agreeing,
        throwsA(
          isA<SessionFailure>().having(
            (f) => f.problem,
            'problem',
            SessionProblem.refused,
          ),
        ),
      );
      expect(c.read(phoneAgreementProvider), isNull);
    });

    test(
      'a sign-in whose session moved on while it finished opens nothing',
      () async {
        container.read(signInAssentProvider.notifier).set(true);
        final actions = container.read(sessionActionsProvider);
        await expectLater(
          actions.signIn((s) async {
            final signedIn = await s.signInWithGoogle();
            // Firebase ends that session before the app goes on.
            sessions.setCurrent(const SignedOut());
            return signedIn;
          }),
          throwsA(isA<SessionFailure>()),
        );
        expect(container.read(localStoreProvider).ownerId, 'man1');
        expect(sessions.agreements, isEmpty);
      },
    );

    test('the session stream misses no change made while it starts', () async {
      final events = <SessionState>[];
      final sub = container.listen<AsyncValue<SessionState>>(
        sessionStateProvider,
        (_, next) {
          if (next.hasValue) events.add(next.value!);
        },
        fireImmediately: true,
      );
      // A change at once, before any event could have been delivered.
      sessions.setCurrent(const SignedOut());
      await Future<void>.delayed(Duration.zero);
      expect(events.last, const SignedOut());
      expect(container.read(currentSessionProvider), const SignedOut());
      sub.close();
    });

    test(
      'an owed record is never made for another account than the file\'s',
      () async {
        await man1.settings.setOwedAgreement('placeholder-2');
        // The session is now another man's, while man1's file is still shown.
        sessions.setCurrent(
          const SignedIn(uid: 'man2', method: SignInMethod.google),
        );
        await container.read(sessionActionsProvider).settleOwedAgreement();
        expect(sessions.agreements, isEmpty);
        expect(await man1.settings.owedAgreement(), 'placeholder-2');
      },
    );

    test('a retry that fails leaves the note as it is; one that succeeds '
        'takes away only the version it made', () async {
      await man1.settings.setOwedAgreement('placeholder-2');
      sessions.reachable = false;
      await container.read(sessionActionsProvider).settleOwedAgreement();
      expect(await man1.settings.owedAgreement(), 'placeholder-2');

      sessions.reachable = true;
      await container.read(sessionActionsProvider).settleOwedAgreement();
      expect(await man1.settings.owedAgreement(), isNull);
      expect(sessions.agreements, <(String, String)>[
        ('man1', 'placeholder-2'),
      ]);
    });

    test(
      'a sign-in needs the box ticked, and one sign-in runs at a time',
      () async {
        final actions = container.read(sessionActionsProvider);
        await expectLater(
          actions.signIn((s) => s.signInWithApple()),
          throwsA(
            isA<SessionFailure>().having(
              (f) => f.problem,
              'problem',
              SessionProblem.termsNotAgreed,
            ),
          ),
        );
        container.read(signInAssentProvider.notifier).set(true);
        final gate = Completer<void>();
        final first = actions.signIn((s) async {
          await gate.future;
          return s.signInWithGoogle();
        });
        await expectLater(
          actions.signIn((s) => s.signInWithApple()),
          throwsA(
            isA<SessionFailure>().having(
              (f) => f.problem,
              'problem',
              SessionProblem.alreadyUnderWay,
            ),
          ),
        );
        gate.complete();
        await first;
        expect(container.read(signInAssentProvider), isFalse);
      },
    );
  });

  test('the emulator\'s test person is the same at every tap, so signing in '
      'again opens the same account and the same file', () async {
    const tokens = EmulatorIdentityTokens();
    expect(await tokens.apple(), await tokens.apple());
    expect(await tokens.google(), await tokens.google());
    expect(await tokens.apple(), isNot(await tokens.google()));
    expect(
      await const EmulatorIdentityTokens(person: 'second').apple(),
      isNot(await tokens.apple()),
    );
  });

  test('the preview build cannot sign in, and says so', () async {
    const sessions = PreviewSessionRepository();
    expect(sessions.current, const SignedOut());
    await expectLater(
      sessions.signInWithApple(),
      throwsA(
        isA<SessionFailure>().having(
          (failure) => failure.problem,
          'problem',
          SessionProblem.notAvailable,
        ),
      ),
    );
    expect(
      await sessions.recordAgreement('placeholder-1', uid: 'man1'),
      AgreementRecord.unreachable,
    );
  });
}
