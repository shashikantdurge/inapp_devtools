import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

typedef RowRange = ({int start, int end});

/// Called with the pressed row and the global position at the top of that row,
/// horizontally aligned with the pointer.
typedef RowLongPressCallback = void Function(int row, Offset globalPosition);

/// Rows of equal height that scroll in both directions.
///
/// Every row's position follows from its index, so the cost of a layout depends
/// on the number of rows on screen and not on [rowCount].
class JsonRowsView extends TwoDimensionalScrollView {
  JsonRowsView({
    super.key,
    required this.rowCount,
    required this.rowExtent,
    required IndexedWidgetBuilder rowBuilder,
    required this.onRowLongPress,
    required this.highlightColor,
    this.highlightedRows,
    super.verticalDetails,
    super.horizontalDetails,
  }) : assert(
         verticalDetails.direction == AxisDirection.down &&
             horizontalDetails.direction == AxisDirection.right,
       ),
       super(
         delegate: TwoDimensionalChildBuilderDelegate(
           maxXIndex: 0,
           maxYIndex: rowCount - 1,
           addAutomaticKeepAlives: false,
           builder: (context, vicinity) => rowBuilder(context, vicinity.yIndex),
         ),
       );

  final int rowCount;
  final double rowExtent;
  final RowLongPressCallback onRowLongPress;

  /// Rows painted with [highlightColor] across the full width.
  final RowRange? highlightedRows;
  final Color highlightColor;

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset verticalOffset,
    ViewportOffset horizontalOffset,
  ) {
    return _JsonRowsViewport(
      view: this,
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalDetails.direction,
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalDetails.direction,
      delegate: delegate,
      mainAxis: mainAxis,
      clipBehavior: clipBehavior,
    );
  }
}

class _JsonRowsViewport extends TwoDimensionalViewport {
  const _JsonRowsViewport({
    required this.view,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.delegate,
    required super.mainAxis,
    required super.clipBehavior,
  });

  final JsonRowsView view;

  @override
  _RenderJsonRowsViewport createRenderObject(BuildContext context) {
    return _RenderJsonRowsViewport(
      view: view,
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalAxisDirection,
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalAxisDirection,
      delegate: delegate,
      mainAxis: mainAxis,
      childManager: context as TwoDimensionalChildManager,
      clipBehavior: clipBehavior,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderJsonRowsViewport renderObject,
  ) {
    renderObject
      ..view = view
      ..verticalOffset = verticalOffset
      ..verticalAxisDirection = verticalAxisDirection
      ..horizontalOffset = horizontalOffset
      ..horizontalAxisDirection = horizontalAxisDirection
      ..delegate = delegate
      ..mainAxis = mainAxis
      ..clipBehavior = clipBehavior;
  }
}

class _RenderJsonRowsViewport extends RenderTwoDimensionalViewport {
  _RenderJsonRowsViewport({
    required JsonRowsView view,
    required super.verticalOffset,
    required super.verticalAxisDirection,
    required super.horizontalOffset,
    required super.horizontalAxisDirection,
    required super.delegate,
    required super.mainAxis,
    required super.childManager,
    required super.clipBehavior,
  }) : _view = view;

  /// How far beyond the visible area rows are built, for smooth scrolling.
  static const _cacheExtent = RenderAbstractViewport.defaultCacheExtent;

  late final LongPressGestureRecognizer _longPress = LongPressGestureRecognizer(
    debugOwner: this,
    duration: const Duration(milliseconds: 300),
  )..onLongPressStart = _handleLongPress;

  /// The widest row laid out since the rows last changed.
  double _contentWidth = 0;

  JsonRowsView _view;
  set view(JsonRowsView value) {
    if (_view.rowCount != value.rowCount ||
        _view.rowExtent != value.rowExtent) {
      _contentWidth = 0;
    }
    _view = value;
    markNeedsLayout();
    markNeedsPaint();
  }

  @override
  void layoutChildSequence() {
    final rowExtent = _view.rowExtent;
    final lastRow = _view.rowCount - 1;

    // Applied first, as this moves the offset if the content became shorter.
    verticalOffset.applyContentDimensions(
      0,
      math.max(0, _view.rowCount * rowExtent - viewportDimension.height),
    );

    final top = verticalOffset.pixels - _cacheExtent;
    final bottom =
        verticalOffset.pixels + viewportDimension.height + _cacheExtent;
    final first = (top / rowExtent).floor().clamp(0, lastRow);
    final last = (bottom / rowExtent).floor().clamp(0, lastRow);

    final rows = <(int, RenderBox)>[];
    for (var row = first; row <= last; row++) {
      final child = buildOrObtainChildFor(
        ChildVicinity(xIndex: 0, yIndex: row),
      )!;
      child.layout(
        BoxConstraints.tightFor(height: rowExtent),
        parentUsesSize: true,
      );
      _contentWidth = math.max(_contentWidth, child.size.width);
      rows.add((row, child));
    }

    // Also may move the offset, so rows are positioned afterwards.
    horizontalOffset.applyContentDimensions(
      0,
      math.max(0, _contentWidth - viewportDimension.width),
    );
    for (final (row, child) in rows) {
      parentDataOf(child).layoutOffset = Offset(
        -horizontalOffset.pixels,
        row * rowExtent - verticalOffset.pixels,
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_view.highlightedRows case final rows?) {
      final rect = Rect.fromLTRB(
        0,
        rows.start * _view.rowExtent - verticalOffset.pixels,
        size.width,
        rows.end * _view.rowExtent - verticalOffset.pixels,
      ).intersect(Offset.zero & size);
      if (!rect.isEmpty) {
        context.canvas.drawRect(
          rect.shift(offset),
          Paint()..color = _view.highlightColor,
        );
      }
    }
    super.paint(context, offset);
  }

  // Presses count for the whole width of a row, not only for its content.
  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent) _longPress.addPointer(event);
  }

  void _handleLongPress(LongPressStartDetails details) {
    final position = globalToLocal(details.globalPosition);
    final row = ((position.dy + verticalOffset.pixels) / _view.rowExtent)
        .floor();
    if (row < 0 || row >= _view.rowCount) return;
    final rowTop = row * _view.rowExtent - verticalOffset.pixels;
    _view.onRowLongPress(row, localToGlobal(Offset(position.dx, rowTop)));
  }

  @override
  void dispose() {
    _longPress.dispose();
    super.dispose();
  }
}
