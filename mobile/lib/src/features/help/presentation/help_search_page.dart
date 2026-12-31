import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show FocusSemanticEvent;
import 'package:flutter/services.dart';

import '../../../design/fs_button.dart';
import '../../../design/fs_card.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../domain/help_search.dart';
import '../domain/help_topic.dart';
import 'help_topic_picker.dart';

/// The help search: a box, a few suggestions, and up to six answers that
/// each have a "Take me there" button.
///
/// What he types lives in this page's state only. It is not stored, logged,
/// sent or put in an address, and the page returns nothing but the
/// [HelpTarget] he chose (or null for Back and Close). The app layer
/// pushes a new page each time, so the next opening starts empty.
class HelpSearchPage extends StatefulWidget {
  const HelpSearchPage({super.key});

  static const Key queryKey = ValueKey<String>('fs-help-query');
  static const Key closeKey = ValueKey<String>('fs-help-close');
  static const Key noneKey = ValueKey<String>('fs-help-none');

  /// The "Take me there" button of the answer with [topicId].
  static Key goKey(String topicId) => ValueKey<String>('fs-help-go-$topicId');

  /// What the page says when nothing matches.
  static const String noneNotice =
      'Nothing matches that. Try rest timer, devotional, journal or Settings.';

  @override
  State<HelpSearchPage> createState() => _HelpSearchPageState();
}

class _HelpSearchPageState extends State<HelpSearchPage> {
  final TextEditingController _controller = TextEditingController();
  final GlobalKey _headerKey = GlobalKey();
  final GlobalKey _landing = GlobalKey();
  String _query = '';
  HelpTopic? _selected;
  bool _browsing = false;

  bool get _current => mounted && ModalRoute.isCurrentOf(context) == true;

  bool _offersBrowse(List<HelpTopic> results) =>
      results.isEmpty || _selected != null;

  Future<void> _browse() async {
    if (_browsing || !_current || !_offersBrowse(_results)) return;
    _browsing = true;
    try {
      final chosen = await browseHelpTopics(context);
      if (chosen == null || !_current) return;
      FocusScope.of(context).unfocus();
      _pick(chosen.title, selected: chosen);
      _showAnswer(chosen);
    } finally {
      _browsing = false;
    }
  }

  // Move from the index to the chosen answer once. Typing, canceling or
  // rebuilding the result must never pull focus away from the reader.
  void _showAnswer(HelpTopic topic) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current || _selected != topic) return;
      final target = _landing.currentContext;
      if (target == null) return;
      final focus = Focus.of(target)..requestFocus();
      Scrollable.ensureVisible(target);
      if (kIsWeb ||
          (defaultTargetPlatform != TargetPlatform.android &&
              defaultTargetPlatform != TargetPlatform.iOS)) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_current &&
            _selected == topic &&
            identical(_landing.currentContext, target) &&
            focus.hasPrimaryFocus) {
          target.findRenderObject()?.sendSemanticsEvent(
            const FocusSemanticEvent(),
          );
        }
      });
    });
  }

  void _leave([HelpTopic? topic]) {
    if (!_current) return;
    if (topic != null && !_results.contains(topic)) return;
    Navigator.of(context).pop(topic?.target);
  }

  List<HelpTopic> get _results => switch (_selected) {
    null => HelpSearch.search(_query),
    final topic => [topic],
  };

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pick(String text, {HelpTopic? selected}) {
    if (!_current) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {
      _query = text;
      _selected = selected;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    final note = FsText.bodySmall.copyWith(color: colors.textMuted);
    final typed = _query.trim().isNotEmpty;
    final results = _results;
    final correction = results.isEmpty
        ? HelpSearch.suggestSpelling(_query)
        : null;

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(FsRadius.base),
      borderSide: BorderSide(color: color, width: width),
    );

    final List<Widget> body;
    if (!typed) {
      body = <Widget>[
        Text('Try one of these', style: note),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final suggestion in HelpSearch.suggestions)
              FsButton.mini(
                key: ValueKey<String>('fs-help-suggestion-$suggestion'),
                label: suggestion,
                onPressed: () => _pick(suggestion),
              ),
          ],
        ),
      ];
    } else if (results.isEmpty) {
      body = <Widget>[
        Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            HelpSearchPage.noneNotice,
            key: HelpSearchPage.noneKey,
            style: FsText.body.copyWith(color: colors.text),
          ),
        ),
        if (correction != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FsButton.ghost(
              label: 'Did you mean $correction?',
              semanticLabel: 'Did you mean $correction?',
              onPressed: () => _pick(correction),
            ),
          ),
        ],
      ];
    } else {
      body = <Widget>[
        Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            '${results.length} ${results.length == 1 ? 'answer' : 'answers'}',
            style: note,
          ),
        ),
        for (final topic in results) ...<Widget>[
          const SizedBox(height: 12),
          _AnswerCard(
            topic: topic,
            landing: _selected == topic ? _landing : null,
            onGo: () => _leave(topic),
          ),
        ],
      ];
    }

    if (_offersBrowse(results)) {
      body.addAll([
        const SizedBox(height: 16),
        FsButton.ghost(
          key: const ValueKey('fs-browse-help'),
          label: 'Browse topics',
          onPressed: _browse,
        ),
      ]);
    }

    final header = Padding(
      key: _headerKey,
      padding: const EdgeInsets.fromLTRB(FsSpacing.page, 12, FsSpacing.page, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Search how the app works',
                    style: FsText.sectionTitle.copyWith(color: colors.text),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FsButton.mini(
                key: HelpSearchPage.closeKey,
                label: 'Close',
                onPressed: _leave,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: 'Search how the app works',
            child: TextField(
              key: HelpSearchPage.queryKey,
              controller: _controller,
              autofocus: true,
              onChanged: (text) {
                if (!_current || text != _controller.text) return;
                setState(() {
                  _selected = null;
                  _query = text;
                });
              },
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              textInputAction: TextInputAction.search,
              keyboardType: TextInputType.text,
              // What he types here is his own. Ask the keyboard not to
              // suggest, correct or learn from it. Android keyboards
              // honor this; iOS has no such setting.
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              maxLength: HelpSearch.maxQueryLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              buildCounter:
                  (
                    BuildContext context, {
                    required int currentLength,
                    required bool isFocused,
                    required int? maxLength,
                  }) => null,
              style: FsText.body.copyWith(color: colors.text),
              cursorColor: colors.accent,
              decoration: InputDecoration(
                hintText: 'Try “rest timer”',
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        key: const ValueKey('fs-help-clear'),
                        tooltip: 'Clear search',
                        onPressed: () => _pick(''),
                        icon: const Icon(Icons.clear),
                      ),
                hintStyle: FsText.body.copyWith(color: colors.textMuted),
                filled: true,
                fillColor: colors.surfaceRaised,
                contentPadding: const EdgeInsets.all(FsSpacing.card),
                border: border(colors.hairline, 1),
                enabledBorder: border(colors.hairline, 1),
                focusedBorder: border(colors.accent, 1.5),
              ),
            ),
          ),
        ],
      ),
    );
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    const resultsPadding = EdgeInsets.fromLTRB(
      FsSpacing.page,
      FsSpacing.block,
      FsSpacing.page,
      FsSpacing.pageBottom,
    );

    // Search paints its own background behind the status bar, unlike
    // the shell's dark brand strip. Match the icons to this surface.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: keyboardVisible
              // Move the same header so the focused field keeps its state.
              ? SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      Padding(
                        padding: resultsPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: body,
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    header,
                    Expanded(
                      child: ListView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: resultsPadding,
                        children: _selected == null
                            ? body
                            : [
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: body,
                                ),
                              ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.topic, required this.onGo, this.landing});

  final GlobalKey? landing;

  final HelpTopic topic;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    final colors = FsColors.of(context);
    // The answer reads as one block. The button is a stop of its own,
    // so a screen reader speaks it as the action and does not fold the
    // paragraph into it.
    final reading = Semantics(
      key: landing,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            topic.title,
            style: FsText.sectionTitle.copyWith(color: colors.text),
          ),
          const SizedBox(height: 6),
          Text(topic.answer, style: FsText.body.copyWith(color: colors.text)),
          const SizedBox(height: 8),
          Text(
            'Opens ${topic.place}',
            style: FsText.bodySmall.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
    return FsCard(
      key: ValueKey<String>('fs-help-answer-${topic.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (landing == null)
            reading
          else
            Focus(skipTraversal: true, child: reading),
          const SizedBox(height: 10),
          Semantics(
            container: true,
            child: FsButton.ghost(
              key: HelpSearchPage.goKey(topic.id),
              label: 'Take me there',
              semanticLabel: 'Take me there: ${topic.place}',
              onPressed: onGo,
            ),
          ),
        ],
      ),
    );
  }
}
