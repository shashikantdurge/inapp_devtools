import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'highlighted_text.dart';
import 'json_rows_view.dart';
import 'json_search.dart';
import 'json_tree_data.dart';
import 'theme_extension.dart';

typedef CopyContentCallback = void Function(String data);

void _defaultCopyContentCallback(String data) {
  Clipboard.setData(ClipboardData(text: data));
}

/// Displays JSON data as an expandable tree with syntax highlighting.
///
/// Use [PrettyJsonTheme] to customize colors.
///
/// Large documents are parsed in the background, showing a progress indicator
/// until they are ready.
///
/// Pass a [searchController] to search the document.
class PrettyJson extends StatefulWidget {
  const PrettyJson({
    required this.encodedJson,
    this.expanded = true,
    this.textStyle = const TextStyle(
      fontSize: 14.0,
      fontWeight: FontWeight.normal,
    ),
    this.expandDepth,
    this.verticalDetails = const ScrollableDetails.vertical(),
    this.horizontalDetails = const ScrollableDetails.horizontal(),
    this.copyContentCallback = _defaultCopyContentCallback,
    this.searchController,
    super.key,
  });

  /// The JSON data to display. Must be JSON-compatible (Map, List, String, num, bool, null).
  final String encodedJson;

  /// Whether the tree is expanded. Defaults to true.
  final bool expanded;

  final ScrollableDetails verticalDetails;
  final ScrollableDetails horizontalDetails;

  /// Text style applied to the tree content.
  final TextStyle textStyle;

  /// The depth to expand the tree. Defaults to null.
  /// If the [expanded] is set to false, this will be ignored.
  final int? expandDepth;

  /// A callback to copy the content
  final CopyContentCallback copyContentCallback;

  /// Searches this document, highlighting the matches and scrolling to the
  /// current one. Use it with a [PrettyJsonSearchBar] or your own controls.
  final PrettyJsonSearchController? searchController;

  @override
  State<PrettyJson> createState() => _PrettyJsonState();
}

class _PrettyJsonState extends State<PrettyJson> {
  static const double _indentationWidth = 32.0;
  static const double _padding = 2.0;
  static const double _expandIconSize = 30.0;
  static const Duration _toggleDuration = Duration(milliseconds: 150);

  /// JSON longer than this is parsed in an isolate to not block the UI.
  static const int _maxSyncParseLength = 50 * 1024;

  /// Escape sequences are not highlighted in strings longer than this, as each
  /// of them makes the text more expensive to lay out.
  static const int _maxHighlightedLength = 10 * 1000;

  static final RegExp _escapeSequence = RegExp(
    r'\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4})',
  );

  late double _rowHeight;
  late double _lineNumberWidth;
  late PrettyJsonTheme _jsonTheme;

  /// Null until the first document is parsed.
  JsonTree? _tree;
  JsonNode? _selectedNode;

  final GlobalKey _viewportKey = GlobalKey();

  /// The last [PrettyJsonSearchController.selectionId] that was scrolled to.
  int? _revealedSelectionId;

  /// Set if parsing in the background failed.
  (Object, StackTrace)? _parseError;

  /// Identifies the latest parse, to ignore the results of outdated ones.
  int _parseId = 0;

  @override
  void initState() {
    super.initState();
    widget.searchController?.addListener(_onSearchChanged);
    _parse();
  }

  @override
  void dispose() {
    _detachSearch(widget.searchController);
    super.dispose();
  }

  void _detachSearch(PrettyJsonSearchController? controller) {
    controller?.removeListener(_onSearchChanged);
    if (_tree?.document case final document?) controller?.detach(document);
  }

  void _onSearchChanged() {
    final tree = _tree;
    if (tree == null) return;
    setState(() {
      final search = widget.searchController!;
      final node = search.currentNode;
      if (node == null || search.selectionId == _revealedSelectionId) return;
      _revealedSelectionId = search.selectionId;
      tree.reveal(node);
      _scrollToCurrentMatch(tree, node);
    });
  }

  void _scrollToCurrentMatch(JsonTree tree, JsonNode node) {
    void afterLayout(void Function(RenderJsonRowsViewport, int row) scroll) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (!mounted || tree != _tree) return;
          final viewport = _viewportKey.currentContext?.findRenderObject();
          if (viewport is! RenderJsonRowsViewport) return;
          scroll(viewport, tree.rowsOf(node).start);
        })
        ..ensureVisualUpdate();
    }

    afterLayout((viewport, row) {
      viewport.revealRow(row);
      // Where the match is within the row is known once the row is laid out.
      afterLayout((viewport, row) => viewport.revealCurrentMatch(row));
    });
  }

  void _parse() {
    final parseId = ++_parseId;
    _parseError = null;
    if (widget.encodedJson.length <= _maxSyncParseLength) {
      _showDocument(JsonDocument.parse(widget.encodedJson));
      return;
    }
    compute(JsonDocument.parse, widget.encodedJson).then(
      (document) {
        if (!mounted || parseId != _parseId) return;
        setState(() => _showDocument(document));
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted || parseId != _parseId) return;
        setState(() => _parseError = (error, stackTrace));
      },
    );
  }

  void _showDocument(JsonDocument document) {
    _tree = JsonTree(
      document,
      expanded: widget.expanded,
      expandDepth: widget.expandDepth,
    );
    _selectedNode = null;
    widget.searchController?.attach(document);
    _updateMetrics();
  }

  void _updateMetrics() {
    final lineCount = _tree?.document.nodes.length ?? 0;
    final textSize = _calculateTextSize('$lineCount');
    _rowHeight = textSize.height + _padding * 2;
    _lineNumberWidth = textSize.width + _expandIconSize;
  }

  Size _calculateTextSize(String text) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: widget.textStyle.fontSize,
          fontWeight: widget.textStyle.fontWeight,
          fontFamily: widget.textStyle.fontFamily,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final size = textPainter.size * 1.2;
    textPainter.dispose();
    return size;
  }

  @override
  void didUpdateWidget(covariant PrettyJson oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchController != oldWidget.searchController) {
      _detachSearch(oldWidget.searchController);
      _revealedSelectionId = null;
      widget.searchController?.addListener(_onSearchChanged);
      if (_tree?.document case final document?) {
        widget.searchController?.attach(document);
      }
    }
    if (widget.textStyle != oldWidget.textStyle) {
      _updateMetrics();
    }
    if (widget.encodedJson != oldWidget.encodedJson) {
      _parse();
    } else if (widget.expanded != oldWidget.expanded ||
        widget.expandDepth != oldWidget.expandDepth) {
      _tree?.resetExpansion(
        expanded: widget.expanded,
        expandDepth: widget.expandDepth,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _jsonTheme = _getJsonTheme(context);
  }

  PrettyJsonTheme _getJsonTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<PrettyJsonTheme>() ??
        (theme.brightness == Brightness.dark
            ? PrettyJsonTheme.dark()
            : PrettyJsonTheme.light());
  }

  @override
  Widget build(BuildContext context) {
    if (_parseError case (final error, final stackTrace)) {
      Error.throwWithStackTrace(error, stackTrace);
    }
    final tree = _tree;
    if (tree == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final selectedNode = _selectedNode;
    return DefaultTextStyle(
      style: widget.textStyle,
      child: JsonRowsView(
        rowCount: tree.rowCount,
        rowExtent: _rowHeight,
        rowBuilder: (_, row) => _buildRow(tree, tree.nodeAt(row)),
        onRowLongPress: (row, position) =>
            _showJsonNodeContextMenu(tree, tree.nodeAt(row), position),
        highlightedRows: selectedNode == null
            ? null
            : tree.rowsOf(selectedNode),
        highlightColor: _jsonTheme.selectedRowColor,
        viewportKey: _viewportKey,
        verticalDetails: widget.verticalDetails,
        horizontalDetails: widget.horizontalDetails,
      ),
    );
  }

  void _toggle(JsonTree tree, JsonNode node) {
    if (!node.isExpandable) return;
    setState(() => tree.setExpanded(node, !tree.isExpanded(node)));
  }

  /// Places the menu at the top of the pressed row.
  RelativeRect _getMenuPosition(Offset globalPosition) {
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final width = (context.findRenderObject()! as RenderBox).size.width;
    return RelativeRect.fromRect(
      overlay.globalToLocal(globalPosition) & Size(width, _rowHeight),
      Offset.zero & overlay.size,
    );
  }

  /// Postman-inspired context menu.
  Future<void> _showJsonNodeContextMenu(
    JsonTree tree,
    JsonNode node,
    Offset globalPosition,
  ) async {
    final theme = Theme.of(context);
    final menuBg = theme.colorScheme.surface;
    final borderColor = theme.dividerColor;
    final textColor =
        theme.textTheme.bodyMedium?.color ?? theme.colorScheme.onSurface;
    final itemStyle = TextStyle(
      color: textColor,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.1,
    );

    final selectedNode = node.isClosingBracket ? node.parent! : node;
    setState(() {
      _selectedNode = selectedNode;
    });

    final optionItems = <PopupMenuEntry<String>>[
      PopupMenuItem<String>(
        value: 'copy_value',
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Text('Copy Value', style: itemStyle),
      ),
      if (selectedNode.key != null) ...[
        PopupMenuItem<String>(
          value: 'copy_name',
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('Copy Name', style: itemStyle),
        ),
        PopupMenuItem<String>(
          value: 'copy_property_path',
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('Copy property path', style: itemStyle),
        ),
      ],
      if (selectedNode.value is String) ...[
        PopupMenuItem<String>(
          value: 'copy_string_contents',
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('Copy string contents', style: itemStyle),
        ),
        PopupMenuItem<String>(
          value: 'copy_string_as_json_literal',
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('Copy string as JSON literal', style: itemStyle),
        ),
      ],
      if (selectedNode.isExpandable) ...[
        PopupMenuDivider(height: 2, indent: 8, endIndent: 8),
        PopupMenuItem<String>(
          value: 'expand_all',
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('Expand all', style: itemStyle),
        ),
        PopupMenuItem<String>(
          value: 'collapse_all',
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text('Collapse all', style: itemStyle),
        ),
      ],
    ];

    final selectedOption = await showMenu<String>(
      context: context,
      position: _getMenuPosition(globalPosition),
      color: menuBg,
      elevation: 12,
      clipBehavior: Clip.hardEdge,
      shadowColor: theme.shadowColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: borderColor),
      ),
      menuPadding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 168),
      items: optionItems,
    );
    if (!mounted) return;
    setState(() {
      _selectedNode = null;
    });
    if (selectedOption != null) {
      _performNodeAction(selectedOption, tree, selectedNode);
    }
  }

  void _performNodeAction(String action, JsonTree tree, JsonNode node) {
    switch (action) {
      case 'copy_name':
        widget.copyContentCallback(node.keyText!);
      case 'copy_value':
      case 'copy_string_contents':
        widget.copyContentCallback(node.copyableValue);
      case 'copy_property_path':
        widget.copyContentCallback(node.propertyPath!);
      case 'copy_string_as_json_literal':
        widget.copyContentCallback(node.literal);
      case 'expand_all':
        setState(() => tree.setAllExpanded(node, true));
      case 'collapse_all':
        setState(() => tree.setAllExpanded(node, false));
      default:
        throw UnimplementedError('Action $action is not implemented');
    }
  }

  Widget _buildRow(JsonTree tree, JsonNode node) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildLineNumberColumn(tree, node),
        const SizedBox(width: 4),
        // Indentation dividers
        for (int i = 0; i < node.depth; i++) ...[
          const VerticalDivider(width: 1, thickness: 0.5),
          const SizedBox(width: _indentationWidth),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(0, _padding, _padding, _padding),
          child: _buildNodeContent(tree, node),
        ),
      ],
    );
  }

  Widget _buildLineNumberColumn(JsonTree tree, JsonNode node) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggle(tree, node),
      child: ColoredBox(
        color: _jsonTheme.lineNumberBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.all(_padding),
          child: SizedBox(
            width: _lineNumberWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  '${node.lineNumber}',
                  style: TextStyle(color: _jsonTheme.lineNumberTextColor),
                ),
                SizedBox.square(
                  dimension: _expandIconSize,
                  child: node.isExpandable
                      ? _buildExpandIcon(tree, node)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpandIcon(JsonTree tree, JsonNode node) {
    return AnimatedRotation(
      key: ValueKey<int>(node.lineNumber),
      turns: tree.isExpanded(node) ? 0.25 : 0.0,
      duration: _toggleDuration,
      child: Icon(
        const IconData(0x25BA),
        size: 14,
        color: _jsonTheme.dropdownIconColor,
      ),
    );
  }

  Widget _buildNodeContent(JsonTree tree, JsonNode node) {
    final bracketStyle = TextStyle(color: _jsonTheme.bracketColor);
    if (node.isClosingBracket) {
      return Text(node.closingBracket, style: bracketStyle);
    }

    final isContainer = node.value is Map || node.value is List;
    final matches = widget.searchController?.matchesIn(node);
    final text = HighlightedText(
      starts: matches?.starts ?? const [],
      length: matches?.length ?? 0,
      current: matches?.current,
      color: _jsonTheme.searchMatchColor,
      currentColor: _jsonTheme.currentSearchMatchColor,
      child: Text.rich(
        TextSpan(
          children: [
            if (node.keyText case final key?) ...[
              TextSpan(
                text: key,
                style: TextStyle(
                  color: node.isListItem
                      ? _jsonTheme.listIndexColor
                      : _jsonTheme.keyColor,
                ),
              ),
              TextSpan(
                text: JsonNode.keySeparator,
                style: TextStyle(color: _jsonTheme.colonColor),
              ),
            ],
            if (isContainer)
              TextSpan(text: node.openingBracket, style: bracketStyle)
            else
              _buildPrimitiveSpan(node),
          ],
        ),
      ),
    );
    if (!isContainer || tree.isExpanded(node)) return text;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        text,
        GestureDetector(
          onTap: () => _toggle(tree, node),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Text(
                node.preview,
                style: TextStyle(
                  color: _jsonTheme.collapsedValueTextColor,
                  backgroundColor: _jsonTheme.collapsedValueBackgroundColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        Text(node.closingBracket, style: bracketStyle),
      ],
    );
  }

  TextSpan _buildPrimitiveSpan(JsonNode node) {
    final literal = node.literal;
    final style = TextStyle(
      color: switch (node.value) {
        String() => _jsonTheme.stringColor,
        num() => _jsonTheme.numberColor,
        bool() => _jsonTheme.booleanColor,
        _ => _jsonTheme.nullColor,
      },
    );
    if (node.value is! String || literal.length > _maxHighlightedLength) {
      return TextSpan(text: literal, style: style);
    }

    final spans = <TextSpan>[];
    final specialStyle = TextStyle(color: _jsonTheme.specialCharColor);
    literal.splitMapJoin(
      _escapeSequence,
      onMatch: (match) {
        spans.add(TextSpan(text: match[0], style: specialStyle));
        return '';
      },
      onNonMatch: (text) {
        if (text.isNotEmpty) spans.add(TextSpan(text: text));
        return '';
      },
    );
    return TextSpan(style: style, children: spans);
  }
}
