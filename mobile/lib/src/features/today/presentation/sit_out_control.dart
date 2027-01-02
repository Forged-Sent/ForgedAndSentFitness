import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../core/clock.dart';
import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_dialog.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/sit_out.dart';
import 'today_view_model.dart';

/// The device-only action beneath Today's boxes.
class SitOutControl extends ConsumerStatefulWidget {
  const SitOutControl({super.key, required this.view, required this.today});

  final TodayView view;
  final LocalDate today;

  @override
  ConsumerState<SitOutControl> createState() => _SitOutControlState();
}

class _SitOutControlState extends ConsumerState<SitOutControl>
    with AutomaticKeepAliveClientMixin<SitOutControl> {
  bool _busy = false;
  String? _error;

  // The list can recycle this control while an action is in progress or
  // before the member has seen its error.
  @override
  bool get wantKeepAlive => _busy || _error != null;

  void _clearError() {
    if (_error == null) return;
    setState(() => _error = null);
    updateKeepAlive();
  }

  bool _isCurrent(TodayView shown) =>
      mounted &&
      identical(shown.store, ref.read(localStoreProvider)) &&
      identical(shown, ref.read(todayViewModelProvider).value);

  void _retry(TodayView shown) {
    if (!_isCurrent(shown)) return;
    final provider = sitOutHistoryProvider(shown.store);
    final state = ref.read(provider);
    if (!state.isLoading && state.hasError) ref.invalidate(provider);
  }

  Future<void> _confirmChange(TodayView shown, {SitOutSpan? active}) async {
    if (!_isCurrent(shown) || _busy) return;
    if (shown.date != LocalDate.of(ref.read(clockProvider).now())) {
      ref.read(todayDateProvider.notifier).refresh();
      return;
    }

    final day = shown.date;
    setState(() {
      _busy = true;
      _error = null;
    });
    updateKeepAlive();
    try {
      final confirmed = await showFsDialog<bool>(
        context,
        builder: (_) => _SitOutConfirmation(
          store: shown.store,
          day: day,
          active: active,
          durable: shown.durable,
        ),
      );
      if (!mounted ||
          confirmed != true ||
          !identical(shown.store, ref.read(localStoreProvider))) {
        return;
      }
      final result = await ref
          .read(todayViewModelProvider.notifier)
          .saveSitOut(
            owner: shown.store,
            shownDay: day,
            returningFrom: active?.start,
          );
      if (!mounted) return;
      setState(() {
        _error = switch (result) {
          SitOutSave.saved => null,
          SitOutSave.stale =>
            'The day or sit-out changed. Check the dates and try again.',
          SitOutSave.failed =>
            'The sit-out change could not be saved. Try again.',
        };
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        updateKeepAlive();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = FsColors.of(context);
    final view = widget.view;
    // Clear a previous result at the source change. A save that finishes
    // afterward can still report its own outcome on the refreshed page.
    ref.listen(todayDateProvider, (_, _) => _clearError());
    ref.listen(
      sitOutHistoryProvider(
        view.store,
      ).select((state) => state.hasError ? null : state.value),
      (_, _) => _clearError(),
    );
    final updatingDay = view.date != widget.today;
    final history = view.sitOut;
    final active = history?.activeOn(view.date);
    final blocked = history?.blockOn(view.date);
    final blockMessage = switch (blocked) {
      SitOutBlock.backToBack =>
        'Take at least one ordinary day between sit-outs.',
      SitOutBlock.limit =>
        'You have already started two sit-outs in the last 90 days.',
      SitOutBlock.earlierDate =>
        'The phone’s date is earlier than your last sit-out change.',
      _ => null,
    };
    final message = blockMessage ?? _error;
    if (history == null && !view.sitOutReadFailed) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (view.sitOutReadFailed)
          FsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'Your sit-out dates could not be loaded.',
                    style: FsText.body.copyWith(color: colors.text),
                  ),
                ),
                const SizedBox(height: FsSpacing.block),
                FsButton.ghost(
                  key: const ValueKey<String>('fs-sit-out-retry'),
                  label: 'Try again',
                  semanticLabel: 'Retry loading sit-out dates',
                  onPressed: () => _retry(view),
                ),
              ],
            ),
          )
        else if (active != null)
          FsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Sitting out through ${monthAndDay(active.endExclusive.previous)}',
                  style: FsText.body.copyWith(color: colors.text),
                ),
                const SizedBox(height: FsSpacing.block),
                FsButton.ghost(
                  key: const ValueKey<String>('fs-sit-out-back'),
                  label: 'I’m back',
                  onPressed: _busy || updatingDay
                      ? null
                      : () => _confirmChange(view, active: active),
                ),
              ],
            ),
          )
        else
          FsButton.ghost(
            key: const ValueKey<String>('fs-sit-out-start'),
            label: 'Sit out a week',
            onPressed: _busy || updatingDay || blocked != null
                ? null
                : () => _confirmChange(view),
          ),
        if (message != null) ...[
          const SizedBox(height: FsSpacing.block),
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              style: FsText.body.copyWith(
                color: blockMessage != null ? colors.textMuted : colors.danger,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SitOutConfirmation extends ConsumerStatefulWidget {
  const _SitOutConfirmation({
    required this.store,
    required this.day,
    this.active,
    required this.durable,
  });

  final LocalStore store;
  final LocalDate day;
  final SitOutSpan? active;
  final bool durable;

  @override
  ConsumerState<_SitOutConfirmation> createState() =>
      _SitOutConfirmationState();
}

class _SitOutConfirmationState extends ConsumerState<_SitOutConfirmation> {
  bool _obsolete = false;

  bool get _matchesPage =>
      identical(widget.store, ref.read(localStoreProvider)) &&
      widget.day == ref.read(todayDateProvider);

  void _retire() {
    if (!_obsolete) setState(() => _obsolete = true);
  }

  @override
  Widget build(BuildContext context) {
    void answer(bool confirmed) {
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      if (confirmed && (_obsolete || !_matchesPage)) return;
      Navigator.of(context).pop(confirmed);
    }

    // This route can outlive the Today page that opened it.
    ref.listen(localStoreProvider, (_, store) {
      if (!identical(widget.store, store)) _retire();
    });
    ref.listen(todayDateProvider, (_, day) {
      if (widget.day != day) _retire();
    });
    _obsolete = _obsolete || !_matchesPage;
    if (_obsolete) {
      return FsDialog(
        title: 'Page changed',
        children: const [],
        actions: [FsButton(label: 'Close', onPressed: () => answer(false))],
      );
    }
    final body = FsText.body.copyWith(color: FsColors.of(context).text);
    final start = widget.active;
    final day = widget.day;
    final last = day.addDays(sitOutDays - 1);
    return FsDialog(
      title: start == null ? 'Sit out a week' : 'Return early',
      children: [
        if (start == null) ...[
          Text(
            'From ${heroDateLine(day)}, ${day.year}\n'
            'Through ${heroDateLine(last)}, ${last.year}',
            style: body,
          ),
          const SizedBox(height: FsSpacing.block),
          Text(
            'Missed devotionals won’t break your streak during these dates. '
            'You can still check boxes, and skipped boxes earn no points.',
            style: body,
          ),
          const SizedBox(height: FsSpacing.block),
          Text(
            widget.durable
                ? 'Your dates stay on this device. You can come back early.'
                : 'This preview keeps your dates until you close it.',
            style: body,
          ),
        ] else
          Text(
            start.start == day
                ? 'Today will be an ordinary day. This sit-out protects no days '
                      'and still counts as one of your two starts in 90 days.'
                : 'This sit-out will hold your streak through '
                      '${monthAndDay(day.previous)}. Today will be an ordinary day.',
            style: body,
          ),
      ],
      actions: [
        FsButton(
          key: ValueKey<String>(
            start == null ? 'fs-sit-out-confirm' : 'fs-sit-out-back-confirm',
          ),
          label: start == null ? 'Sit out 7 days' : 'I’m back',
          onPressed: () => answer(true),
        ),
        FsButton.ghost(
          key: const ValueKey<String>('fs-sit-out-cancel'),
          label: 'Cancel',
          onPressed: () => answer(false),
        ),
      ],
    );
  }
}
