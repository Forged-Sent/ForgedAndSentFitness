import 'package:flutter/material.dart';

import '../../../core/date_text.dart';
import '../../../core/local_date.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/journal_entry.dart';

/// Move through an owner-scoped list without measuring or filtering entries.
/// The caller supplies live, oldest-first entries and discards this state
/// on a store change. The page header contains the privacy warning.
class JournalReviewReader extends StatefulWidget {
  const JournalReviewReader({
    super.key,
    required this.entries,
    required this.header,
    required this.buildEntry,
    required this.onClose,
    required this.onOpenEntry,
  });

  final List<JournalEntry> entries;
  final Widget header;
  final Widget Function(JournalEntry entry, bool last, VoidCallback edit)
  buildEntry;
  final VoidCallback onClose;

  /// True when this entry is still current and its editor was opened.
  final bool Function(JournalEntry entry) onOpenEntry;

  @override
  State<JournalReviewReader> createState() => _JournalReviewReaderState();
}

class _JournalReviewReaderState extends State<JournalReviewReader> {
  static const _center = ValueKey('fs-month-start');
  final _months = <LocalDate, int>{};
  final _positions = <String, int>{};
  String? _anchorId;
  int? _openedAnchorRevision;
  final _pickerFocus = FocusScopeNode();
  FocusNode? _opener;
  bool _choosing = false;
  int _generation = 0;

  @override
  void dispose() {
    _pickerFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _indexMonths();
  }

  @override
  void didUpdateWidget(JournalReviewReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    _indexMonths(oldWidget.entries);
  }

  void _indexMonths([List<JournalEntry> prior = const []]) {
    // Group by the recorded local date, even if the member has traveled.
    // Keep the earliest matching row in the original UTC reading order.
    _months.clear();
    _positions.clear();
    for (final (index, entry) in widget.entries.indexed) {
      _positions[entry.id] = index;
      _months.putIfAbsent(
        LocalDate(entry.day.year, entry.day.month, 1),
        () => index,
      );
    }
    if (_months.length < 2) _choosing = false;
    if (widget.entries.isEmpty) {
      _reset();
      return;
    }
    final id = _anchorId;
    if (id == null) return;
    final index = _positions[id];
    if (index == null) {
      // Deleting the entry opened from the review should bring him back
      // beside it. If a live update removes an unread anchor, start over.
      final next = _openedAnchorRevision == null
          ? null
          : _survivingNeighbor(prior, id);
      _reset();
      _anchorId = next;
    } else if (_openedAnchorRevision != widget.entries[index].revision) {
      _openedAnchorRevision = null;
    }
  }

  String? _survivingNeighbor(List<JournalEntry> prior, String id) {
    final index = prior.indexWhere((entry) => entry.id == id);
    if (index == -1) return null;
    for (var i = index + 1; i < prior.length; i++) {
      if (_positions.containsKey(prior[i].id)) return prior[i].id;
    }
    for (var i = index - 1; i >= 0; i--) {
      if (_positions.containsKey(prior[i].id)) return prior[i].id;
    }
    return null;
  }

  void _reset() {
    _anchorId = null;
    _openedAnchorRevision = null;
    _opener = null;
    _choosing = false;
    _generation++;
  }

  void _select(LocalDate month) {
    final index = _months[month];
    if (!mounted || !_choosing || index == null) return;
    setState(() {
      _opener = null;
      _anchorId = widget.entries[index].id;
      _openedAnchorRevision = null;
      _choosing = false;
      _generation++;
    });
  }

  void _open() {
    _opener = FocusManager.instance.primaryFocus;
    setState(() => _choosing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _choosing && TickerMode.valuesOf(context).enabled) {
        _pickerFocus.nextFocus();
      }
    });
  }

  void _cancel() {
    final opener = _opener;
    _opener = null;
    setState(() => _choosing = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !_choosing &&
          TickerMode.valuesOf(context).enabled &&
          opener != null &&
          opener.context != null &&
          opener.canRequestFocus) {
        opener.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    final anchor = _positions[_anchorId];
    final jumped = anchor != null;
    final start = anchor ?? 0;
    final openEntry = widget.onOpenEntry;
    final generation = _generation;
    int? position(Key key) =>
        key is ValueKey<String> ? _positions[key.value] : null;
    Widget row(int i) {
      final entry = entries[i];
      return Padding(
        key: ValueKey(entry.id),
        padding: const EdgeInsets.symmetric(horizontal: FsSpacing.page),
        child: widget.buildEntry(entry, i == entries.length - 1, () {
          if (mounted &&
              !_choosing &&
              generation == _generation &&
              TickerMode.valuesOf(context).enabled &&
              ModalRoute.isCurrentOf(context) != false &&
              openEntry(entry)) {
            _openedAnchorRevision = entry.id == _anchorId
                ? entry.revision
                : null;
          }
        }),
      );
    }

    final header = SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.header,
          if (_months.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FsSpacing.page,
                0,
                FsSpacing.page,
                FsSpacing.block,
              ),
              child: FsButton.ghost(
                key: const ValueKey('fs-choose-review-month'),
                label: 'Go to month',
                onPressed: _open,
              ),
            ),
        ],
      ),
    );
    final reader = CustomScrollView(
      key: const ValueKey('fs-journal-text-review'),
      primary: false,
      center: jumped ? _center : null,
      semanticChildCount: entries.length,
      slivers: [
        header,
        // Child zero above the center is the immediately preceding entry.
        // Let Flutter grow this list upwards so very long rows stay lazy.
        if (start > 0)
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, i) => row(start - 1 - i),
              childCount: start,
              semanticIndexCallback: (_, i) => start - 1 - i,
              findChildIndexCallback: (key) {
                final index = position(key);
                return index != null && index < start
                    ? start - 1 - index
                    : null;
              },
            ),
          ),
        SliverList(
          key: _center,
          delegate: SliverChildBuilderDelegate(
            (_, i) => row(start + i),
            childCount: entries.length - start,
            semanticIndexOffset: start,
            findChildIndexCallback: (key) {
              final index = position(key);
              return index != null && index >= start ? index - start : null;
            },
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(FsSpacing.page),
            child: FsButton.ghost(label: 'Close', onPressed: widget.onClose),
          ),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_choosing) {
          _cancel();
        } else {
          widget.onClose();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Cancel restores the exact prior offset, even on a very long page.
          ExcludeFocus(
            excluding: _choosing,
            child: Offstage(
              offstage: _choosing,
              child: Column(
                children: [
                  if (jumped)
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Close journal review',
                          onPressed: widget.onClose,
                          icon: const BackButtonIcon(),
                        ),
                        const Spacer(),
                        IconButton(
                          key: const ValueKey('fs-review-start'),
                          tooltip: 'Back to start',
                          onPressed: () => setState(_reset),
                          icon: const Icon(Icons.vertical_align_top),
                        ),
                        if (_months.length > 1)
                          IconButton(
                            tooltip: 'Go to month',
                            onPressed: _open,
                            icon: const Icon(Icons.calendar_month_outlined),
                          ),
                      ],
                    ),
                  Expanded(
                    child: KeyedSubtree(
                      key: ValueKey(_generation),
                      child: reader,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_choosing)
            FocusScope(
              node: _pickerFocus,
              autofocus: true,
              child: _chooser(context),
            ),
        ],
      ),
    );
  }

  Widget _chooser(BuildContext context) {
    final months = _months.keys.toList()..sort((a, b) => b.compareTo(a));
    final colors = FsColors.of(context);
    // Keep the focused month attached to its tile if a live read inserts
    // a newer month ahead of it. The first item is the picker heading.
    final positions = {for (final (i, month) in months.indexed) month: i + 1};
    return ListView.builder(
      findChildIndexCallback: (key) =>
          key is ValueKey<LocalDate> ? positions[key.value] : null,
      primary: false,
      padding: const EdgeInsets.all(FsSpacing.page),
      itemCount: months.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FsButton.ghost(
                key: const ValueKey('fs-review-month-cancel'),
                label: 'Cancel',
                onPressed: _cancel,
              ),
              const SizedBox(height: FsSpacing.block),
              Semantics(
                header: true,
                child: Text(
                  'Go to month',
                  style: FsText.sectionTitle.copyWith(color: colors.text),
                ),
              ),
            ],
          );
        }
        final month = months[index - 1];
        return ListTile(
          key: ValueKey(month),
          contentPadding: EdgeInsets.zero,
          title: Text(
            monthAndYear(month),
            style: FsText.body.copyWith(color: colors.text),
          ),
          onTap: () => _select(month),
        );
      },
    );
  }
}
