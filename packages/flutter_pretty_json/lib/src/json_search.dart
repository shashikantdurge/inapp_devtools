import 'dart:async';

import 'package:flutter/foundation.dart';
import 'json_tree_data.dart';
import 'pretty_json.dart';

/// Searches the document of the [PrettyJson] it is passed to.
///
/// Property names and values are searched ignoring case, including those inside
/// collapsed objects and arrays. These are expanded once their match becomes the
/// current one.
///
/// Large documents are searched in small steps, so the UI stays responsive.
///
/// Can be used with one [PrettyJson] at a time. Call [dispose] when done.
///
/// See also:
/// * PrettyJsonSearchBar, ready-made controls for this.
class PrettyJsonSearchController extends ChangeNotifier {
  PrettyJsonSearchController({String query = ''}) : _query = query;

  /// How long to search before letting the UI handle frames and input.
  static const _stepMilliseconds = 6;

  JsonDocument? _document;
  JsonMatches _matches = JsonMatches(0);

  /// Identifies the latest scan, to abandon outdated ones.
  int _scanId = 0;
  bool _isDisposed = false;

  /// The text being searched for. Empty if there is no search.
  String get query => _query;
  String _query;

  /// Whether a search is in progress. Until it ends, [matchCount] and
  /// [currentMatch] are those of the previous one.
  bool get isSearching => _isSearching;
  bool _isSearching = false;

  int get matchCount => _matches.count;

  /// The index of the current match, or null if there are no matches.
  int? get currentMatch => _currentMatch;
  int? _currentMatch;

  /// Searches for [query] and moves to the first match.
  void search(String query) {
    if (query == _query) return;
    _query = query;
    _startScan();
  }

  /// Ends the search and removes the highlights.
  void clear() => search('');

  /// Moves to the next match, or from the last to the first one.
  void next() => _moveBy(1);

  /// Moves to the previous match, or from the first to the last one.
  void previous() => _moveBy(-1);

  void _moveBy(int delta) {
    final current = _currentMatch;
    if (current == null) return;
    _select((current + delta) % matchCount);
    notifyListeners();
  }

  void _select(int? match) {
    _currentMatch = match;
    _selectionId++;
  }

  void _startScan() {
    _scanId++;
    final document = _document;
    _isSearching = document != null && _query.isNotEmpty;
    if (!_isSearching) _setMatches(JsonMatches(0));
    notifyListeners();
    if (_isSearching) unawaited(_scan(document!, _scanId));
  }

  Future<void> _scan(JsonDocument document, int scanId) async {
    final pattern = RegExp(RegExp.escape(_query), caseSensitive: false);
    final matches = JsonMatches(_query.length);
    final stopwatch = Stopwatch()..start();
    for (final node in document.nodes) {
      final text = node.searchableText;
      if (text == null) continue;
      for (final match in pattern.allMatches(text)) {
        matches._add(node.index, match.start);
      }
      if (stopwatch.elapsedMilliseconds >= _stepMilliseconds) {
        await Future<void>.delayed(Duration.zero);
        if (scanId != _scanId) return;
        stopwatch.reset();
      }
    }
    _isSearching = false;
    _setMatches(matches);
    notifyListeners();
  }

  void _setMatches(JsonMatches matches) {
    _matches = matches;
    _select(matches.count == 0 ? null : 0);
  }

  /// Changes whenever a match is selected, even if it is the same one again.
  @internal
  int get selectionId => _selectionId;
  int _selectionId = 0;

  @internal
  JsonNode? get currentNode => switch (_currentMatch) {
    final match? => _document?.nodes[_matches._nodes[match]],
    null => null,
  };

  /// The matches in [node] as offsets in its displayed text, or null if there
  /// are none.
  @internal
  ({List<int> starts, int length, int? current})? matchesIn(JsonNode node) {
    final first = _matches._firstFrom(node.index);
    final end = _matches._firstFrom(node.index + 1);
    if (first == end) return null;
    final offset = node.searchableTextOffset;
    final current = _currentMatch;
    return (
      starts: [for (var i = first; i < end; i++) _matches._starts[i] + offset],
      length: _matches.length,
      current: current != null && current >= first && current < end
          ? current - first
          : null,
    );
  }

  /// Makes [document] the one to search. Listeners are notified later, as this
  /// is called while building.
  @internal
  void attach(JsonDocument document) => _setDocument(document);

  /// Stops searching [document], unless another one was attached since.
  @internal
  void detach(JsonDocument document) {
    if (_document == document) _setDocument(null);
  }

  void _setDocument(JsonDocument? document) {
    if (_isDisposed) return;
    _document = document;
    _scanId++;
    _isSearching = false;
    // They refer to nodes of the previous document.
    _setMatches(JsonMatches(0));
    if (_query.isEmpty) return;
    scheduleMicrotask(() {
      if (!_isDisposed && _document == document) _startScan();
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _scanId++;
    super.dispose();
  }
}

/// The matches of a search in document order.
///
/// There can be as many as there are characters, so they are stored as plain
/// numbers.
class JsonMatches {
  JsonMatches(this.length);

  /// The length of every match.
  final int length;

  /// For each match, the index of its node, ascending.
  final List<int> _nodes = [];

  /// For each match, where it starts in [JsonNode.searchableText].
  final List<int> _starts = [];

  int get count => _nodes.length;

  void _add(int node, int start) {
    _nodes.add(node);
    _starts.add(start);
  }

  /// The first match in the node at [nodeIndex] or a later one.
  int _firstFrom(int nodeIndex) {
    var low = 0;
    var high = _nodes.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_nodes[middle] < nodeIndex) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }
}
