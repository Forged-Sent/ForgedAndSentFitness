import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `docs/knowledge/FLUTTER-PLATFORMS.md`: a package with native parts
/// stands behind a capability interface, and screens and view models
/// never import it.
///
/// The rest timer's alert uses `flutter_local_notifications`, and
/// `timezone` for the type of date that package takes. The morning
/// devotional and open-workout reminders use them too. The adapters and
/// the set-up they share may import them. One file may import those: the
/// one that picks them on a phone, which the web build leaves out.
void main() {
  const adapters = <String>{
    'lib/src/alerts/local_notification_devotional_reminders.dart',
    'lib/src/alerts/local_notification_open_workout_reminders.dart',
    'lib/src/alerts/local_notification_rest_alerts.dart',
    'lib/src/alerts/phone_notifications.dart',
  };
  const picker = 'lib/src/alerts/open_rest_alerts_native.dart';

  final packageImport = RegExp(
    r'''^\s*(import|export)\s+['"]package:(flutter_local_notifications|timezone)''',
    multiLine: true,
  );
  String path(File file) => file.path.replaceAll(r'\', '/');

  List<File> sources() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();

  test('only the adapters import the notification package', () {
    final all = sources();
    expect(all.map(path), containsAll(adapters));

    final importers = <String>[
      for (final file in all)
        if (packageImport.hasMatch(file.readAsStringSync())) path(file),
    ];
    expect(importers.toSet(), adapters);
  });

  test('the adapter is reached only through the file that picks it on a '
      'phone, and that file only through the conditional import', () {
    List<String> naming(String fileName) => <String>[
      for (final file in sources())
        if (file.readAsStringSync().contains("'$fileName'")) path(file),
    ];

    expect(naming('local_notification_rest_alerts.dart'), <String>[picker]);
    expect(naming('local_notification_open_workout_reminders.dart'), <String>[
      picker,
    ]);
    expect(naming('local_notification_devotional_reminders.dart'), <String>[
      picker,
    ]);
    expect(
      naming('phone_notifications.dart').toSet(),
      <String>{...adapters, picker}
        ..remove('lib/src/alerts/phone_notifications.dart'),
    );
    expect(naming('open_rest_alerts_native.dart'), <String>[
      'lib/src/alerts/open_rest_alerts.dart',
    ]);
    expect(
      File(
        'lib/src/alerts/open_rest_alerts.dart',
      ).readAsStringSync().replaceAll('\r\n', '\n'),
      contains(
        "import 'open_rest_alerts_web.dart'\n"
        "    if (dart.library.io) 'open_rest_alerts_native.dart'",
      ),
    );
    expect(
      File('lib/src/alerts/open_rest_alerts_web.dart').readAsStringSync(),
      isNot(contains('local_notification')),
    );
  });

  test('no feature, design, core or storage file knows the adapter', () {
    for (final folder in <String>[
      'lib/src/features',
      'lib/src/design',
      'lib/src/core',
      'lib/src/storage',
      'lib/src/app',
    ]) {
      final offenders = <String>[
        for (final file
            in Directory(folder)
                .listSync(recursive: true)
                .whereType<File>()
                .where((file) => file.path.endsWith('.dart')))
          if (file.readAsStringSync().contains('open_rest_alerts') ||
              file.readAsStringSync().contains('local_notification'))
            path(file),
      ];
      expect(offenders, isEmpty, reason: folder);
    }
  });

  test('the check itself would catch an import', () {
    expect(
      packageImport.hasMatch(
        "import 'package:flutter_local_notifications/"
        "flutter_local_notifications.dart';",
      ),
      isTrue,
    );
    expect(
      packageImport.hasMatch("import 'package:timezone/timezone.dart' as tz;"),
      isTrue,
    );
    expect(
      packageImport.hasMatch("import 'package:flutter/material.dart';"),
      isFalse,
    );
  });
}
