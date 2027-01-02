import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/design/fs_shell.dart';

import '../../support/fs_test_support.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final phone in Brightness.values) {
    testWidgets('search status icons contrast with ${phone.name} and restore '
        'the shell style on Back', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = phone;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(tester, themeMode: ThemeMode.system);

      SystemUiOverlayStyle? top() {
        final layer = tester.binding.renderViews.first.debugLayer!;
        return layer.find<SystemUiOverlayStyle>(
          Offset(tester.view.physicalSize.width / 2, 1),
        );
      }

      expect(top(), FsShell.statusBar);
      await tester.tap(heroButton(FsHeroActionKind.search));
      await tester.pumpAndSettle();
      final expected = phone == Brightness.light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light;
      expect(top()?.statusBarIconBrightness, expected.statusBarIconBrightness);
      expect(top()?.statusBarBrightness, expected.statusBarBrightness);
      await systemBack(tester);
      expect(top(), FsShell.statusBar);
    });
  }
}
