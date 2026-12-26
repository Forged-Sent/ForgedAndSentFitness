import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forged_and_sent/src/alerts/rest_alerts.dart';
import 'package:forged_and_sent/src/app/active_store.dart';
import 'package:forged_and_sent/src/app/forged_sent_app.dart';
import 'package:forged_and_sent/src/app/local_store.dart';
import 'package:forged_and_sent/src/core/clock.dart';
import 'package:forged_and_sent/src/core/event_id.dart';
import 'package:forged_and_sent/src/core/local_date.dart';
import 'package:forged_and_sent/src/design/fs_hero_header.dart';
import 'package:forged_and_sent/src/features/devotional/data/devotional_library.dart';
import 'package:forged_and_sent/src/features/devotional/presentation/devotional_page.dart';
import 'package:forged_and_sent/src/features/journal/data/memory_journal_repository.dart';
import 'package:forged_and_sent/src/features/journal/domain/journal_entry.dart';
import 'package:forged_and_sent/src/features/session/application/session.dart';
import 'package:forged_and_sent/src/features/settings/data/settings_repository.dart';
import 'package:forged_and_sent/src/features/terms/application/terms_gate.dart';
import 'package:forged_and_sent/src/features/terms/data/phone_agreement_store.dart';
import 'package:forged_and_sent/src/features/terms/domain/terms.dart';
import 'package:forged_and_sent/src/features/today/data/memory_day_repository.dart';
import 'package:forged_and_sent/src/features/today/data/today_content.dart';
import 'package:forged_and_sent/src/features/today/domain/completion_event.dart';
import 'package:forged_and_sent/src/features/today/presentation/today_page.dart';
import 'package:forged_and_sent/src/features/workout/data/memory_workout_repository.dart';
import 'package:forged_and_sent/src/features/workout/data/workout_library.dart';
import 'package:forged_and_sent/src/features/workout/domain/workout_session.dart';
import 'package:forged_and_sent/src/features/workout/presentation/workout_page.dart';

/// The size the prototype reference screenshots were taken at.
const Size phone = Size(390, 844);

/// A Tuesday morning, the date on the review's reference screenshots.
final DateTime referenceTime = DateTime(2026, 11, 10, 7, 30);

/// A clock a test sets and moves.
class TestClock implements Clock {
  TestClock([DateTime? time]) : time = time ?? referenceTime;

  DateTime time;

  @override
  DateTime now() => time;
}

/// Loads the bundled typefaces, so text has its real width and shape.
/// Without this, tests draw every letter as a square.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

String _asset(String path) => File(path).readAsStringSync();

/// The app's bundled readings, read from the asset files themselves.
///
/// A widget test runs on a fake clock, where the asset bundle's way of
/// decoding a large file never finishes. Reading the files directly gives
/// the tests the real content; `bundled_content_test.dart` checks that the
/// bundle serves the same files.
DevotionalLibrary loadBundledLibrary() => DevotionalLibrary.fromJson(
  devotionals: _asset(DevotionalLibrary.devotionalsAsset),
  esvVerses: _asset(DevotionalLibrary.esvAsset),
);

/// The app's bundled boxes and mission lines, read the same way.
TodayContent loadBundledTodayContent() => TodayContent.fromJson(
  tasks: _asset(TodayContent.tasksAsset),
  missions: _asset(TodayContent.missionsAsset),
);

/// The app's bundled workout program, movement names and workout prayer,
/// read the same way.
WorkoutLibrary loadBundledWorkoutLibrary() => WorkoutLibrary.fromJson(
  workouts: _asset(WorkoutLibrary.workoutsAsset),
  movements: _asset(WorkoutLibrary.movementsAsset),
  prayer: _asset(WorkoutLibrary.prayerAsset),
);

/// The in-memory store standing in for the phone's database in a widget
/// test: it reports itself as durable, as the Drift store does, so the
/// screens look as they do on a phone. It can also be told to fail.
class TestDayRepository extends MemoryDayRepository {
  /// When true, every save throws, as a full or broken disk would.
  bool failWrites = false;

  /// How many events the screens have tried to save.
  int saveAttempts = 0;

  @override
  bool get durable => true;

  @override
  Future<RecordOutcome> record(CompletionEvent event) {
    saveAttempts++;
    if (failWrites) throw StateError('The test refused this save.');
    return super.record(event);
  }
}

/// The in-memory journal standing in for the phone's database in a widget
/// test: durable, as the Drift store is, and it can be told to fail.
class TestJournalRepository extends MemoryJournalRepository {
  /// When true, every save and delete throws, as a full or broken disk
  /// would. Nothing is stored.
  bool failWrites = false;

  /// How many changes the screens have tried to store.
  int attempts = 0;

  /// Every change the screens sent, in order, stored or not.
  final List<JournalChange> sent = <JournalChange>[];

  /// When true, a change is stored and then the call throws, as when the
  /// answer from the database is lost after the transaction committed.
  bool throwAfterStoring = false;

  /// When set, a change waits here before it is stored, so a test can look
  /// at the screen while a save is on its way.
  Completer<void>? gate;

  @override
  bool get durable => true;

  @override
  Future<JournalOutcome> apply(JournalChange change) async {
    attempts++;
    sent.add(change);
    if (gate != null) await gate!.future;
    if (failWrites) throw StateError('The test refused this save.');
    final outcome = await super.apply(change);
    if (throwAfterStoring) throw StateError('The answer was lost.');
    return outcome;
  }
}

/// The in-memory workout store of a widget test. Like [TestDayRepository]
/// it reports itself as durable, and it can be told to fail.
class TestWorkoutRepository extends MemoryWorkoutRepository {
  TestWorkoutRepository(super.days);

  /// When true, every change to a set or a rest timer, and every start,
  /// throws, as a full or broken disk would.
  bool failWrites = false;

  /// When true, a day's session cannot be read: the stream the screens
  /// listen to fails, and so does a single read, as they would on a broken
  /// database file.
  bool failSessionReads = false;

  /// When true, only a single read fails; the stream the screens listen to
  /// goes on.
  bool failSingleSessionReads = false;

  Completer<void>? _held;

  /// From now on a change to a set waits, as it would behind a slow disk,
  /// until [release] is called.
  void hold() => _held = Completer<void>();

  /// Lets every waiting change through.
  void release() {
    _held?.complete();
    _held = null;
  }

  @override
  bool get durable => true;

  /// When true, the next change to reach the store throws, and the ones
  /// after it are stored again.
  bool failNextWrite = false;

  void _refuse() {
    if (failWrites || failNextWrite) {
      failNextWrite = false;
      throw StateError('The test refused this save.');
    }
  }

  @override
  Stream<WorkoutSession?> watchSession(String ownerId, LocalDate day) =>
      failSessionReads
      ? Stream<WorkoutSession?>.error(StateError('The test refused this read.'))
      : super.watchSession(ownerId, day);

  @override
  Future<WorkoutSession?> readSession(String ownerId, LocalDate day) async {
    if (failSessionReads || failSingleSessionReads) {
      throw StateError('The test refused this read.');
    }
    return super.readSession(ownerId, day);
  }

  @override
  Future<WorkoutSession> startSession(NewSession session) async {
    _refuse();
    return super.startSession(session);
  }

  @override
  Future<void> setReps(String setId, int? reps) async {
    await _held?.future;
    _refuse();
    return super.setReps(setId, reps);
  }

  /// Finishing waits behind a slow disk too. It is not refused by
  /// [failWrites]: a finish fails when the day's box cannot be checked,
  /// which the day store decides.
  @override
  Future<FinishOutcome> finishSession(String sessionId, DateTime now) async {
    await _held?.future;
    return super.finishSession(sessionId, now);
  }

  @override
  Future<void> setWeight(String setId, double? weightLb) async {
    await _held?.future;
    _refuse();
    return super.setWeight(setId, weightLb);
  }

  @override
  Future<void> setTicked(String setId, {required bool ticked}) async {
    await _held?.future;
    _refuse();
    return super.setTicked(setId, ticked: ticked);
  }

  @override
  Future<bool> addSet(String exerciseId, {required String setId}) async {
    await _held?.future;
    _refuse();
    return super.addSet(exerciseId, setId: setId);
  }

  @override
  Future<bool> removeSet(String setId) async {
    await _held?.future;
    _refuse();
    return super.removeSet(setId);
  }

  /// Discarding waits behind a slow disk, and is refused by [failWrites],
  /// like a change to a set.
  @override
  Future<bool> discardSession(String sessionId) async {
    await _held?.future;
    _refuse();
    return super.discardSession(sessionId);
  }

  @override
  Future<void> setRest(
    String exerciseId, {
    required int baseSeconds,
    DateTime? endsAtUtc,
    int? pausedSeconds,
  }) async {
    _refuse();
    return super.setRest(
      exerciseId,
      baseSeconds: baseSeconds,
      endsAtUtc: endsAtUtc,
      pausedSeconds: pausedSeconds,
    );
  }
}

/// The box under the reading that journal text is typed into.
final Finder journalBox = find.descendant(
  of: find.byKey(const ValueKey<String>('fs-journal-box')),
  matching: find.byType(TextField),
);

/// "Save to my journal", under the reading.
final Finder journalSave = find.byKey(
  const ValueKey<String>('fs-journal-save'),
);

/// The line under that button: saved, failed or "write something first".
final Finder journalMessage = find.byKey(
  const ValueKey<String>('fs-journal-message'),
);

/// The box on the entry page.
final Finder entryBox = find.descendant(
  of: find.byKey(const ValueKey<String>('fs-entry-box')),
  matching: find.byType(TextField),
);

final Finder entrySave = find.byKey(const ValueKey<String>('fs-entry-save'));
final Finder entryDelete = find.byKey(
  const ValueKey<String>('fs-entry-delete'),
);
final Finder entryMessage = find.byKey(
  const ValueKey<String>('fs-entry-message'),
);

/// Types [text] into [field], scrolling it into view first.
Future<void> typeInto(WidgetTester tester, Finder field, String text) async {
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

/// Taps [target], scrolling it into view first.
Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Opens the Journal page: Today, Settings, "Open my journal".
Future<void> openJournal(WidgetTester tester) async {
  await openSettings(tester);
  await tapVisible(
    tester,
    find.byKey(const ValueKey<String>('fs-settings-journal')),
  );
}

/// Writes [text] under today's reading and taps "Save to my journal".
/// Leaves the reading open.
Future<void> writeItDown(WidgetTester tester, String text) async {
  await openDevotional(tester);
  await typeInto(tester, journalBox, text);
  await tapVisible(tester, journalSave);
}

/// A store for a widget test. Its owner is `local-test`, the signed-out
/// profile, unless the test names another, such as an account's uid.
LocalStore testStore({
  TestDayRepository? days,
  TestJournalRepository? journal,
  String ownerId = 'local-test',
}) {
  final dayStore = days ?? TestDayRepository();
  return LocalStore(
    ownerId: ownerId,
    days: dayStore,
    journal: journal ?? TestJournalRepository(),
    settings: MemorySettingsRepository(),
    workouts: TestWorkoutRepository(dayStore),
    close: () async {},
  );
}

/// The phone's rest alerts, for tests: what [RestAlerts] promises, and
/// what an Android phone does with it.
///
/// An alert is known by its number and the stored end of its rest. One
/// alert waits per number. Giving an alert that is already on the screen
/// under the same number and end makes no sound; [heard] counts the
/// sounds he would hear.
class FakeRestAlerts implements RestAlerts {
  FakeRestAlerts({
    this.supported = true,
    this.permitted = false,
    this.answer = true,
    this.exact = true,
    this.exactAnswer = true,
  });

  @override
  final bool supported;

  /// Whether the phone shows the app's alerts now.
  bool permitted;

  /// What he answers when the phone asks.
  bool answer;

  /// Whether the phone gives a waiting alert at its moment.
  bool exact;

  /// What he leaves the phone's "on time" setting at when it is opened.
  bool exactAnswer;

  /// How often the phone's prompt was shown.
  int asks = 0;

  /// How often the phone's "on time" setting was opened.
  int settingOpened = 0;

  /// When set, the prompt stays open until [Completer.complete] is called.
  Completer<void>? prompt;

  /// When true, the phone cannot be reached: every call throws.
  bool broken = false;

  /// The numbers the phone takes no new alert under: [schedule] throws
  /// and, as the interface promises, leaves what waits as it is.
  final Set<int> refuses = <int>{};

  /// When true, the phone takes no new alert at all.
  bool scheduleFails = false;

  /// What the phone does between two of the app's readings: called once,
  /// just after [waiting] was read.
  void Function()? afterWaitingRead;

  /// What the phone does after the app has read everything: called once,
  /// just before the next thing the app asks of it.
  void Function()? beforeNextCall;

  /// The alerts waiting for their moment, with that moment.
  final Map<int, DateTime> waitingAt = <int, DateTime>{};

  /// The stored end each waiting alert is for.
  final Map<int, DateTime> waitingFor = <int, DateTime>{};

  /// Whether each waiting alert was set to come on time.
  final Map<int, bool> waitingExact = <int, bool>{};

  /// The alerts shown and not cleared.
  final List<ShownRestAlert> shownAlerts = <ShownRestAlert>[];

  /// The numbers of the alerts shown and not cleared.
  Set<int> get shownIds => <int>{for (final alert in shownAlerts) alert.id};

  /// Every sound he heard, by the number of its alert.
  final List<int> heard = <int>[];

  /// Everything the app asked of the phone, in order: `schedule 7`,
  /// `show 7`, `take back 7`, `clear 7`.
  final List<String> calls = <String>[];

  /// The phone's part: the moment of [id] came and its alert was shown.
  void fire(int id) {
    expect(waitingAt.remove(id), isNotNull, reason: 'No alert $id waits.');
    waitingExact.remove(id);
    _post(id, waitingFor.remove(id)!);
  }

  /// His part: he swipes every alert off the screen.
  void swipeAway() => shownAlerts.clear();

  /// The phone's part: the app was stopped and its alarms dropped. The
  /// adapter's own list still names them, so [waiting] does too.
  void dropAlarms() {
    _dropped.addAll(waitingFor);
    waitingAt.clear();
    waitingFor.clear();
    waitingExact.clear();
  }

  final Map<int, DateTime> _dropped = <int, DateTime>{};

  void _post(int id, DateTime endsAtUtc) {
    final alert = (id: id, endsAtUtc: endsAtUtc.toUtc());
    if (shownAlerts.contains(alert)) return;
    shownAlerts.add(alert);
    heard.add(id);
  }

  void _reach() {
    if (broken) throw StateError('The test cut the phone off.');
  }

  void _act(String call) {
    _reach();
    final then = beforeNextCall;
    beforeNextCall = null;
    then?.call();
    calls.add(call);
  }

  @override
  Future<bool> allowed() async {
    _reach();
    return permitted;
  }

  @override
  Future<bool> ask() async {
    _reach();
    asks++;
    if (prompt != null) await prompt!.future;
    return permitted = answer;
  }

  @override
  Future<bool> onTime() async {
    _reach();
    return exact;
  }

  @override
  Future<bool> openOnTimeSetting() async {
    _reach();
    settingOpened++;
    return exact = exactAnswer;
  }

  @override
  Future<void> schedule(
    int id, {
    required DateTime endsAtUtc,
    required DateTime atUtc,
  }) async {
    _act('schedule $id');
    if (scheduleFails || refuses.contains(id)) {
      throw StateError('The test let the phone take no alert.');
    }
    _dropped.remove(id);
    waitingAt[id] = atUtc;
    waitingFor[id] = endsAtUtc.toUtc();
    waitingExact[id] = exact;
  }

  @override
  Future<void> show(int id, {required DateTime endsAtUtc}) async {
    _act('show $id');
    _takeBack(id);
    _post(id, endsAtUtc);
  }

  @override
  Future<void> takeBack(int id) async {
    _act('take back $id');
    _takeBack(id);
  }

  @override
  Future<void> clear(ShownRestAlert alert) async {
    _act('clear ${alert.id}');
    shownAlerts.remove(alert);
    // As on Android: the alarm waiting under the number goes with it.
    _takeBack(alert.id);
  }

  void _takeBack(int id) {
    waitingAt.remove(id);
    waitingFor.remove(id);
    waitingExact.remove(id);
    _dropped.remove(id);
  }

  @override
  Future<Map<int, DateTime?>> waiting() async {
    _reach();
    final held = <int, DateTime?>{...waitingFor, ..._dropped};
    final then = afterWaitingRead;
    afterWaitingRead = null;
    then?.call();
    return held;
  }

  @override
  Future<List<ShownRestAlert>> shown() async {
    _reach();
    return <ShownRestAlert>[...shownAlerts];
  }
}

/// An account's own store whose file marks the current terms as recorded on
/// his account, as it is after his first sign-in on this phone. A test that
/// starts the app with his session restored gives it, so the app opens
/// past the terms page. [onClose] is told when the app closes the file.
Future<LocalStore> agreedAccountStore(
  String uid, {
  void Function()? onClose,
}) async {
  final store = testStore(ownerId: uid);
  await store.settings.setRecordedAgreement(currentTermsVersion);
  if (onClose == null) return store;
  return LocalStore(
    ownerId: store.ownerId,
    days: store.days,
    journal: store.journal,
    settings: store.settings,
    workouts: store.workouts,
    close: () async {
      onClose();
      await store.close();
    },
  );
}

/// A session repository for widget tests: nobody signed in until a test
/// signs someone in, and every way in answers as the test sets it.
class FakeSessionRepository implements SessionRepository {
  FakeSessionRepository({SessionState? signedInAs})
    : _current = signedInAs ?? const SignedOut();

  SessionState _current;
  final StreamController<SessionState> _changes =
      StreamController<SessionState>.broadcast();

  /// When set, the next sign-in or account throws it, and it is cleared.
  SessionFailure? failNext;

  /// When false, the server cannot be reached for an agreement record.
  bool reachable = true;

  /// Every agreement record made on the server: uid and version.
  final List<(String, String)> agreements = <(String, String)>[];

  /// Every way in that was tried, by name.
  final List<String> attempts = <String>[];

  /// The password resets asked for.
  final List<String> resets = <String>[];

  /// The accounts made with an email address, by address: the password.
  final Map<String, String> passwords = <String, String>{};

  @override
  SessionState get current => _current;

  @override
  Stream<SessionState> get changes => _changes.stream;

  /// Signs [state] in, or out, as Firebase would on its own.
  void setCurrent(SessionState state) {
    _current = state;
    _changes.add(state);
  }

  Future<SignedIn> _in(String attempt, SignedIn state) async {
    attempts.add(attempt);
    final failure = failNext;
    if (failure != null) {
      failNext = null;
      throw failure;
    }
    setCurrent(state);
    return state;
  }

  static String uidOf(String email) =>
      'uid${email.toLowerCase().codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff)}';

  @override
  Future<SignedIn> signInWithApple() => _in(
    'apple',
    const SignedIn(uid: 'appleUid1', method: SignInMethod.apple),
  );

  @override
  Future<SignedIn> signInWithGoogle() => _in(
    'google',
    const SignedIn(uid: 'googleUid1', method: SignInMethod.google),
  );

  @override
  Future<SignedIn> signInWithEmail(String email, String password) async {
    if (failNext == null && passwords[email.trim()] != password) {
      failNext = const SessionFailure(SessionProblem.wrongCredentials);
    }
    return _in(
      'email',
      SignedIn(
        uid: uidOf(email.trim()),
        method: SignInMethod.password,
        email: email.trim(),
      ),
    );
  }

  /// The names given when an account was made, by uid.
  final Map<String, String> names = <String, String>{};

  @override
  Future<SignedIn> createAccount(
    String email,
    String password,
    String name,
  ) async {
    if (failNext == null && passwords.containsKey(email.trim())) {
      failNext = const SessionFailure(SessionProblem.emailInUse);
    }
    final state = await _in(
      'create',
      SignedIn(
        uid: uidOf(email.trim()),
        method: SignInMethod.password,
        email: email.trim(),
      ),
    );
    passwords[email.trim()] = password;
    await heldAfterCreate?.future;
    names[state.uid] = name;
    return state;
  }

  @override
  Future<void> sendPasswordReset(String email) async => resets.add(email);

  @override
  Future<AgreementRecord> recordAgreement(
    String version, {
    required String uid,
  }) async {
    recordCalls++;
    recordAsks.add((uid, version));
    await heldRecords?.future;
    final state = _current;
    if (state is! SignedIn || state.uid != uid || !reachable) {
      return AgreementRecord.unreachable;
    }
    if (refuseRecords ||
        _session <= refusedSessions ||
        refusedVersions.contains(version)) {
      return AgreementRecord.refused;
    }
    if (!agreements.contains((state.uid, version))) {
      agreements.add((state.uid, version));
    }
    return AgreementRecord.recorded;
  }

  /// How many times an agreement record was asked for, made or not.
  int recordCalls = 0;

  /// Every agreement record asked for, made or not: uid and version.
  final List<(String, String)> recordAsks = <(String, String)>[];

  /// While set, making an account waits for it after the new session is
  /// published, as the real one does for his name and the email it sends.
  Completer<void>? heldAfterCreate;

  /// When true, the server answers every agreement record with a refusal.
  bool refuseRecords = false;

  /// The versions whose record the server refuses for good.
  final Set<String> refusedVersions = <String>{};

  /// The server refuses every record asked for in this many sessions, the
  /// first ones: a session it no longer accepts stays refused, and the one
  /// after it is not.
  int refusedSessions = 0;
  int _session = 1;

  /// While set, an agreement record waits for it.
  Completer<void>? heldRecords;

  @override
  Future<void> signOut() async {
    _session++;
    setCurrent(const SignedOut());
  }
}

/// What a test holds on to after starting the app.
class AppHarness {
  AppHarness({
    required this.store,
    required this.clock,
    required this.sessions,
    required this.agreements,
    Map<String, LocalStore>? accountStores,
    this.restAlerts,
  }) : accountStores = accountStores ?? <String, LocalStore>{};

  /// The store the app started with: the signed-out profile's, unless the
  /// test started it with another.
  final LocalStore store;
  final TestClock clock;

  /// Who is signed in, and every way in.
  final FakeSessionRepository sessions;

  /// The agreement kept on the phone.
  final MemoryPhoneAgreementStore agreements;

  /// The stores of the accounts that signed in, by uid, as the app opened
  /// them.
  final Map<String, LocalStore> accountStores;

  /// The phone's rest alerts, if the test gave the app any.
  final RestAlerts? restAlerts;

  String get ownerId => store.ownerId;

  /// What the store holds for [day], read outside the test's fake clock.
  ///
  /// A widget test runs on a fake clock. Taking the first value of a
  /// stream there never finishes, so the read is done in real time.
  Future<DayRecord> savedDay(WidgetTester tester, LocalDate day) async =>
      (await tester.runAsync(() => store.days.watchDay(ownerId, day).first))!;

  /// The journal entries the store holds, newest first, read the same way.
  Future<List<JournalEntry>> savedJournal(WidgetTester tester) async =>
      (await tester.runAsync(() => store.journal.watchEntries(ownerId).first))!;

  /// The days the store holds a done box for, read the same way.
  Future<Map<LocalDate, Set<String>>> savedDoneDays(
    WidgetTester tester,
  ) async =>
      (await tester.runAsync(() => store.days.watchDoneByDay(ownerId).first))!;

  /// The workout session the store holds for [day], read the same way.
  /// Null if none was started that day.
  Future<WorkoutSession?> savedSession(WidgetTester tester, LocalDate day) =>
      tester.runAsync<WorkoutSession?>(
        () => store.workouts.watchSession(ownerId, day).first,
      );

  /// Every completion event the store holds for one box of one day.
  Future<List<CompletionEvent>> savedEvents(
    WidgetTester tester,
    LocalDate day,
    String item,
  ) async =>
      (await tester.runAsync(() => store.days.eventsFor(ownerId, day, item)))!;
}

/// Stops the app and starts it again on the same store, as the phone does
/// after it killed the app: nothing the screens held in memory survives,
/// only what the store kept, and what the phone holds of its rest alerts.
Future<AppHarness> relaunchApp(
  WidgetTester tester,
  AppHarness app, {
  ThemeMode themeMode = ThemeMode.dark,
  String? termsVersion,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  return pumpApp(
    tester,
    store: app.store,
    clock: app.clock,
    themeMode: themeMode,
    restAlerts: app.restAlerts,
    sessions: app.sessions,
    agreements: app.agreements,
    accountStores: app.accountStores,
    termsVersion: termsVersion,
  );
}

/// Starts the app on a screen of [size] and waits for it to settle.
///
/// The app gets a [testStore], a clock fixed at [referenceTime] and event
/// ids `e1`, `e2`, ... unless the test passes its own. It has no rest
/// alerts, as in the web preview, unless the test passes [restAlerts].
///
/// The terms seam: unless [termsAgreed] is false, the phone already holds
/// an agreement to the current terms, made at the clock's time, so the app
/// opens past the first-launch terms page as it does after his first
/// launch. A test of the page itself passes false. [agreements] carries
/// the phone's agreement over a relaunch. Nobody is signed in unless
/// [sessions] says so. [openAccount] opens an account's file in place of
/// [accountStores], for a test of a file that fails or hangs.
Future<AppHarness> pumpApp(
  WidgetTester tester, {
  Size size = phone,
  ThemeMode themeMode = ThemeMode.dark,
  double textScale = 1,
  String mode = 'preview',
  String? startupError,
  bool storageFailed = false,
  LocalStore? store,
  TestClock? clock,
  DevotionalLibrary? library,
  RestAlerts? restAlerts,
  bool termsAgreed = true,
  MemoryPhoneAgreementStore? agreements,
  FakeSessionRepository? sessions,
  Map<String, LocalStore>? accountStores,
  Future<LocalStore> Function(String uid)? openAccount,
  String? termsVersion,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final theClock = clock ?? TestClock();
  final harness = AppHarness(
    store: store ?? testStore(),
    clock: theClock,
    restAlerts: restAlerts,
    sessions: sessions ?? FakeSessionRepository(),
    accountStores: accountStores,
    agreements:
        agreements ??
        MemoryPhoneAgreementStore(
          termsAgreed
              ? PhoneAgreement(
                  version: currentTermsVersion,
                  agreedAt: theClock.now(),
                )
              : null,
        ),
  );
  var issued = 0;
  LocalStore? signedOutProfile;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        startupStoreProvider.overrideWithValue(harness.store),
        startupStorageFailedProvider.overrideWithValue(storageFailed),
        accountStoreOpenerProvider.overrideWithValue(
          openAccount ??
              (String uid) async => harness.accountStores.putIfAbsent(
                uid,
                () => testStore(ownerId: uid),
              ),
        ),
        // The signed-out profile's own store: the one the app started with,
        // unless that is an account's, which is never the profile's.
        profileStoreOpenerProvider.overrideWithValue(
          () async => ActiveStore.isAccountOwner(harness.store.ownerId)
              ? (signedOutProfile ??= testStore())
              : harness.store,
        ),
        sessionRepositoryProvider.overrideWithValue(harness.sessions),
        phoneAgreementStoreProvider.overrideWithValue(harness.agreements),
        startupPhoneAgreementProvider.overrideWithValue(
          harness.agreements.kept,
        ),
        if (termsVersion != null)
          termsVersionProvider.overrideWithValue(termsVersion),
        clockProvider.overrideWithValue(harness.clock),
        if (restAlerts != null)
          restAlertsProvider.overrideWithValue(restAlerts),
        eventIdProvider.overrideWithValue(() => 'e${++issued}'),
        devotionalLibraryProvider.overrideWith(
          (ref) async => library ?? loadBundledLibrary(),
        ),
        todayContentProvider.overrideWith(
          (ref) async => loadBundledTodayContent(),
        ),
        workoutLibraryProvider.overrideWith(
          (ref) async => loadBundledWorkoutLibrary(),
        ),
      ],
      child: ForgedSentApp(
        mode: mode,
        startupError: startupError,
        themeMode: themeMode,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

/// Decodes the hero photograph, which a test does not do on its own, so a
/// golden image shows it.
Future<void> loadHeroPhoto(WidgetTester tester) async {
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage(FsHeroHeader.photoAsset),
      tester.element(find.byType(MaterialApp)),
    );
  });
  await tester.pumpAndSettle();
}

/// The tab with [label] in the bottom bar.
Finder tab(String label) =>
    find.byKey(ValueKey<String>('fs-tab-${label.toLowerCase()}'));

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(tab(label));
  await tester.pumpAndSettle();
}

/// A round button in the hero header on screen.
Finder heroButton(FsHeroActionKind kind) =>
    find.byKey(ValueKey<String>('fs-hero-${kind.name}'));

/// The row of one of Today's boxes, by its id in the task list.
Finder box(String id) => find.byKey(ValueKey<String>('fs-box-$id'));

/// The Amen button at the foot of the reading, in any of its states.
final Finder amenButton = find.byKey(const ValueKey<String>('fs-amen'));

/// Opens Settings from Today's round profile button.
Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(heroButton(FsHeroActionKind.profile));
  await tester.pumpAndSettle();
}

/// Opens the developer status page: Today, Settings, Build status.
Future<void> openStatusPage(WidgetTester tester) async {
  await openSettings(tester);
  await tester.ensureVisible(find.text('BUILD STATUS'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('BUILD STATUS'));
  await tester.pumpAndSettle();
}

/// The first Monday of the default plan in most workout tests: a lifting
/// day, "Full Body A: Back Squat", at six in the evening.
final DateTime liftingEvening = DateTime(2026, 11, 9, 18);

/// The row on Train that opens today's workout.
final Finder trainTodayRow = find.byKey(
  const ValueKey<String>('fs-train-today'),
);

final Finder startWorkoutButton = find.byKey(
  const ValueKey<String>('fs-start-workout'),
);
final Finder finishWorkoutButton = find.byKey(
  const ValueKey<String>('fs-finish-workout'),
);
final Finder prayerAmenButton = find.byKey(
  const ValueKey<String>('fs-prayer-amen'),
);
final Finder prayerNotNowButton = find.byKey(
  const ValueKey<String>('fs-prayer-not-now'),
);
final Finder workoutClock = find.byKey(
  const ValueKey<String>('fs-workout-clock'),
);
final Finder lockedSummary = find.byKey(
  const ValueKey<String>('fs-workout-locked'),
);

/// The reps (or seconds) box of one set, by where its exercise and the set
/// stand on the page, both from 0.
Finder repsField(int exercise, int set) =>
    find.byKey(ValueKey<String>('fs-reps-$exercise-$set'));

/// The weight box of one set.
Finder weightField(int exercise, int set) =>
    find.byKey(ValueKey<String>('fs-weight-$exercise-$set'));

/// "Add set", under the rows of one exercise.
Finder addSetButton(int exercise) =>
    find.byKey(ValueKey<String>('fs-add-set-$exercise'));

/// "Remove", under a row he added while it is empty.
Finder removeSetButton(int exercise, int set) =>
    find.byKey(ValueKey<String>('fs-remove-set-$exercise-$set'));

/// Opens today's workout page: the Train tab, then today's row.
Future<void> openTodaysWorkout(WidgetTester tester) async {
  await openTab(tester, 'Train');
  await tester.ensureVisible(trainTodayRow);
  await tester.pumpAndSettle();
  await tester.tap(trainTodayRow);
  await tester.pumpAndSettle();
}

/// The workout page's own scroll view.
Finder get workoutScrollable => find
    .descendant(of: find.byType(WorkoutPage), matching: find.byType(Scrollable))
    .first;

/// Brings a widget of the workout page into view. The page builds only
/// what is near the screen, so this scrolls down until the widget exists.
Future<void> showOnWorkoutPage(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    // It may be above what is on screen as well as below: start at the top.
    tester.state<ScrollableState>(workoutScrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
  }
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 150, scrollable: workoutScrollable);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// Taps Start workout and answers the workout prayer with Amen.
Future<void> startWorkout(WidgetTester tester) async {
  await tester.ensureVisible(startWorkoutButton);
  await tester.pumpAndSettle();
  await tester.tap(startWorkoutButton);
  await tester.pumpAndSettle();
  // With large text the prayer is taller than the screen and Amen is
  // below the fold.
  await tester.ensureVisible(prayerAmenButton);
  await tester.pumpAndSettle();
  await tester.tap(prayerAmenButton);
  await tester.pumpAndSettle();
}

/// Types [text] into a number box of the workout page.
Future<void> typeNumber(WidgetTester tester, Finder field, String text) async {
  await showOnWorkoutPage(tester, field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

/// Today's own scroll view.
Finder get todayScrollable => find
    .descendant(of: find.byType(TodayPage), matching: find.byType(Scrollable))
    .first;

/// Brings one of Today's boxes into view. On a small screen or with large
/// text the card of boxes starts below what the list has built, so this
/// scrolls down until the box exists, then makes it fully visible.
Future<void> showBox(WidgetTester tester, String id) async {
  if (box(id).evaluate().isEmpty) {
    await tester.scrollUntilVisible(box(id), 120, scrollable: todayScrollable);
  }
  await tester.ensureVisible(box(id));
  await tester.pumpAndSettle();
}

/// Scrolls Today back to its header.
Future<void> scrollTodayToTop(WidgetTester tester) async {
  tester.state<ScrollableState>(todayScrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
}

/// Opens today's reading from the devotional box on Today.
Future<void> openDevotional(WidgetTester tester) async {
  await showBox(tester, 't_devo');
  await tester.tap(box('t_devo'));
  await tester.pumpAndSettle();
}

/// Reads the reading to its end and says Amen, which returns to Today.
Future<void> completeDevotional(WidgetTester tester) async {
  await openDevotional(tester);
  await scrollReaderToEnd(tester);
  await tester.tap(amenButton);
  await tester.pumpAndSettle();
}

/// What draws the one text inside [widget]. A `Text` with a semantics
/// label is not drawn by its own render object but by the `RichText` it
/// builds, so this looks for that.
RenderParagraph paragraphOf(WidgetTester tester, Finder widget) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: widget, matching: find.byType(RichText)),
    );

/// The words on each line of the text found by [text], from the top line
/// down, as it is drawn.
List<String> linesOf(WidgetTester tester, Finder text) {
  final paragraph = paragraphOf(tester, text);
  final plain = paragraph.text.toPlainText();
  final lines = <int, StringBuffer>{};
  for (var i = 0; i < plain.length; i++) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    // Every letter of a line has the same top.
    lines
        .putIfAbsent((boxes.first.top * 10).round(), StringBuffer.new)
        .write(plain[i]);
  }
  return <String>[for (final line in lines.values) line.toString().trim()];
}

/// The reading's scroll position.
ScrollPosition readerPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(DevotionalPage),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Scrolls the reading to its end, as a member who has read it would.
Future<void> scrollReaderToEnd(WidgetTester tester) async {
  final position = readerPosition(tester);
  position.jumpTo(position.maxScrollExtent);
  await tester.pumpAndSettle();
}

/// Sends the app to the background and brings it back, as the phone does
/// when the member leaves and returns.
Future<void> backgroundAndResume(WidgetTester tester) async {
  for (final state in <AppLifecycleState>[
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

/// Activates [widget] the way TalkBack and VoiceOver do: through its node in
/// the semantics tree, with no pointer on the screen. Fails if that node
/// offers no tap action. The test must have called `ensureSemantics` first.
Future<void> semanticsTap(WidgetTester tester, Finder widget) async {
  final node = tester.semantics.find(widget);
  tester.semantics.tap(
    find.semantics.byPredicate((SemanticsNode other) => other.id == node.id),
  );
  await tester.pumpAndSettle();
}

/// What Android's back button or gesture sends.
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}
