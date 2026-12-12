import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every device test under `integration_test/` starts the app through one
/// of three support files, and each of those starts it in one function
/// only:
///
/// - `launchApp` in `restart_support.dart`, on the phone's clock or on a
///   test clock; `startApp` there and `startAppOn` in
///   `device_walk_support.dart` call it;
/// - `startAppOnLiftingDay` in `workout_restart_support.dart`;
/// - `startOlderAppOnLiftingDay` in `upgrade_support.dart`, which must also
///   compile in the build before workout logging.
///
/// So whatever has to happen before the app starts in every device test
/// is written once in each of the three, and no test can miss it.
///
/// This host test reads the files as text, with their comments taken out;
/// it does not run them, and it is not a Dart parser. Only `lib/main.dart`
/// starts the app (`startApp`, which `main` calls), and only `runApp`,
/// `pumpWidget` and the binding's `attachRootWidget` put a widget tree on
/// the screen; the test looks for those names, also split across lines or
/// with no call, and for any import that could bring them in.
void main() {
  // Each support file that may start the app, and the one function in it
  // that does.
  const startingFiles = <String, String>{
    'integration_test/restart_support.dart': 'launchApp',
    'integration_test/workout_restart_support.dart': 'startAppOnLiftingDay',
    'integration_test/upgrade_support.dart': 'startOlderAppOnLiftingDay',
  };

  // A name that puts a widget tree on the screen, or the app's own widget.
  final putsATreeOnScreen = RegExp(
    r'\b(runApp|pumpWidget|attachRootWidget|scheduleAttachRootWidget|'
    r'ForgedSentApp)\b',
  );

  // Every import and export, with its address.
  final importLine = RegExp(
    r'''\b(import|export)\s+(['"])(.*?)\2(\s+deferred)?(\s+as\s+(\w+))?''',
  );

  /// [source] with its comments blanked out, at the same offsets, so a
  /// position still gives the right line. Not a parser: a `//` inside a
  /// string would hide the rest of its line. No device test has one.
  String code(String source) {
    String blank(Match m) => m[0]!.replaceAll(RegExp(r'[^\n]'), ' ');
    return source
        .replaceAllMapped(RegExp(r'/\*[\s\S]*?\*/'), blank)
        .replaceAllMapped(RegExp(r'//[^\n]*'), blank);
  }

  int lineAt(String text, int offset) =>
      '\n'.allMatches(text.substring(0, offset)).length + 1;

  List<File> deviceTestFiles() =>
      Directory('integration_test')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));

  String pathOf(File file) => file.path.replaceAll(r'\', '/');

  /// The import of the app's `main.dart`, if [text] has one: the address
  /// ends in `main.dart`, whether it is a package address or a path.
  Iterable<RegExpMatch> mainImports(String text) => importLine
      .allMatches(text)
      .where((RegExpMatch m) => m[3]!.split('/').last == 'main.dart');

  test('the device tests are where this test looks for them', () {
    final paths = deviceTestFiles().map(pathOf).toList();
    expect(
      paths,
      containsAll(startingFiles.keys),
      reason: 'A support file that starts the app is missing.',
    );
    expect(paths.where((String p) => p.endsWith('_test.dart')), isNotEmpty);
  });

  test('no device test file reaches past integration_test/ for a helper', () {
    final found = <String>[];
    for (final file in deviceTestFiles()) {
      final text = code(file.readAsStringSync());
      for (final m in importLine.allMatches(text)) {
        final address = m[3]!;
        final relative = !address.contains(':');
        // A helper under test/, or anywhere else outside this folder,
        // could start the app where this test does not look.
        if (relative && address.split('/').contains('..')) {
          found.add('${pathOf(file)}:${lineAt(text, m.start)}: $address');
        }
      }
    }
    expect(
      found,
      isEmpty,
      reason:
          'These imports leave integration_test/. Keep device test helpers '
          'in integration_test/, where this test reads them.',
    );
  });

  test('only the three support files start the app', () {
    final found = <String>[];
    for (final file in deviceTestFiles()) {
      final path = pathOf(file);
      if (startingFiles.containsKey(path)) continue;
      final text = code(file.readAsStringSync());
      for (final m in mainImports(text)) {
        found.add('$path:${lineAt(text, m.start)}: imports ${m[3]}');
      }
      for (final m in putsATreeOnScreen.allMatches(text)) {
        found.add('$path:${lineAt(text, m.start)}: ${m[0]}');
      }
    }
    expect(
      found,
      isEmpty,
      reason:
          'These device test files start the app, or put a widget tree on '
          'the screen, themselves. Start it through launchApp or startApp '
          '(restart_support.dart), startAppOn (device_walk_support.dart) or '
          'startAppOnLiftingDay (workout_restart_support.dart).',
    );
  });

  test('each of the three starts the app once, in its own function', () {
    for (final MapEntry(key: path, value: function) in startingFiles.entries) {
      final text = code(File(path).readAsStringSync());

      // Where the file uses the app's own start: through the prefix it
      // imports main.dart under. Without a prefix this test could not
      // tell the app's startApp from a helper's.
      final prefixes = <String>[];
      for (final m in mainImports(text)) {
        expect(m[6], isNotNull, reason: '$path imports ${m[3]} without "as".');
        prefixes.add(m[6]!);
      }
      final starts = <RegExp>[
        for (final prefix in prefixes)
          RegExp('\\b$prefix\\s*\\.\\s*(main|startApp)\\b'),
        RegExp(
          r'\b(runApp|pumpWidget|attachRootWidget|'
          r'scheduleAttachRootWidget)\b',
        ),
      ];
      final sites = <int>[
        for (final pattern in starts)
          for (final m in pattern.allMatches(text)) m.start,
      ];
      final lines = [for (final at in sites) lineAt(text, at)];
      expect(
        sites,
        hasLength(1),
        reason: '$path starts the app on lines $lines, not once.',
      );

      // The body of [function]: from the brace after its parameters to the
      // brace that closes it.
      final declaration = RegExp(
        '\\bFuture<[^>]*>\\s+$function\\s*\\(',
      ).firstMatch(text);
      expect(declaration, isNotNull, reason: '$path has no $function.');
      final open = text.indexOf('{', text.indexOf(')', declaration!.end));
      var depth = 0;
      var close = open;
      for (var i = open; i < text.length; i++) {
        if (text[i] == '{') depth++;
        if (text[i] == '}' && --depth == 0) {
          close = i;
          break;
        }
      }
      expect(
        sites.single > open && sites.single < close,
        isTrue,
        reason:
            '$path starts the app on line ${lines.single}, outside '
            '$function (lines ${lineAt(text, open)} to '
            '${lineAt(text, close)}).',
      );
    }
  });
}
