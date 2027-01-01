import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'data_preview_search.dart';
import 'highlighted_text.dart';

/// Searches a plain text ignoring case.
///
/// Long texts are searched in small steps, so the UI stays responsive.
class TextPreviewSearch extends ChangeNotifier implements DataPreviewSearch {
  TextPreviewSearch(this.text);

  /// How long to search before letting the UI handle frames and input.
  static const _stepMilliseconds = 6;

  final String text;

  /// Identifies the latest scan, to abandon outdated ones.
  int _scanId = 0;

  @override
  String get query => _query;
  String _query = '';

  /// Where the matches start in [text], ascending.
  List<int> get matches => _matches;
  List<int> _matches = const [];

  /// The length of every match.
  int get matchLength => _matchLength;
  int _matchLength = 0;

  @override
  int get matchCount => _matches.length;

  @override
  int? get currentMatch => _currentMatch;
  int? _currentMatch;

  /// Changes whenever a match is selected, even if it is the same one again.
  int get selectionId => _selectionId;
  int _selectionId = 0;

  @override
  void search(String query) {
    if (query == _query) return;
    _query = query;
    _scanId++;
    if (query.isEmpty) {
      _setMatches(const []);
    } else {
      unawaited(_scan(_scanId));
    }
  }

  Future<void> _scan(int scanId) async {
    final pattern = RegExp(RegExp.escape(_query), caseSensitive: false);
    final matches = <int>[];
    final stopwatch = Stopwatch()..start();
    for (final match in pattern.allMatches(text)) {
      matches.add(match.start);
      if (stopwatch.elapsedMilliseconds >= _stepMilliseconds) {
        await Future<void>.delayed(Duration.zero);
        if (scanId != _scanId) return;
        stopwatch.reset();
      }
    }
    _setMatches(matches);
  }

  void _setMatches(List<int> matches) {
    _matches = matches;
    _matchLength = _query.length;
    _select(matches.isEmpty ? null : 0);
  }

  void _select(int? match) {
    _currentMatch = match;
    _selectionId++;
    notifyListeners();
  }

  @override
  void next() => _moveBy(1);

  @override
  void previous() => _moveBy(-1);

  void _moveBy(int delta) {
    final current = _currentMatch;
    if (current != null) _select((current + delta) % matchCount);
  }

  @override
  void dispose() {
    _scanId++;
    super.dispose();
  }
}

/// Shows [text] in a tab of the request details, highlighting the matches of
/// [search].
class TextPreview extends StatefulWidget {
  const TextPreview({super.key, required this.text, this.search});

  final String text;
  final TextPreviewSearch? search;

  @override
  State<TextPreview> createState() => _TextPreviewState();
}

class _TextPreviewState extends State<TextPreview> {
  static const _currentMatchColor = Color(0x99E65100);
  static const _matchColor = Color(0x59FFD600);

  final GlobalKey _textKey = GlobalKey();
  int? _revealedSelectionId;

  @override
  void initState() {
    super.initState();
    widget.search?.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant TextPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.search != oldWidget.search) {
      oldWidget.search?.removeListener(_onSearchChanged);
      widget.search?.addListener(_onSearchChanged);
    }
  }

  @override
  void dispose() {
    widget.search?.removeListener(_onSearchChanged);
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {});
    final search = widget.search!;
    if (search.currentMatch == null ||
        search.selectionId == _revealedSelectionId) {
      return;
    }
    _revealedSelectionId = search.selectionId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToCurrentMatch();
    });
  }

  /// Centers the current match, unless it is already visible.
  void _scrollToCurrentMatch() {
    final textContext = _textKey.currentContext;
    final text = textContext?.findRenderObject();
    if (textContext == null || text is! RenderHighlightedText) return;
    final match = text.currentMatch;
    if (match == null) return;

    final viewport = RenderAbstractViewport.of(text);
    final visible = MatrixUtils.transformRect(
      text.getTransformTo(viewport),
      match,
    );
    // The top of the viewport is covered by the pinned header.
    final headerExtent =
        NestedScrollView.sliverOverlapAbsorberHandleFor(context).layoutExtent ??
        0;
    if (visible.top >= headerExtent &&
        visible.bottom <= viewport.paintBounds.bottom) {
      return;
    }
    final position = Scrollable.of(textContext).position;
    final offset = viewport.getOffsetToReveal(text, 0.5, rect: match).offset;
    position.jumpTo(
      offset.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final search = widget.search;
    return CustomScrollView(
      slivers: [
        SliverOverlapInjector(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: HighlightedText(
              key: _textKey,
              starts: search?.matches ?? const [],
              length: search?.matchLength ?? 0,
              current: search?.currentMatch,
              color: _matchColor,
              currentColor: _currentMatchColor,
              child: Text(widget.text),
            ),
          ),
        ),
      ],
    );
  }
}
