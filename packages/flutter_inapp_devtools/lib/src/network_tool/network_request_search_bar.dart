import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../inapp_devtool/theme.dart';

/// Search field for the request list, with the number of matching requests and
/// a button to close it.
class NetworkRequestSearchBar extends StatefulWidget {
  const NetworkRequestSearchBar({
    super.key,
    required this.query,
    required this.matchCount,
    required this.focusNode,
    required this.onChanged,
    required this.onClose,
  });

  final String query;
  final int matchCount;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  State<NetworkRequestSearchBar> createState() =>
      _NetworkRequestSearchBarState();
}

class _NetworkRequestSearchBarState extends State<NetworkRequestSearchBar> {
  late final TextEditingController _textController = TextEditingController(
    text: widget.query,
  );

  @override
  void didUpdateWidget(covariant NetworkRequestSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _textController.text) {
      _textController.text = widget.query;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = InAppDevToolsTheme.of(context);
    // The bar is already on screen. Revealing the caret must not scroll the list.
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
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Search',
                    isDense: true,
                    contentPadding: EdgeInsets.all(8),
                  ),
                  onChanged: widget.onChanged,
                  onEditingComplete: widget.focusNode.unfocus,
                ),
              ),
              if (widget.query.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    widget.matchCount == 1
                        ? '1 request'
                        : '${widget.matchCount} requests',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              IconButton(
                tooltip: 'Close search',
                visualDensity: VisualDensity.compact,
                onPressed: widget.onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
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
