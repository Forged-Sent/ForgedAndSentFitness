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
  });

  final List<JournalEntry> entries;
  final Widget header;
  final Widget Function(JournalEntry entry, bool last) buildEntry;
  final VoidCallback onClose;

  @override
  State<JournalReviewReader> createState() => _JournalReviewReaderState();
}

class _JournalReviewReaderState extends State<JournalReviewReader> {
  static const _center = ValueKey('fs-month-start');
  final _months = <LocalDate, int>{};
  String? _anchorId;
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
    _indexMonths();
  }

  void _indexMonths() {
    // Group by the recorded local date, even if the member has traveled.
    // Keep the earliest matching row in the original UTC reading order.
    _months.clear();
    for (final (index, entry) in widget.entries.indexed) {
      _months.putIfAbsent(
        LocalDate(entry.day.year, entry.day.month, 1),
        () => index,
      );
    }
    if (_months.length < 2) _choosing = false;
    if (widget.entries.isEmpty ||
        (_anchorId != null && !widget.entries.any((e) => e.id == _anchorId))) {
      _reset();
    }
  }

  void _reset() {
    _anchorId = null;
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
    final anchor = _anchorId == null
        ? 0
        : entries.indexWhere((e) => e.id == _anchorId);
    final jumped = _anchorId != null && anchor >= 0;
    final start = jumped ? anchor : 0;
    Widget row(int i) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: FsSpacing.page),
      child: widget.buildEntry(entries[i], i == entries.length - 1),
    );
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
            ),
          ),
        SliverList(
          key: _center,
          delegate: SliverChildBuilderDelegate(
            (_, i) => row(start + i),
            childCount: entries.length - start,
            semanticIndexOffset: start,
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
