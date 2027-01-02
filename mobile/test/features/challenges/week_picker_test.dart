import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/design/fs_button.dart';
import 'package:forged_and_sent/src/design/fs_theme.dart';
import 'package:forged_and_sent/src/features/challenges/data/challenge_guide_loader.dart';
import 'package:forged_and_sent/src/features/challenges/presentation/week_picker.dart';

const _openLabel = 'Open picker';
const _jumpLabel = 'Seasons';
const _firstSeason = 'Be Watchful, weeks 1–13';
const _lastSeason = 'Be Strong, weeks 40–52';

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is FsButton && widget.label == label,
);

Finder _week(int number) =>
    find.byKey(ValueKey<String>('fs-guide-week-$number'));

Future<void> _open(
  WidgetTester tester, {
  int current = 1,
  double scale = 1,
}) async {
  final guide = const ChallengeGuideLoader().fromJson(
    File(ChallengeGuideLoader.asset).readAsStringSync(),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: FsTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: _PickerHost(
        current: current,
        pick: (context, number) => pickGuideWeek(context, guide, number),
      ),
    ),
  );
  await _tap(tester, find.text(_openLabel));
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _jump(WidgetTester tester, String season) async {
  final launcher = _button(_jumpLabel);
  expect(launcher.hitTestable(), findsOneWidget);
  await tester.tap(launcher);
  await tester.pumpAndSettle();
  await _tap(tester, _button(season));
}

FocusNode _buttonFocus(WidgetTester tester, Finder button) => Focus.of(
  tester.element(find.descendant(of: button, matching: find.byType(Text))),
);

void main() {
  testWidgets('jumps between seasons and picks week 52', (tester) async {
    await _open(tester);
    await _jump(tester, _lastSeason);
    expect(_week(40).hitTestable(), findsOneWidget);
    expect(find.text('Current week 1'), findsOneWidget);

    await _jump(tester, _firstSeason);
    expect(_week(1).hitTestable(), findsOneWidget);

    await _jump(tester, _lastSeason);
    await _tap(tester, _week(52));
    expect(find.text('Current week 52'), findsOneWidget);
    expect(_button(_jumpLabel), findsNothing);
  });

  testWidgets('jumps and cancels without changing the current week', (
    tester,
  ) async {
    await _open(tester, current: 23);
    expect(_week(23).hitTestable(), findsOneWidget);
    await _jump(tester, _lastSeason);
    expect(tester.widget<FsButton>(_week(23)).selected, isTrue);
    await _tap(tester, _button('Cancel'));
    expect(find.text('Current week 23'), findsOneWidget);

    await _tap(tester, find.text(_openLabel));
    expect(_week(23).hitTestable(), findsOneWidget);
    expect(tester.widget<FsButton>(_week(23)).selected, isTrue);
  });

  testWidgets('season jumps fit a 320 × 568 screen at 3.12× text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _open(tester, current: 52, scale: 3.12);
    expect(_week(52).hitTestable(), findsOneWidget);
    await _jump(tester, _firstSeason);
    expect(_week(1).hitTestable(), findsOneWidget);
    await _jump(tester, _lastSeason);
    expect(_week(40).hitTestable(), findsOneWidget);
    await _tap(tester, _week(52));
    expect(find.text('Current week 52'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('labels and keyboard give direct access to a season', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await _open(tester);

      final launcher = _button(_jumpLabel);
      expect(tester.getSemantics(launcher).label, 'Jump to season');
      expect(
        tester
            .getSemantics(launcher)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );
      _buttonFocus(tester, launcher).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      for (final season in [
        _firstSeason,
        'Stand Firm, weeks 14–26',
        'Act Like Men, weeks 27–39',
        _lastSeason,
      ]) {
        expect(tester.getSemantics(_button(season)).label, season);
      }
      for (var index = 0; index < 4; index++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(
        _buttonFocus(tester, _button(_lastSeason)).hasPrimaryFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_week(40).hitTestable(), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(_buttonFocus(tester, _week(40)).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Current week 40'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('covered and closed pickers ignore stale controls', (
    tester,
  ) async {
    await _open(tester);
    final jump = _button(_jumpLabel);
    final reopenSeasons = tester.widget<FsButton>(jump).onPressed!;
    final selectWeek = tester.widget<FsButton>(_week(1)).onPressed!;
    final navigator = Navigator.of(tester.element(jump));

    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Cover')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    reopenSeasons();
    selectWeek();
    await tester.pumpAndSettle();
    expect(find.text('Cover'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(jump.hitTestable(), findsOneWidget);

    navigator.pop();
    await tester.pumpAndSettle();
    reopenSeasons();
    selectWeek();
    await tester.pumpAndSettle();
    expect(find.text('Current week 1'), findsOneWidget);
    expect(jump, findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _PickerHost extends StatefulWidget {
  const _PickerHost({required this.current, required this.pick});

  final int current;
  final Future<int?> Function(BuildContext, int) pick;

  @override
  State<_PickerHost> createState() => _PickerHostState();
}

class _PickerHostState extends State<_PickerHost> {
  late int _current = widget.current;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text('Current week $_current'),
        TextButton(
          onPressed: () async {
            final choice = await widget.pick(context, _current);
            if (mounted && choice != null) setState(() => _current = choice);
          },
          child: const Text(_openLabel),
        ),
      ],
    ),
  );
}
