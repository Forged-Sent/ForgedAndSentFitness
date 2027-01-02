import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/settings/application/devotional_reminder_keeper.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/settings/presentation/settings_page.dart'
    show settingNotSavedNotice;
import 'package:forged_and_sent/src/features/settings/domain/devotional_reminder.dart';
import 'package:forged_and_sent/src/features/settings/presentation/devotional_reminder_section.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';

import '../../support/fs_test_support.dart';

final Finder _switch = find.byKey(const ValueKey<String>('fs-reminder'));
final Finder _time = find.byKey(const ValueKey<String>('fs-reminder-time'));
final Finder _notice = find.byKey(const ValueKey<String>('fs-reminder-notice'));

bool _on(WidgetTester tester) => tester.widget<Switch>(_switch).value;

/// A settings store that refuses to save the reminder.
class _RefusingSettings extends MemorySettingsRepository {
  @override
  Future<void> setDevotionalReminder(DevotionalReminder reminder) async {
    throw StateError('The test refused this save.');
  }
}

class _CountingReminderSettings extends MemorySettingsRepository {
  int writes = 0;
  @override
  Future<void> setDevotionalReminder(DevotionalReminder reminder) async {
    writes++;
    await super.setDevotionalReminder(reminder);
  }
}

class _HandoffPhone extends FakeReminders {
  Completer<void>? waitingGate;
  Completer<void>? scheduleGate;
  final entered = Completer<void>();

  @override
  Future<Map<int, DateTime?>> waiting() async {
    final snapshot = await super.waiting();
    if (waitingGate case final gate?) {
      waitingGate = null;
      entered.complete();
      await gate.future;
    }
    return snapshot;
  }

  @override
  Future<void> schedule(int id, {required DateTime atUtc, bool? exact}) async {
    if (scheduleGate case final gate?) {
      scheduleGate = null;
      entered.complete();
      await gate.future;
    }
    await super.schedule(id, atUtc: atUtc, exact: exact);
  }
}

Future<void> _flip(WidgetTester tester) async {
  await tester.ensureVisible(_switch);
  await tester.pumpAndSettle();
  await tester.tap(_switch);
  await tester.pumpAndSettle();
}

Future<DevotionalReminder> _stored(WidgetTester tester, AppHarness app) async =>
    (await tester.runAsync(
      () => app.store.settings.watchDevotionalReminder().first,
    ))!;

void main() {
  setUpAll(loadAppFonts);

  testWidgets(
    'unknown reminder read blocks retained switch and picker writes',
    (tester) async {
      await pumpApp(tester);
      final shell = tester.widget<MaterialApp>(find.byType(MaterialApp));
      await tester.pumpWidget(const SizedBox.shrink());
      final settings = _CountingReminderSettings();
      const saved = DevotionalReminder(on: true, hour: 18, minute: 30);
      await settings.setDevotionalReminder(saved);
      final phone = FakeReminders();
      final keeper = DevotionalReminderKeeper(
        reminders: phone,
        settings: settings,
        clock: TestClock(),
      );
      addTearDown(keeper.dispose);
      final stream = StreamController<DevotionalReminder>.broadcast();
      addTearDown(stream.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            devotionalReminderKeeperProvider.overrideWithValue(keeper),
            devotionalReminderProvider.overrideWith((ref) => stream.stream),
          ],
          child: MaterialApp(
            theme: shell.theme,
            home: const Scaffold(body: DevotionalReminderSection()),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(ReminderText.loading), findsOneWidget);
      expect(_switch, findsNothing);
      expect(_time, findsNothing);
      stream.add(saved);
      await tester.pumpAndSettle();
      final oldSwitch = tester.widget<Switch>(_switch).onChanged!;
      final container = ProviderScope.containerOf(tester.element(_switch));
      container.invalidate(devotionalReminderProvider);
      await tester.pump();
      expect(find.text(ReminderText.loading), findsOneWidget);
      expect(_switch, findsNothing);
      oldSwitch(false);
      expect(settings.writes, 1);
      stream.add(saved);
      await tester.pumpAndSettle();
      await tester.tap(_time);
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      stream.addError(StateError('unavailable'));
      await tester.pump();
      oldSwitch(false);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text(ReminderText.settingsUnreadable), findsOneWidget);
      expect(_switch, findsNothing);
      expect(settings.writes, 1);
      expect(await settings.devotionalReminder(), saved);
      expect(phone.scheduled, 0);
    },
  );

  testWidgets('unknown phone status is neutral and does not say refused', (
    tester,
  ) async {
    await pumpApp(tester);
    final shell = tester.widget<MaterialApp>(find.byType(MaterialApp));
    await tester.pumpWidget(const SizedBox.shrink());
    final keeper = DevotionalReminderKeeper(
      reminders: FakeReminders(),
      settings: MemorySettingsRepository(),
      clock: TestClock(),
    );
    addTearDown(keeper.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devotionalReminderKeeperProvider.overrideWithValue(keeper),
          devotionalReminderProvider.overrideWith(
            (ref) => Stream.value(const DevotionalReminder(on: true)),
          ),
          reminderTroubleProvider.overrideWith(
            (ref) => Stream.value(ReminderTrouble.statusUnknown),
          ),
        ],
        child: MaterialApp(
          theme: shell.theme,
          home: const Scaffold(body: DevotionalReminderSection()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(ReminderText.statusUnknown), findsOneWidget);
    expect(find.text(ReminderText.refused), findsNothing);
    expect(find.text(ReminderText.notAllowed), findsNothing);
  });

  for (final paused in ['idle', 'waiting', 'schedule']) {
    testWidgets('same-owner store replacement reconciles reminders ($paused)', (
      tester,
    ) async {
      final oldStore = testStore();
      final newStore = testStore();
      expect(newStore.ownerId, oldStore.ownerId);
      await oldStore.settings.setDevotionalReminder(
        const DevotionalReminder(on: true),
      );
      final phone = _HandoffPhone();
      await phone.schedule(-1, atUtc: DateTime.utc(2026, 11, 11, 6));
      final gate = Completer<void>();
      if (paused == 'waiting') phone.waitingGate = gate;
      if (paused == 'schedule') phone.scheduleGate = gate;

      await pumpApp(tester, store: oldStore, reminders: phone);
      final app = find.byType(ForgedSentApp);
      final state = tester.state(app);
      if (paused != 'idle') expect(phone.entered.isCompleted, isTrue);
      expect(phone.waitingAt, isNotEmpty);
      final scheduledBeforeSwap = phone.scheduled;

      await pumpApp(tester, store: newStore, reminders: phone);
      expect(tester.state(app), same(state));
      expect(
        ProviderScope.containerOf(tester.element(app)).read(localStoreProvider),
        same(newStore),
      );
      gate.complete();
      await tester.pumpAndSettle();

      expect(phone.waitingAt, isEmpty);
      expect(phone.live, isEmpty);
      expect(
        phone.scheduled,
        scheduledBeforeSwap + (paused == 'schedule' ? 1 : 0),
      );
      expect(phone.asks, 0);
      expect((await oldStore.settings.devotionalReminder()).on, isTrue);
      expect((await newStore.settings.devotionalReminder()).on, isFalse);
    });
  }

  testWidgets('a change that cannot be saved says so, and reopened there is '
      'no word of a phone failure', (tester) async {
    await pumpApp(tester);
    final shell = tester.widget<MaterialApp>(find.byType(MaterialApp));
    await tester.pumpWidget(const SizedBox.shrink());

    final phone = FakeReminders();
    final settings = _RefusingSettings();
    final keeper = DevotionalReminderKeeper(
      reminders: phone,
      settings: settings,
      clock: TestClock(),
    );
    addTearDown(keeper.dispose);
    Widget section() => ProviderScope(
      key: UniqueKey(),
      overrides: [
        devotionalReminderKeeperProvider.overrideWithValue(keeper),
        devotionalReminderProvider.overrideWith(
          (ref) => settings.watchDevotionalReminder(),
        ),
      ],
      child: MaterialApp(
        theme: shell.theme,
        darkTheme: shell.darkTheme,
        themeMode: shell.themeMode,
        home: const Scaffold(
          body: SingleChildScrollView(child: DevotionalReminderSection()),
        ),
      ),
    );

    await tester.pumpWidget(section());
    await tester.pumpAndSettle();
    await _flip(tester);

    expect(_on(tester), isFalse);
    expect(tester.widget<Text>(_notice).data, settingNotSavedNotice);
    expect(find.text(ReminderText.phoneFailed), findsNothing);
    expect(phone.waitingAt, isEmpty);
    expect(phone.scheduled, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(section());
    await tester.pumpAndSettle();

    expect(_on(tester), isFalse);
    expect(_notice, findsNothing);
  });

  testWidgets('a phone that can give none has no such section', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);

    expect(find.byType(DevotionalReminderSection), findsNothing);
    expect(find.text(ReminderText.title), findsNothing);
  });

  testWidgets('it is off; turned on it shows the time, and a tap on the time '
      'changes it', (tester) async {
    final phone = FakeReminders();
    final app = await pumpApp(tester, reminders: phone);
    await openSettings(tester);
    expect(_on(tester), isFalse);
    expect(_time, findsNothing);
    expect(phone.asks, 0, reason: 'opening Settings asks nothing');

    await _flip(tester);
    expect(_on(tester), isTrue);
    expect(phone.asks, 1);
    expect(find.text('AT 6:00 AM'), findsOneWidget);
    expect(find.text(ReminderText.afterRestart), findsOneWidget);

    await tester.ensureVisible(_time);
    await tester.pumpAndSettle();
    await tester.tap(_time);
    await tester.pumpAndSettle();
    await tester.tap(find.text('PM'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('AT 6:00 PM'), findsOneWidget);
    expect(
      await _stored(tester, app),
      const DevotionalReminder(on: true, hour: 18),
    );
    expect(phone.moments.first, DateTime(2026, 11, 10, 18).toUtc());

    await _flip(tester);
    expect(_on(tester), isFalse);
    expect(phone.waitingAt, isEmpty);
    expect((await _stored(tester, app)).hour, 18, reason: 'his time is kept');
  });

  testWidgets('a phone that keeps them through a restart is not told to open '
      'the app', (tester) async {
    await pumpApp(tester, reminders: FakeReminders(outlivesRestart: true));
    await openSettings(tester);
    await _flip(tester);

    expect(_on(tester), isTrue);
    expect(find.text(ReminderText.afterRestart), findsNothing);
  });

  testWidgets('if he does not allow notifications the switch stays off and '
      'the section says why, until he comes back another time', (tester) async {
    await pumpApp(tester, reminders: FakeReminders(answer: false));
    await openSettings(tester);
    await _flip(tester);

    expect(_on(tester), isFalse);
    expect(find.text(ReminderText.refused), findsOneWidget);
    expect(tester.widget<Text>(_notice).data, ReminderText.refused);

    await systemBack(tester);
    await openSettings(tester);
    expect(_notice, findsNothing);
  });

  testWidgets('a permission prompt that fails leaves it off with a neutral '
      'notice, and a retry turns it on', (tester) async {
    final phone = FakeReminders()..askFails = true;
    await pumpApp(tester, reminders: phone);
    await openSettings(tester);
    await _flip(tester);

    expect(_on(tester), isFalse);
    expect(tester.widget<Text>(_notice).data, ReminderText.statusUnknown);
    expect(find.text(ReminderText.refused), findsNothing);
    expect(phone.waitingAt, isEmpty);

    phone.askFails = false;
    await _flip(tester);

    expect(_on(tester), isTrue);
    expect(_notice, findsNothing);
    expect(phone.waitingAt, hasLength(30));
  });

  testWidgets('allowed once and turned off in the phone\'s settings since: '
      'the section says that none comes', (tester) async {
    final phone = FakeReminders();
    final app = await pumpApp(tester, reminders: phone);
    await openSettings(tester);
    await _flip(tester);
    phone.permitted = false;

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpApp(tester, store: app.store, clock: app.clock, reminders: phone);
    await openSettings(tester);

    expect(_on(tester), isTrue);
    expect(find.text(ReminderText.notAllowed), findsOneWidget);
  });

  testWidgets('a tap on the reminder opens today\'s reading, from any '
      'tab', (tester) async {
    final phone = FakeReminders();
    await pumpApp(tester, reminders: phone);
    await openTab(tester, 'Train');

    phone.tap();
    await tester.pumpAndSettle();

    expect(find.byType(DevotionalPage), findsOneWidget);
    await systemBack(tester);
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('the app away since yesterday: the tap opens the reading of '
      'the new day', (tester) async {
    final phone = FakeReminders();
    final app = await pumpApp(tester, reminders: phone);
    app.clock.time = DateTime(2026, 11, 11, 6);

    phone.tap();
    await tester.pumpAndSettle();

    final reading = find.byType(DevotionalPage);
    expect(reading, findsOneWidget);
    expect(
      find.descendant(
        of: reading,
        matching: find.textContaining('November 11'),
      ),
      findsWidgets,
    );
    expect(find.textContaining('November 10'), findsNothing);
  });

  testWidgets('a tap starts the app and his file cannot be opened: the page '
      'that says so comes first', (tester) async {
    await pumpApp(
      tester,
      reminders: FakeReminders(launched: true),
      storageFailed: true,
    );

    expect(find.text('Build status'), findsOneWidget);
    expect(find.byType(DevotionalPage), findsNothing);
  });

  testWidgets('his file cannot be opened at one start: the phone keeps the '
      'reminders it has', (tester) async {
    final phone = FakeReminders(launched: false)
      ..waitingAt[-1] = DateTime.utc(2026, 11, 11, 11);
    await pumpApp(tester, reminders: phone, storageFailed: true);

    expect(phone.waitingAt, hasLength(1));
  });

  testWidgets('the app stays open past midnight: the row is made full '
      'again', (tester) async {
    final phone = FakeReminders();
    final app = await pumpApp(tester, reminders: phone);
    await openSettings(tester);
    await _flip(tester);
    expect(phone.moments.last, DateTime(2026, 12, 10, 6).toUtc());

    app.clock.time = DateTime(2026, 11, 11, 7);
    phone.deliver(app.clock.time);
    await tester.pump(const Duration(hours: 24));
    await tester.pumpAndSettle();

    expect(phone.moments.last, DateTime(2026, 12, 11, 6).toUtc());
    expect(phone.waitingAt, hasLength(30));
  });

  testWidgets('a tap that starts the app opens the reading; a start of his '
      'own opens Today', (tester) async {
    await pumpApp(tester, reminders: FakeReminders(launched: true));
    expect(find.byType(DevotionalPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpApp(tester, reminders: FakeReminders());
    expect(find.byType(DevotionalPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
  });

  testWidgets('a tap while a journal entry is open brings him to the entry, '
      'with what he had typed', (tester) async {
    final phone = FakeReminders();
    await pumpApp(tester, reminders: phone);
    await openJournal(tester);
    await tester.tap(find.byKey(const ValueKey<String>('fs-journal-new')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('fs-entry-box')),
      'Words nobody has stored yet',
    );
    await openTab(tester, 'Train');

    phone.tap();
    await tester.pumpAndSettle();

    expect(find.text('Words nobody has stored yet'), findsOneWidget);
    expect(find.byType(DevotionalPage), findsNothing);
  });

  testWidgets('a screen reader hears one switch with its name, and the time '
      'as a button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, reminders: FakeReminders());
    await openSettings(tester);
    await _flip(tester);

    expect(
      tester.getSemantics(_switch),
      isSemantics(label: ReminderText.remindMe, isToggled: true),
    );
    expect(
      find.bySemanticsLabel(RegExp('^At 6:00 AM', caseSensitive: false)),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('at 3.12 times the text size on a small phone nothing is cut '
      'off', (tester) async {
    await pumpApp(
      tester,
      size: const Size(375, 667),
      textScale: 3.12,
      reminders: FakeReminders(),
    );
    await openSettings(tester);
    await _flip(tester);

    expect(tester.takeException(), isNull);
    expect(_on(tester), isTrue);
    // Each text of the section has all its lines, inside the section.
    final section = tester.getRect(find.byType(DevotionalReminderSection));
    final texts = find.descendant(
      of: find.byType(DevotionalReminderSection),
      matching: find.byType(RichText),
    );
    expect(texts, findsAtLeastNWidgets(5));
    for (final element in texts.evaluate()) {
      final drawn = element.renderObject! as RenderParagraph;
      expect(drawn.didExceedMaxLines, isFalse);
      final at = drawn.localToGlobal(Offset.zero) & drawn.size;
      expect(section.expandToInclude(at), section, reason: '${drawn.text}');
      expect(
        drawn.size.height,
        greaterThanOrEqualTo(drawn.getMaxIntrinsicHeight(drawn.size.width) - 1),
      );
    }
  });

  for (final (name, mode) in <(String, ThemeMode)>[
    ('dark', ThemeMode.dark),
    ('light', ThemeMode.light),
  ]) {
    testWidgets('golden: the section turned on, $name', (tester) async {
      await pumpApp(tester, themeMode: mode, reminders: FakeReminders());
      await openSettings(tester);
      await _flip(tester);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/settings_reminder_$name.png'),
      );
      // As every other image: text is drawn slightly differently on each
      // operating system, and these were drawn on Windows.
    }, skip: !Platform.isWindows);
  }
}
