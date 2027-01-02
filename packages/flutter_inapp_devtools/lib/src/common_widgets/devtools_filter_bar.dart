import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

/// Horizontally scrollable, left-aligned row of filter controls.
class DevToolsFilterBar<F> extends StatelessWidget {
  const DevToolsFilterBar({
    super.key,
    required this.filters,
    required this.isSelected,
    required this.onToggle,
    required this.labelOf,
    required this.groupOf,
  });

  final List<F> filters;
  final bool Function(F filter) isSelected;
  final ValueChanged<F> onToggle;
  final String Function(F filter) labelOf;
  final String? Function(F filter) groupOf;

  static const _controlHeight = 30.0;
  static const _maxLabelWidth = 160.0;

  @override
  Widget build(BuildContext context) {
    // A filter without a group is its own key, so it gets its own control.
    final controls = filters
        .groupListsBy<Object>((filter) => groupOf(filter) ?? filter as Object)
        .values;
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          spacing: 8,
          children: [
            for (final group in controls) _buildControl(context, group),
          ],
        ),
      ),
    );
  }

  /// A single outlined control. Grouped filters are joined inside one outline
  /// and separated by dividers.
  Widget _buildControl(BuildContext context, List<F> filters) {
    final theme = Theme.of(context);
    final outline = theme.colorScheme.outline;
    return Material(
      color: theme.chipTheme.backgroundColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, filter) in filters.indexed) ...[
            if (index > 0)
              Container(width: 1, height: _controlHeight, color: outline),
            _buildSegment(context, filter, isGrouped: filters.length > 1),
          ],
        ],
      ),
    );
  }

  /// Selection only changes colors, never the size, so neighbours don't move.
  Widget _buildSegment(
    BuildContext context,
    F filter, {
    required bool isGrouped,
  }) {
    final theme = Theme.of(context);
    final selected = isSelected(filter);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: isGrouped,
      child: Ink(
        height: _controlHeight,
        color: selected ? theme.chipTheme.selectedColor : null,
        child: InkWell(
          onTap: () => onToggle(filter),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              widthFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxLabelWidth),
                child: Text(
                  labelOf(filter),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.chipTheme.labelStyle?.copyWith(
                    color: selected ? theme.colorScheme.primary : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
