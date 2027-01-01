import 'dart:convert';
import 'dart:typed_data';

/// One line of the fully expanded JSON document.
///
/// Texts are computed on demand, so a node costs little until its row is shown.
class JsonNode {
  JsonNode._({
    required this.index,
    required this.depth,
    required this.value,
    this.key,
    this.parent,
    this.isClosingBracket = false,
  }) : end = index + 1;

  static const _previewLength = 200;

  /// Displayed between a key and its value.
  static const keySeparator = ' : ';

  /// Position in [JsonDocument.nodes].
  final int index;

  /// Index after the last line of this value. A container's lines, including its
  /// closing bracket, are `index..<end`.
  int end;

  final int depth;
  final JsonNode? parent;

  /// The property name, the array index, or null for the root and brackets.
  final Object? key;

  /// The decoded value. A closing bracket refers to its container's value.
  final Object? value;

  final bool isClosingBracket;

  int get lineNumber => index + 1;

  /// Whether this is an array or object that has children.
  bool get isExpandable => end > index + 1;

  bool get isListItem => key is int;

  /// The key as displayed: `"name"` for properties and `[0]` for array items.
  String? get keyText => switch (key) {
    null => null,
    final int index => '[$index]',
    final key => jsonEncode(key),
  };

  String get openingBracket => value is List ? '[' : '{';
  String get closingBracket => value is List ? ']' : '}';

  /// The JSON literal of a primitive value, quoted and escaped for strings.
  String get literal => value is String ? jsonEncode(value) : '$value';

  /// The part of the displayed text that can be searched: the property name and
  /// the literal of a primitive value. Null if there is neither.
  ///
  /// Array indices are left out, as they would match almost any number.
  String? get searchableText {
    if (isClosingBracket) return null;
    final name = isListItem ? null : keyText;
    if (value is Map || value is List) return name;
    return name == null ? literal : '$name$keySeparator$literal';
  }

  /// Where [searchableText] starts in the displayed text.
  int get searchableTextOffset =>
      isListItem ? keyText!.length + keySeparator.length : 0;

  /// The start of a container's content, shown while it is collapsed.
  String get preview {
    final buffer = StringBuffer();
    _writePreview(value, buffer, isRoot: true);
    return buffer.toString();
  }

  /// The text to copy: strings unquoted, containers as indented JSON.
  String get copyableValue => switch (value) {
    final String value => value,
    Map() || List() => const JsonEncoder.withIndent('\t').convert(value),
    _ => '$value',
  };

  /// For example `["users"][0]["name"]`, or null for the root.
  String? get propertyPath {
    if (key == null) return null;
    final path = <String>[];
    for (
      JsonNode? node = this;
      node != null && node.key != null;
      node = node.parent
    ) {
      path.add(node.isListItem ? node.keyText! : '[${node.keyText}]');
    }
    return path.reversed.join();
  }

  /// Stops once the buffer has [_previewLength] characters, so the cost doesn't
  /// depend on the size of [value].
  static void _writePreview(
    Object? value,
    StringBuffer buffer, {
    bool isRoot = false,
  }) {
    void writeAll<T>(Iterable<T> items, void Function(T item) write) {
      var isFirst = true;
      for (final item in items) {
        if (buffer.length >= _previewLength) return;
        if (!isFirst) buffer.write(', ');
        isFirst = false;
        write(item);
      }
    }

    void writeText(String text) => buffer.write(
      text.length > _previewLength ? text.substring(0, _previewLength) : text,
    );

    switch (value) {
      case Map():
        if (!isRoot) buffer.write('{');
        writeAll(value.entries, (entry) {
          writeText('${entry.key}');
          buffer.write(': ');
          _writePreview(entry.value, buffer);
        });
        if (!isRoot) buffer.write('}');
      case List():
        if (!isRoot) buffer.write('[');
        writeAll(value, (item) => _writePreview(item, buffer));
        if (!isRoot) buffer.write(']');
      default:
        writeText('$value');
    }
  }
}

/// A parsed JSON document as a flat list of lines in document order.
///
/// It holds no UI state, so it can be created, and scanned, in an isolate.
class JsonDocument {
  JsonDocument._(this.nodes);

  /// Throws a [FormatException] if [encodedJson] is malformed.
  factory JsonDocument.parse(String encodedJson) {
    final nodes = <JsonNode>[];

    void add(Object? value, {Object? key, JsonNode? parent, int depth = 0}) {
      final node = JsonNode._(
        index: nodes.length,
        depth: depth,
        value: value,
        key: key,
        parent: parent,
      );
      nodes.add(node);
      switch (value) {
        case Map():
          value.forEach((key, child) {
            add(child, key: key, parent: node, depth: depth + 1);
          });
        case List():
          for (var i = 0; i < value.length; i++) {
            add(value[i], key: i, parent: node, depth: depth + 1);
          }
      }
      if (nodes.length > node.index + 1) {
        nodes.add(
          JsonNode._(
            index: nodes.length,
            depth: depth,
            value: value,
            parent: node,
            isClosingBracket: true,
          ),
        );
        node.end = nodes.length;
      }
    }

    add(jsonDecode(encodedJson));
    return JsonDocument._(nodes);
  }

  final List<JsonNode> nodes;
}

/// Tracks which nodes of [document] are expanded, and maps rows to nodes.
class JsonTree {
  JsonTree(this.document, {bool expanded = true, int? expandDepth})
    : _expanded = Uint8List(document.nodes.length),
      _rows = Int32List(document.nodes.length) {
    resetExpansion(expanded: expanded, expandDepth: expandDepth);
  }

  final JsonDocument document;

  /// 1 for each expanded node, by [JsonNode.index].
  final Uint8List _expanded;

  /// The node index of each visible row, ascending. Only the first [rowCount]
  /// entries are in use.
  final Int32List _rows;

  int get rowCount => _rowCount;
  int _rowCount = 0;

  JsonNode nodeAt(int row) => document.nodes[_rows[row]];

  bool isExpanded(JsonNode node) =>
      node.isExpandable && _expanded[node.index] == 1;

  void setExpanded(JsonNode node, bool expanded) {
    _expanded[node.index] = expanded ? 1 : 0;
    _updateRows();
  }

  /// Expands the nodes containing [node], so that it has a row.
  void reveal(JsonNode node) {
    var hasChanged = false;
    for (var parent = node.parent; parent != null; parent = parent.parent) {
      if (_expanded[parent.index] == 1) continue;
      _expanded[parent.index] = 1;
      hasChanged = true;
    }
    if (hasChanged) _updateRows();
  }

  /// Expands or collapses [node] and everything inside it.
  void setAllExpanded(JsonNode node, bool expanded) {
    _expanded.fillRange(node.index, node.end, expanded ? 1 : 0);
    _updateRows();
  }

  /// Expands the nodes above [expandDepth], or all of them if it is null.
  void resetExpansion({required bool expanded, int? expandDepth}) {
    for (final node in document.nodes) {
      final expand =
          expanded && (expandDepth == null || node.depth < expandDepth);
      _expanded[node.index] = expand ? 1 : 0;
    }
    _updateRows();
  }

  /// The visible rows showing [node] and its content.
  ({int start, int end}) rowsOf(JsonNode node) =>
      (start: _firstRowFrom(node.index), end: _firstRowFrom(node.end));

  /// The first visible row showing the node at [nodeIndex] or a later one.
  int _firstRowFrom(int nodeIndex) {
    var low = 0;
    var high = _rowCount;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_rows[middle] < nodeIndex) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  void _updateRows() {
    final nodes = document.nodes;
    var count = 0;
    var index = 0;
    while (index < nodes.length) {
      _rows[count++] = index;
      // Skips everything inside a collapsed node.
      index = _expanded[index] == 1 ? index + 1 : nodes[index].end;
    }
    _rowCount = count;
  }
}
