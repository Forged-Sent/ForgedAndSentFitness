import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/main.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/app/open_local_store_native.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/session/domain/password_rules.dart';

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
        File('lib/main.dart').readAsStringSync(),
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
    test('a sign-in shows his own store; the end of the session shows the '
        'profile again and closes his', () async {
      final profile = testStore();
      var closed = 0;
      final opened = <String>[];
      final container = ProviderContainer(
        overrides: [
          startupStoreProvider.overrideWithValue(profile),
          accountStoreOpenerProvider.overrideWithValue((String uid) async {
            opened.add(uid);
            final store = testStore(ownerId: uid);
            return LocalStore(
              ownerId: store.ownerId,
              days: store.days,
              journal: store.journal,
              settings: store.settings,
              workouts: store.workouts,
              close: () async => closed++,
            );
          }),
          profileStoreOpenerProvider.overrideWithValue(() async => profile),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(localStoreProvider), same(profile));
      await container.read(activeStoreProvider.notifier).showAccount('man1');
      expect(container.read(localStoreProvider).ownerId, 'man1');
      // Asked again for the same man: nothing new is opened.
      await container.read(activeStoreProvider.notifier).showAccount('man1');
      expect(opened, <String>['man1']);

      await container.read(activeStoreProvider.notifier).showProfile();
      expect(container.read(localStoreProvider), same(profile));
      expect(closed, 1);
    });

    test(
      'the profile id starts with local-; any other owner is an account',
      () {
        expect(ActiveStore.isAccountOwner('local-test'), isFalse);
        expect(ActiveStore.isAccountOwner('abc123'), isTrue);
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
      await sessions.recordAgreement('placeholder-1'),
      AgreementRecord.unreachable,
    );
  });
}
