import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Paints a background behind parts of the text in [child].
///
/// The text itself is left alone, so changing the highlights never causes it to
/// be laid out again, however long it is.
class HighlightedText extends SingleChildRenderObjectWidget {
  const HighlightedText({
    super.key,
    required this.starts,
    required this.length,
    required this.color,
    required this.currentColor,
    this.current,
    required Widget super.child,
  });

  /// The text offsets where highlights start, ascending.
  final List<int> starts;

  /// The length of every highlight.
  final int length;

  /// Index in [starts] of the highlight painted with [currentColor].
  final int? current;

  final Color color;
  final Color currentColor;

  @override
  RenderHighlightedText createRenderObject(BuildContext context) =>
      RenderHighlightedText(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHighlightedText renderObject,
  ) {
    renderObject.widget = this;
  }
}

class RenderHighlightedText extends RenderProxyBox {
  RenderHighlightedText(this._widget);

  /// Limits the cost of a very long text full of matches.
  static const _maxPaintedHighlights = 500;

  /// The bounds of the current highlight inside [root], in its coordinates.
  static Rect? findCurrentMatch(RenderBox root) {
    final text = _findDescendant<RenderHighlightedText>(root);
    final bounds = text?._currentBounds;
    if (text == null || bounds == null) return null;
    return MatrixUtils.transformRect(text.getTransformTo(root), bounds);
  }

  static T? _findDescendant<T extends RenderObject>(RenderObject root) {
    if (root is T) return root;
    T? result;
    root.visitChildren((child) => result ??= _findDescendant<T>(child));
    return result;
  }

  HighlightedText _widget;
  set widget(HighlightedText value) {
    final old = _widget;
    _widget = value;
    if (old.length != value.length ||
        old.current != value.current ||
        old.color != value.color ||
        old.currentColor != value.currentColor ||
        !listEquals(old.starts, value.starts)) {
      markNeedsPaint();
    }
  }

  Rect? get _currentBounds {
    final current = _widget.current;
    final paragraph = _findDescendant<RenderParagraph>(child!);
    if (current == null || paragraph == null) return null;
    final boxes = _boxesOf(paragraph, current);
    if (boxes.isEmpty) return null;
    return boxes.first.toRect().shift(_originOf(paragraph));
  }

  Offset _originOf(RenderParagraph paragraph) =>
      paragraph.localToGlobal(Offset.zero, ancestor: this);

  List<TextBox> _boxesOf(RenderParagraph paragraph, int index) {
    final start = _widget.starts[index];
    return paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + _widget.length),
    );
  }

  /// The first highlight starting at [textOffset] or later.
  int _firstFrom(int textOffset) {
    final starts = _widget.starts;
    var low = 0;
    var high = starts.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (starts[middle] < textOffset) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_widget.starts.isNotEmpty) _paintHighlights(context, offset);
    super.paint(context, offset);
  }

  void _paintHighlights(PaintingContext context, Offset offset) {
    final paragraph = _findDescendant<RenderParagraph>(child!);
    if (paragraph == null) return;
    final visible = context.estimatedBounds
        .shift(-offset)
        .intersect(Offset.zero & size);
    if (visible.isEmpty) return;

    final origin = _originOf(paragraph);
    int textOffsetAt(Offset position) =>
        paragraph.getPositionForOffset(position - origin).offset;
    var first = _firstFrom(textOffsetAt(visible.topLeft) - _widget.length + 1);
    var end = _firstFrom(textOffsetAt(visible.bottomRight) + 1);

    final current = _widget.current;
    if (end - first > _maxPaintedHighlights) {
      if (current != null && current >= first && current < end) {
        first = math.max(first, current - _maxPaintedHighlights ~/ 2);
      }
      end = math.min(end, first + _maxPaintedHighlights);
    }

    final paint = Paint();
    for (var i = first; i < end; i++) {
      paint.color = i == current ? _widget.currentColor : _widget.color;
      for (final box in _boxesOf(paragraph, i)) {
        context.canvas.drawRRect(
          RRect.fromRectAndRadius(
            box.toRect().shift(origin + offset),
            const Radius.circular(2),
          ),
          paint,
        );
      }
    }
  }
}
