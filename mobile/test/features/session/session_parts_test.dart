import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/main.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/session/application/session_actions.dart';
import 'package:forged_and_sent/src/features/session/domain/password_rules.dart';
import 'package:forged_and_sent/src/features/terms/application/terms_gate.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';

import '../../support/fs_test_support.dart';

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
      'the profile id starts with local-; any other owner is an account',
      () {
        expect(ActiveStore.isAccountOwner('local-test'), isFalse);
        expect(ActiveStore.isAccountOwner('abc123'), isTrue);
      },
    );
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

    test('a sign-in cut short before anything was noted or recorded: the '
        'record is made at the next settle, once', () async {
      final actions = container.read(sessionActionsProvider);
      await actions.settleOwedAgreement();
      expect(sessions.agreements, <(String, String)>[
        ('man1', currentTermsVersion),
      ]);
      expect(await man1.settings.recordedAgreement(), currentTermsVersion);
      await actions.settleOwedAgreement();
      expect(sessions.agreements, hasLength(1));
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
