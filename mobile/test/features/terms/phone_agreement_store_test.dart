import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store_native.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';

/// The agreement kept on the phone, in a small file of the app's own
/// (FNS-005, "The terms before sign-in").
void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('fs-terms-');
  });
  tearDown(() async {
    if (await folder.exists()) await folder.delete(recursive: true);
  });

  final first = PhoneAgreement(
    version: 'placeholder-1',
    agreedAt: DateTime.utc(2026, 12, 9, 17, 30),
  );

  test('no file is no agreement', () async {
    expect(await FilePhoneAgreementStore(folder).read(), isNull);
  });

  test('what is saved is read back, by a new store over the same folder, as '
      'after a restart', () async {
    await FilePhoneAgreementStore(folder).save(first);
    expect(await FilePhoneAgreementStore(folder).read(), first);
  });

  test(
    'a new version replaces the old one, and no file is left beside it',
    () async {
      final store = FilePhoneAgreementStore(folder);
      await store.save(first);
      final next = PhoneAgreement(
        version: 'placeholder-2',
        agreedAt: DateTime.utc(2027, 1, 2, 8),
      );
      await store.save(next);

      expect(await FilePhoneAgreementStore(folder).read(), next);
      final names = folder
          .listSync()
          .map((entry) => entry.uri.pathSegments.last)
          .toList();
      expect(names, <String>[FilePhoneAgreementStore.fileName]);
    },
  );

  test('the file holds the version and the time, and nothing else', () async {
    await FilePhoneAgreementStore(folder).save(first);
    final text = await FilePhoneAgreementStore(folder).file.readAsString();
    expect(
      text,
      '{"version":"placeholder-1","agreedAt":"2026-12-09T17:30:00.000Z"}',
    );
  });

  test('a damaged file is no agreement: the page asks again', () async {
    final store = FilePhoneAgreementStore(folder);
    await store.file.writeAsString('{"version": 3');
    expect(await store.read(), isNull);
    await store.file.writeAsString('{"version": "", "agreedAt": "x"}');
    expect(await store.read(), isNull);
    await store.file.writeAsString('[1, 2]');
    expect(await store.read(), isNull);
  });

  test('saves asked for at once all complete, one after the other: the file '
      'holds the last one whole, and no file is left beside it', () async {
    final store = FilePhoneAgreementStore(folder);
    final versions = <PhoneAgreement>[
      for (var i = 1; i <= 8; i++)
        PhoneAgreement(
          version: 'placeholder-$i',
          agreedAt: DateTime.utc(2026, 12, 10, 1, i),
        ),
    ];
    await Future.wait(<Future<void>>[for (final v in versions) store.save(v)]);
    expect(await FilePhoneAgreementStore(folder).read(), versions.last);
    final names = folder
        .listSync()
        .map((entry) => entry.uri.pathSegments.last)
        .toList();
    expect(names, <String>[FilePhoneAgreementStore.fileName]);
  });

  test('an agreement covers its own version only', () {
    expect(first.covers('placeholder-1'), isTrue);
    expect(first.covers('placeholder-2'), isFalse);
  });

  test('the current version has the form the rules accept for the id of an '
      'agreement record', () {
    expect(
      RegExp(r'^[a-z0-9][a-z0-9._-]{0,39}$').hasMatch(currentTermsVersion),
      isTrue,
    );
  });
}
