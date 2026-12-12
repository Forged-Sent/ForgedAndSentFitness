import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_checkbox_row.dart';
import 'package:forged_and_sent/src/design/fs_text_field.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';

import '../support/fs_test_support.dart';

/// The three form widgets S4a slice 2 adds to the design system: a checkbox
/// on its own, a one-line text box, and a password box.
Future<void> pumpBare(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: FsTheme.dark,
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('FsCheckboxRow: the whole row ticks and unticks, and reads as '
      'one checkbox with its words', (tester) async {
    final semantics = tester.ensureSemantics();
    var value = false;
    await pumpBare(
      tester,
      StatefulBuilder(
        builder: (context, setState) => FsCheckboxRow(
          key: const ValueKey<String>('row'),
          value: value,
          label: 'I agree',
          onChanged: (next) => setState(() => value = next),
        ),
      ),
    );

    await tester.tap(find.text('I agree'));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(
      tester.getSemantics(find.byKey(const ValueKey<String>('row'))),
      matchesSemantics(
        label: 'I agree',
        hasCheckedState: true,
        isChecked: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(value, isFalse);
    expect(
      tester.getSize(find.byKey(const ValueKey<String>('row'))).height,
      greaterThanOrEqualTo(48),
    );
    semantics.dispose();
  });

  testWidgets('FsCheckboxRow: a row that is not enabled cannot be ticked', (
    tester,
  ) async {
    var value = false;
    await pumpBare(
      tester,
      FsCheckboxRow(
        value: value,
        label: 'I agree',
        enabled: false,
        onChanged: (next) => value = next,
      ),
    );
    await tester.tap(find.text('I agree'));
    await tester.pumpAndSettle();
    expect(value, isFalse);
  });

  testWidgets('FsTextField: its name is above it and is what a screen reader '
      'says; what is wrong is under it', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpBare(
      tester,
      FsTextField(
        controller: controller,
        label: 'Email',
        errorText: 'That is not an email address.',
      ),
    );
    expect(find.text('Email'), findsOneWidget);
    expect(find.bySemanticsLabel('Email'), findsOneWidget);
    expect(find.text('That is not an email address.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'man@example.invalid');
    expect(controller.text, 'man@example.invalid');
    semantics.dispose();
  });

  testWidgets('FsPasswordField: hidden until he asks to see it, and the '
      'keyboard is asked not to learn from it', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpBare(tester, FsPasswordField(controller: controller));

    TextField field() => tester.widget<TextField>(find.byType(TextField));
    expect(field().obscureText, isTrue);
    expect(field().enableIMEPersonalizedLearning, isFalse);
    expect(field().enableSuggestions, isFalse);
    expect(field().autocorrect, isFalse);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(field().obscureText, isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pumpAndSettle();
    expect(field().obscureText, isTrue);
  });
}
