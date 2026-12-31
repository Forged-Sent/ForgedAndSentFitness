import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_label_caps.dart';
import '../../../design/fs_page_bar.dart';
import '../../../design/fs_ruled.dart';
import '../../../design/fs_section_head.dart';
import '../../../design/fs_text_area.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/completion_event.dart';
import '../domain/creed.dart';
import 'today_view_model.dart';

/// What the page of the My Mission box says.
abstract final class CreedText {
  static const String title = 'My Mission';

  /// The prototype's line under the sentence.
  static const String say = 'Say it out loud. Then go live it.';
  static const String complete = 'Mark complete';
  static const String notDone = 'Mark not done';
  static const String done = 'Done today.';
  static const String change = 'Change my sentence';

  static const String write =
      'Write your creed: one sentence to live by. You will read it here '
      'every day.';
  static const String private =
      'Private. The app keeps it on this phone. It sends it to no server and '
      'shows it to no one else.';
  static const String hint = 'One sentence.';
  static const String save = 'Save';
  static const String saving = 'Saving…';
  static const String cancel = 'Cancel';
  static const String empty = 'Write something first.';

  static const String failed = 'That did not save. Try again.';
  static const String notKept = 'Nothing you write or check here is saved.';
  static const String loading = 'Loading…';
  static const String unreadable = 'Your creed could not be read.';
  static const String dayUnreadable = 'Today could not be loaded.';
}

/// His creed, straight from the store: null until he has written one.
///
/// Riverpod's automatic retry is off, so a failure shows at once.
final _creedProvider = StreamProvider.autoDispose.family<String?, LocalStore>(
  (ref, store) => store.settings.watchCreed(),
  retry: (retryCount, error) => null,
);

/// The My Mission box, opened: his creed to read and say, and "Mark
/// complete", which checks the box. The first time, a box to write it.
///
/// The prototype's `openMotto` dialog, as a page. There the sentence is his
/// profile's motto, which other members see; here he writes it on this page,
/// it is kept on his phone, and nothing passes to a profile (record
/// `2026-12-06-today-my-creed`, choice A).
class CreedPage extends ConsumerWidget {
  const CreedPage({super.key, required this.onBack});

  /// Returns to Today.
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(localStoreProvider);
    return _CreedEditor(key: ObjectKey(store), store: store, onBack: onBack);
  }
}

class _CreedEditor extends ConsumerStatefulWidget {
  const _CreedEditor({super.key, required this.store, required this.onBack});

  final LocalStore store;
  final VoidCallback onBack;

  @override
  ConsumerState<_CreedEditor> createState() => _CreedEditorState();
}

class _CreedEditorState extends ConsumerState<_CreedEditor> {
  bool get _active =>
      mounted && identical(widget.store, ref.read(localStoreProvider));

  final TextEditingController _text = TextEditingController();

  /// He is changing a sentence that is already there.
  bool _changing = false;

  /// The sentence this page stored last. The store's own answer follows a
  /// moment later; until then this is what stands on the page.
  String? _stored;

  /// While a change is on its way he stays on the page: if it fails, his
  /// sentence and the line that says so must still be here. It holds from the
  /// tap itself, not from the next frame as a `PopScope` would, so a tap on
  /// Today's tab in the same moment as Save does not close the page either.
  final _StayWhileBusy _stay = _StayWhileBusy();
  ModalRoute<Object?>? _route;

  bool get _busy => !_stay.canPopNotifier.value;
  set _busy(bool busy) => _stay.canPopNotifier.value = !busy;

  /// The box was checked or cleared and the page is still to return to
  /// Today. It does so only while it is on screen: a save that is stored
  /// after he went to another tab does not take him away from there.
  bool _leaving = false;
  String? _message;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    _route?.unregisterPopEntry(_stay);
    _route = route?..registerPopEntry(_stay);
  }

  @override
  void dispose() {
    _route?.unregisterPopEntry(_stay);
    _stay.canPopNotifier.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_active || _busy) return;
    final creed = Creed.clean(_text.text);
    if (creed == null) {
      setState(() => _message = CreedText.empty);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final saved = await ref
        .read(todayViewModelProvider.notifier)
        .saveCreed(creed);
    if (!_active) return;
    if (!saved) {
      _failed();
      return;
    }
    setState(() {
      _busy = false;
      _stored = creed;
      _changing = false;
    });
  }

  /// Says that a change was not stored, and lets him go only once that is on
  /// the screen: Back in the moment before it would take his words with it
  /// and leave him thinking they are kept.
  void _failed() {
    setState(() => _message = CreedText.failed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_active) setState(() => _busy = false);
    });
  }

  Future<void> _mark(Future<bool> Function(TodayViewModel model) change) async {
    if (!_active || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final saved = await change(ref.read(todayViewModelProvider.notifier));
    if (!_active) return;
    if (saved) {
      setState(() => _leaving = true);
    } else {
      _failed();
    }
  }

  void _change(String creed) {
    if (!_active || _busy) return;
    setState(() {
      _text.text = creed;
      _changing = true;
      _message = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Another tab's pages are kept with their tickers off.
    if (TickerMode.valuesOf(context).enabled && _leaving) {
      _leaving = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_active) widget.onBack();
      });
    }
    final colors = FsColors.of(context);
    final stored = ref.watch(_creedProvider(widget.store));
    final date = ref.watch(todayDateProvider);
    final today = ref.watch(todayViewModelProvider);
    final dayFailed = !today.isLoading && today.hasError;
    // The model keeps what it had while a new day is read, or if a read
    // fails. The day before's check is not this day's, and after a failed
    // read nothing here says what is stored.
    final kept = today.value;
    final view =
        kept != null &&
            identical(kept.store, widget.store) &&
            kept.date == date &&
            !today.hasError
        ? kept
        : null;

    final List<Widget> body;
    if (!stored.isLoading && stored.hasError) {
      body = <Widget>[
        Text(
          CreedText.unreadable,
          key: const ValueKey<String>('fs-creed-state'),
          style: FsText.body.copyWith(color: colors.text),
        ),
        const SizedBox(height: 14),
        _retry(),
      ];
    } else if (!stored.hasValue || stored.hasError) {
      body = <Widget>[
        Text(
          CreedText.loading,
          key: const ValueKey<String>('fs-creed-state'),
          style: FsText.body.copyWith(color: colors.textMuted),
        ),
      ];
    } else {
      // Older versions accepted invisible characters as a sentence.
      // Offer to write one without silently changing the saved value.
      final saved = _stored ?? stored.value;
      final creed = saved != null && Creed.isBlank(saved) ? null : saved;
      body = creed == null || _changing
          ? _writing(colors, isNew: creed == null)
          : _reading(colors, creed, view, dayFailed: dayFailed);
    }

    // Not a lazy list: the page is short, and every control on it should
    // exist for a screen reader whether or not it is on screen.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        FsSpacing.page,
        20,
        FsSpacing.page,
        FsSpacing.pageBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FsPageBar(
            onBack: () {
              if (_active && !_busy) widget.onBack();
            },
            trailing: heroDateLine(date),
          ),
          const SizedBox(height: FsSpacing.block),
          const FsSectionHead(title: CreedText.title),
          const SizedBox(height: 10),
          ...body,
          Semantics(
            container: true,
            liveRegion: true,
            child: _message == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _message!,
                      key: const ValueKey<String>('fs-creed-message'),
                      style: FsText.bodySmall.copyWith(
                        color: colors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
          ),
          if (!widget.store.days.durable) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              CreedText.notKept,
              style: FsText.bodySmall.copyWith(color: colors.danger),
            ),
          ],
        ],
      ),
    );
  }

  Widget _retry({bool day = false}) => FsButton.ghost(
    key: const ValueKey<String>('fs-creed-retry'),
    label: 'Try again',
    onPressed: () {
      if (!_active) return;
      final current = day
          ? ref.read(todayViewModelProvider)
          : ref.read(_creedProvider(widget.store));
      if (current.isLoading || !current.hasError) return;
      ref.invalidate(_creedProvider(widget.store));
      ref.read(todayViewModelProvider.notifier).retry();
    },
  );

  List<Widget> _writing(FsColors colors, {required bool isNew}) => <Widget>[
    Text(CreedText.write, style: FsText.body.copyWith(color: colors.text)),
    const SizedBox(height: 6),
    Text(
      CreedText.private,
      style: FsText.bodySmall.copyWith(color: colors.textMuted),
    ),
    const SizedBox(height: 12),
    FsTextArea(
      key: const ValueKey<String>('fs-creed-box'),
      controller: _text,
      semanticLabel: 'Your creed',
      hint: CreedText.hint,
      maxLength: Creed.maxLength,
      minLines: 2,
      enabled: !_busy,
    ),
    const SizedBox(height: 12),
    FsButton(
      key: const ValueKey<String>('fs-creed-save'),
      label: _busy ? CreedText.saving : CreedText.save,
      onPressed: _busy ? null : _save,
    ),
    if (!isNew) ...<Widget>[
      const SizedBox(height: 10),
      FsButton.ghost(
        key: const ValueKey<String>('fs-creed-cancel'),
        label: CreedText.cancel,
        onPressed: _busy
            ? null
            : () {
                // A tap in the same moment as Save comes here before the
                // button is drawn as off.
                if (!_active || _busy) return;
                setState(() {
                  _changing = false;
                  _message = null;
                });
              },
      ),
    ],
  ];

  /// [view] is null while this day's boxes are not known: then nothing says
  /// whether he has said it, and there is nothing to tap.
  List<Widget> _reading(
    FsColors colors,
    String creed,
    TodayView? view, {
    required bool dayFailed,
  }) {
    return <Widget>[
      FsRuled(
        color: colors.accent,
        child: Text(
          '“$creed”',
          key: const ValueKey<String>('fs-creed-words'),
          style: FsText.scriptureLarge.copyWith(color: colors.text),
        ),
      ),
      const SizedBox(height: 12),
      Text(CreedText.say, style: FsText.body.copyWith(color: colors.textMuted)),
      const SizedBox(height: FsSpacing.block),
      if (view == null) ...<Widget>[
        Text(
          dayFailed ? CreedText.dayUnreadable : CreedText.loading,
          key: const ValueKey<String>('fs-creed-state'),
          style: FsText.body.copyWith(color: colors.textMuted),
        ),
        if (dayFailed) ...<Widget>[
          const SizedBox(height: 14),
          _retry(day: true),
        ],
      ] else if (view.record.isDone(DayItems.creed)) ...<Widget>[
        FsLabelCaps(
          CreedText.done,
          style: FsText.kicker,
          color: colors.highlight,
        ),
        const SizedBox(height: 10),
        FsButton.ghost(
          key: const ValueKey<String>('fs-creed-undo'),
          label: CreedText.notDone,
          onPressed: _busy
              ? null
              : () => _mark((model) => model.undoCreed(view)),
        ),
      ] else
        FsButton(
          key: const ValueKey<String>('fs-creed-complete'),
          label: _busy ? CreedText.saving : CreedText.complete,
          onPressed: _busy
              ? null
              : () => _mark((model) => model.completeCreed()),
        ),
      const SizedBox(height: FsSpacing.block),
      Align(
        alignment: Alignment.centerLeft,
        child: FsButton.mini(
          key: const ValueKey<String>('fs-creed-change'),
          label: CreedText.change,
          onPressed: _busy ? null : () => _change(creed),
        ),
      ),
    ];
  }
}

/// Holds the page's route while a change is on its way.
class _StayWhileBusy implements PopEntry<Object?> {
  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier<bool>(true);

  @override
  void onPopInvoked(bool didPop) {}

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {}
}
