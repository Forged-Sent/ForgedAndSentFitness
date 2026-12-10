import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every device test under `integration_test/` starts the app through one
/// of three support files, and each of those starts it in one place only:
///
/// - `launchApp` in `restart_support.dart`, on the phone's clock or on a
///   test clock; `startApp` there and `startAppOn` in
///   `device_walk_support.dart` call it;
/// - `startAppOnLiftingDay` in `workout_restart_support.dart`;
/// - `startOlderAppOnLiftingDay` in `upgrade_support.dart`, which must also
///   compile in the build before workout logging.
///
/// So whatever has to happen before the app starts in every device test
/// is written once in each of the three, and no test can miss it. This
/// host test reads the files; it does not run them.
void main() {
  const startingFiles = <String>{
    'restart_support.dart',
    'workout_restart_support.dart',
    'upgrade_support.dart',
  };

  // What gives a file the app's own start, or lets it put the app, or any
  // other widget tree, on the screen itself.
  final startsTheApp = RegExp(
    r'package:forged_and_sent/main\.dart'
    r'|\brunApp\('
    r'|\.pumpWidget\('
    r'|\bForgedSentApp\(',
  );

  // A call that starts the app.
  final startCall = RegExp(r'\bapp\.main\(|\bapp\.startApp\(|\brunApp\(');

  List<File> deviceTestFiles() =>
      Directory('integration_test')
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));

  String nameOf(File file) => file.uri.pathSegments.last;

  bool isComment(String line) => line.trimLeft().startsWith('//');

  test('only the three support files start the app', () {
    final files = deviceTestFiles();
    expect(
      files.map(nameOf),
      containsAll(startingFiles),
      reason: 'A support file that starts the app is missing.',
    );

    final elsewhere = <String>[];
    for (final file in files) {
      final name = nameOf(file);
      if (startingFiles.contains(name)) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (isComment(lines[i])) continue;
        if (startsTheApp.hasMatch(lines[i])) {
          elsewhere.add('$name:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      elsewhere,
      isEmpty,
      reason:
          'These device test files start the app themselves. Start it '
          'through launchApp or startApp (restart_support.dart), '
          'startAppOn (device_walk_support.dart) or startAppOnLiftingDay '
          '(workout_restart_support.dart).',
    );
  });

  test('each of the three starts the app in one place', () {
    for (final name in startingFiles) {
      final lines = File('integration_test/$name').readAsLinesSync();
      final calls = <String>[
        for (var i = 0; i < lines.length; i++)
          if (!isComment(lines[i]) && startCall.hasMatch(lines[i]))
            '$name:${i + 1}: ${lines[i].trim()}',
      ];
      expect(calls, hasLength(1), reason: '$name starts the app at: $calls');
    }
  });
}
