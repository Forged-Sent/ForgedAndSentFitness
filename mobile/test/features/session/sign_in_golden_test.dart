import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fs_test_support.dart';

/// Golden images of S4a slice 2's screens at 390x844, dark and light (P19's
/// table): the first-launch terms page, the sign-in screen and create
/// account. The terms text is O5's marked placeholder, so these show it.
///
/// No prototype screen is the reference: the prototype's "Before you begin"
/// gate is described in FNS-005 and not copied (no rule is taken from it),
/// and it has no sign-in screen of its own. The maintainer approves each
/// image by eye; after that the image is the baseline and any change to it
/// fails here.
///
/// Compared on Windows only, as every golden image of the app is. To redraw
/// them: `flutter test --update-goldens test/features/session/sign_in_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  final skip = !Platform.isWindows;
  Finder byKey(String key) => find.byKey(ValueKey<String>(key));

  for (final (name, themeMode) in <(String, ThemeMode)>[
    ('dark', ThemeMode.dark),
    ('light', ThemeMode.light),
  ]) {
    testWidgets('the first-launch terms page, $name', (tester) async {
      await pumpApp(tester, themeMode: themeMode, termsAgreed: false);
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/terms_page_$name.png'),
      );
    }, skip: skip);

    testWidgets('the sign-in screen, $name', (tester) async {
      await pumpApp(tester, themeMode: themeMode);
      await openSettings(tester);
      await tapVisible(tester, byKey('fs-settings-sign-in'));
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/sign_in_$name.png'),
      );
    }, skip: skip);

    testWidgets('create account, $name', (tester) async {
      await pumpApp(tester, themeMode: themeMode);
      await openSettings(tester);
      await tapVisible(tester, byKey('fs-settings-sign-in'));
      await tapVisible(tester, byKey('fs-sign-in-terms-box'));
      await tapVisible(tester, byKey('fs-sign-in-email'));
      await tapVisible(tester, byKey('fs-open-create-account'));
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/create_account_$name.png'),
      );
    }, skip: skip);
  }
}
