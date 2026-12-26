import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Nutrition never appears in a group query (`AGENTS.md`) and, as FNS-011
/// proposes, nothing from Fuel leaves the phone. That no app code logs, and
/// that only the Firebase folder and `main.dart` import Firebase, is proved
/// for the whole app in `journal_privacy_test.dart`.
void main() {
  List<File> dartFilesUnder(String folder) => Directory(folder)
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();

  test('Fuel imports nothing that can send: no Firebase, network or '
      'notification code', () {
    final sends = RegExp(
      r'''(firebase|cloud_|dart:io|package:http|/alerts/|notification)''',
    );
    final files = dartFilesUnder('lib/src/features/fuel');
    expect(files.length, greaterThanOrEqualTo(7));
    for (final file in files) {
      for (final line in file.readAsLinesSync()) {
        if (!line.startsWith('import') && !line.startsWith('export')) continue;
        expect(sends.hasMatch(line), isFalse, reason: '${file.path}: $line');
      }
    }
  });

  test('the only code that may call Firebase does not mention Fuel, and '
      'main.dart does not either', () {
    for (final file in <File>[
      ...dartFilesUnder('lib/src/firebase'),
      File('lib/main.dart'),
    ]) {
      expect(
        // Inside longer names too: waterOz, goalOz, hydrateProvider,
        // doneCount (the ring's count, which Hydrate is part of).
        RegExp(
          r'(fuel|water|fasting|hydrat|goalOz|doneCount)',
          caseSensitive: false,
        ).hasMatch(file.readAsStringSync()),
        isFalse,
        reason: file.path,
      );
    }
  });

  test('outside Fuel, the store\'s Fuel is reached only where the store is '
      'made: no other feature reads it through the store', () {
    // `store.fuel`, `localStore.fuel`, `ref.read(...).fuel`: any member
    // named fuel, but for the tab's own name and icon.
    final reaches = RegExp(r'(?<!ShellDestinations|FsIcons)\.fuel\b');
    final users = <String>{
      for (final file in dartFilesUnder('lib'))
        if (!file.path.replaceAll(r'\', '/').contains('/features/fuel/') &&
            file.readAsLinesSync().any(reaches.hasMatch))
          file.path.replaceAll(r'\', '/'),
    };
    expect(users, <String>{'lib/src/app/local_store.dart'});
  });

  test('outside Fuel, only Today, Settings and the code that opens the store '
      'use it', () {
    final uses = RegExp(r'''import '[^']*/fuel/''');
    final users = <String>{
      for (final file in dartFilesUnder('lib'))
        if (uses.hasMatch(file.readAsStringSync()))
          file.path.replaceAll(r'\', '/'),
    };
    expect(users, <String>{
      'lib/src/app/fs_router.dart',
      'lib/src/app/local_store.dart',
      'lib/src/app/open_local_store_native.dart',
      'lib/src/features/settings/presentation/settings_page.dart',
      'lib/src/features/today/presentation/today_view_model.dart',
    });
  });
}
