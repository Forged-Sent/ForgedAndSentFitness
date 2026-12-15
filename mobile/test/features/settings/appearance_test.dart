import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/main.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/domain/appearance.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart';

import '../../support/fs_test_support.dart';

Finder _choice(Appearance look) =>
    find.byKey(ValueKey<String>('fs-appearance-${look.name}'));

/// A settings store that can refuse to save, and to be read.
class _Settings extends MemorySettingsRepository {
  _Settings({super.appearance});

  bool failWrites = false;
  bool failReads = false;

  @override
  Stream<Appearance> watchAppearance() => failReads
      ? Stream<Appearance>.error(StateError('The test refused this read.'))
      : super.watchAppearance();

  @override
  Future<void> setAppearance(Appearance appearance) async {
    if (failWrites) throw StateError('The test refused this save.');
    return super.setAppearance(appearance);
  }
}

LocalStore _storeWith(_Settings settings) {
  final days = TestDayRepository();
  return LocalStore(
    ownerId: 'local-test',
    days: days,
    journal: TestJournalRepository(),
    settings: settings,
    workouts: TestWorkoutRepository(days),
    close: () async {},
  );
}

/// The look on the screen now.
Brightness _look(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(SettingsPage))).brightness;

void main() {
  setUpAll(loadAppFonts);

  for (final phoneLook in Brightness.values) {
    testWidgets('on a ${phoneLook.name} phone: dark, light and the phone\'s '
        'own look, each at once and after the app is closed', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = phoneLook;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      var app = await pumpApp(tester, themeMode: ThemeMode.system);
      await openSettings(tester);
      expect(_look(tester), phoneLook);
      for (final (choice, expected) in <(Appearance, Brightness)>[
        (Appearance.dark, Brightness.dark),
        (Appearance.light, Brightness.light),
        (Appearance.phone, phoneLook),
      ]) {
        await tapVisible(tester, _choice(choice));
        expect(_look(tester), expected, reason: '$choice');
        app = await relaunchApp(tester, app, themeMode: ThemeMode.system);
        await openSettings(tester);
        expect(_look(tester), expected, reason: '$choice, opened again');
      }
    });
  }

  testWidgets('a choice that cannot be saved changes nothing and says so, '
      'until one is saved', (tester) async {
    final settings = _Settings(appearance: Appearance.dark)..failWrites = true;
    await pumpApp(
      tester,
      store: _storeWith(settings),
      themeMode: ThemeMode.system,
    );
    await openSettings(tester);
    final problem = find.byKey(
      const ValueKey<String>('fs-appearance-not-saved'),
    );
    await tapVisible(tester, _choice(Appearance.light));
    expect(problem, findsOneWidget);
    expect(_look(tester), Brightness.dark);
    settings.failWrites = false;
    await tapVisible(tester, _choice(Appearance.light));
    expect(problem, findsNothing);
    expect(_look(tester), Brightness.light);
  });

  test('the look is read before the first frame, and a store that cannot be '
      'read leaves the phone\'s', () async {
    final settings = _Settings(appearance: Appearance.light);
    expect(await startAppearance(_storeWith(settings)), Appearance.light);
    settings.failReads = true;
    expect(await startAppearance(_storeWith(settings)), Appearance.phone);
  });

  testWidgets('a screen reader hears which look is chosen and can change it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await openSettings(tester);
    await tester.ensureVisible(_choice(Appearance.light));
    expect(
      tester.getSemantics(_choice(Appearance.phone)),
      isSemantics(label: 'Follow the phone', isButton: true, isSelected: true),
    );
    await semanticsTap(tester, _choice(Appearance.light));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(_choice(Appearance.light)),
      isSemantics(label: 'Light', isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(_choice(Appearance.phone)),
      isSemantics(label: 'Follow the phone', isSelected: false),
    );
    handle.dispose();
  });

  testWidgets('at 3.12 times the text size on a 375 by 667 screen all three '
      'are in reach', (tester) async {
    await pumpApp(tester, size: const Size(375, 667), textScale: 3.12);
    await openSettings(tester);
    for (final look in Appearance.values) {
      await tapVisible(tester, _choice(look));
      expect(
        tester.getRect(_choice(look)).right,
        lessThanOrEqualTo(375),
        reason: look.name,
      );
    }
    expect(tester.takeException(), isNull);
  });

  // NOT APPROVED. Built ahead on an open record: these record what the
  // screen looks like, not what it should look like. Windows only.
  for (final (look, phoneLook) in <(Appearance, Brightness)>[
    (Appearance.dark, Brightness.light),
    (Appearance.light, Brightness.dark),
  ]) {
    testWidgets('golden: Settings, ${look.name} chosen on a '
        '${phoneLook.name} phone', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = phoneLook;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpApp(
        tester,
        store: _storeWith(_Settings(appearance: look)),
        themeMode: ThemeMode.system,
      );
      await openSettings(tester);
      await loadHeroPhoto(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/settings_${look.name}.png'),
      );
    }, skip: !Platform.isWindows);
  }
}
