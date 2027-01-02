import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../inapp_devtool/theme.dart';
import 'data_preview_search.dart';

/// The text field of a [DataPreviewSearch], with buttons to go through the
/// matches and to close it.
class DataPreviewSearchBar extends StatefulWidget {
  const DataPreviewSearchBar({
    super.key,
    required this.search,
    required this.focusNode,
    required this.onClose,
  });

  static const double height = 44;

  final DataPreviewSearch search;
  final FocusNode focusNode;
  final VoidCallback onClose;

  @override
  State<DataPreviewSearchBar> createState() => _DataPreviewSearchBarState();
}

class _DataPreviewSearchBarState extends State<DataPreviewSearchBar> {
  /// Waits for a pause in typing before searching.
  static const _typingPause = Duration(milliseconds: 200);

  late final TextEditingController _textController = TextEditingController(
    text: widget.search.query,
  );
  Timer? _searchTimer;

  @override
  void dispose() {
    _searchTimer?.cancel();
    _textController.dispose();
    super.dispose();
  }

  void _onTextChanged(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(
      text.isEmpty ? Duration.zero : _typingPause,
      () => widget.search.search(text),
    );
  }

  /// Moves to the next match, searching first if the query is still waiting.
  void _onNext() {
    _searchTimer?.cancel();
    if (_textController.text != widget.search.query) {
      widget.search.search(_textController.text);
    } else {
      widget.search.next();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = InAppDevToolsTheme.of(context);
    // Each keystroke asks ancestor scroll views to reveal the caret. The bar is
    // already on screen, and that request would otherwise scroll the body.
    return _KeepAncestorScroll(
      child: Material(
        color: theme.appBarBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  focusNode: widget.focusNode,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Search',
                    isDense: true,
                    contentPadding: EdgeInsets.all(8),
                  ),
                  onChanged: _onTextChanged,
                  onEditingComplete: _onNext,
                ),
              ),
              ListenableBuilder(
                listenable: widget.search,
                builder: (context, _) {
                  final search = widget.search;
                  final hasMatches = search.matchCount > 0;
                  final position = (search.currentMatch ?? -1) + 1;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (search.query.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            '$position/${search.matchCount}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      _buildButton(
                        tooltip: 'Previous match',
                        icon: Icons.keyboard_arrow_up,
                        onPressed: hasMatches ? search.previous : null,
                      ),
                      _buildButton(
                        tooltip: 'Next match',
                        icon: Icons.keyboard_arrow_down,
                        onPressed: hasMatches ? search.next : null,
                      ),
                    ],
                  );
                },
              ),
              _buildButton(
                tooltip: 'Close search',
                icon: Icons.close,
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(icon),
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
