import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'json_search.dart';

/// A text field with buttons to go through the matches of a
/// [PrettyJsonSearchController].
///
/// ```dart
/// Column(
///   children: [
///     PrettyJsonSearchBar(controller: searchController),
///     Expanded(
///       child: PrettyJson(
///         encodedJson: json,
///         searchController: searchController,
///       ),
///     ),
///   ],
/// )
/// ```
class PrettyJsonSearchBar extends StatefulWidget {
  const PrettyJsonSearchBar({
    required this.controller,
    this.onClose,
    this.autofocus = false,
    this.hintText = 'Search',
    super.key,
  });

  final PrettyJsonSearchController controller;

  /// Called after the search is cleared by the close button. The button is
  /// hidden if this is null.
  final VoidCallback? onClose;

  final bool autofocus;
  final String hintText;

  @override
  State<PrettyJsonSearchBar> createState() => _PrettyJsonSearchBarState();
}

class _PrettyJsonSearchBarState extends State<PrettyJsonSearchBar> {
  /// Waits for a pause in typing before searching.
  static const _typingPause = Duration(milliseconds: 200);

  late final TextEditingController _textController = TextEditingController(
    text: widget.controller.query,
  );
  final FocusNode _focusNode = FocusNode();
  Timer? _searchTimer;

  @override
  void dispose() {
    _searchTimer?.cancel();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(
      text.isEmpty ? Duration.zero : _typingPause,
      () => widget.controller.search(text),
    );
  }

  /// Moves to the next match, searching first if the query is still waiting.
  void _onNext() {
    _searchTimer?.cancel();
    if (_textController.text != widget.controller.query) {
      widget.controller.search(_textController.text);
    } else {
      widget.controller.next();
    }
  }

  void _close() {
    _searchTimer?.cancel();
    _textController.clear();
    widget.controller.clear();
    widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    // Each keystroke asks ancestor scroll views to reveal the caret. The bar is
    // already on screen, and that request would otherwise scroll the document.
    return _KeepAncestorScroll(
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final controller = widget.controller;
          final hasMatches = controller.matchCount > 0;
          final position = (controller.currentMatch ?? -1) + 1;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    focusNode: _focusNode,
                    autofocus: widget.autofocus,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: widget.hintText,
                      isDense: true,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.all(8),
                    ),
                    onChanged: _onTextChanged,
                    onEditingComplete: _onNext,
                  ),
                ),
                const SizedBox(width: 8),
                if (controller.query.isNotEmpty)
                  Text(
                    '$position/${controller.matchCount}',
                    style: const TextStyle(fontSize: 12),
                  ),
                IconButton(
                  tooltip: 'Previous match',
                  onPressed: hasMatches ? controller.previous : null,
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
                IconButton(
                  tooltip: 'Next match',
                  onPressed: hasMatches ? controller.next : null,
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
                if (widget.onClose != null)
                  IconButton(
                    tooltip: 'Close search',
                    onPressed: _close,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Absorbs [RenderObject.showOnScreen] so typing does not scroll ancestors.
class _KeepAncestorScroll extends SingleChildRenderObjectWidget {
  const _KeepAncestorScroll({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeepAncestorScroll();
}

class _RenderKeepAncestorScroll extends RenderProxyBox {
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {}
}
