import 'package:flutter/foundation.dart' show immutable;
import 'package:logging/logging.dart';

import '../common_widgets/devtools_filter_selection.dart';

typedef LogRecordFilterPredicate = bool Function(LogRecord record);

const _loggingLevelGroup = 'Level';

/// Levels offered as built-in LoggingTool filters, from finest to most severe.
const loggingFilterLevels = [
  Level.FINEST,
  Level.FINER,
  Level.FINE,
  Level.CONFIG,
  Level.INFO,
  Level.WARNING,
  Level.SEVERE,
  Level.SHOUT,
];

/// Filters available in every LoggingTool. All of them start deselected.
final List<LogRecordFilter> defaultLoggingFilters = List.unmodifiable([
  for (final level in loggingFilterLevels)
    LogRecordFilter.level(level, enabled: false),
]);

/// Controls which records are listed in the LoggingTool.
///
/// A record is listed only when it matches every selected filter.
///
/// * [label] - Text shown on the filter control. The built-in filters default
///   to the level name, for example `INFO`.
/// * [group] - Filters sharing a group are shown as one joined control in which
///   at most one can be selected. Filters without a group toggle independently.
/// * [enabled] - Whether the filter is selected initially. If several filters
///   of a group are enabled, the first one is selected.
///
/// [group] and [label] together identify a filter. When two filters share both,
/// the later one replaces the earlier one.
@immutable
final class LogRecordFilter implements DevToolsFilterOption {
  /// Lists the records for which [predicate] returns true.
  LogRecordFilter.custom({
    required this.label,
    required this.predicate,
    this.enabled = true,
    String? group,
  }) : group = (group?.isEmpty ?? true) ? null : group;

  /// Lists records whose [Level] is exactly [level].
  factory LogRecordFilter.level(Level level, {bool enabled = true}) =>
      LogRecordFilter.custom(
        label: level.name,
        group: _loggingLevelGroup,
        enabled: enabled,
        predicate: (record) => record.level == level,
      );

  @override
  final String label;
  @override
  final String? group;
  @override
  final bool enabled;
  final LogRecordFilterPredicate predicate;

  bool matches(LogRecord record) => predicate(record);

  @override
  DevToolsFilterId get id => (group: group, label: label);
}

/// The available logging [filters] and which of them are selected.
typedef LoggingFilterSelection = DevToolsFilterSelection<LogRecordFilter>;

/// Whether [record] matches every selected filter.
extension LoggingFilterSelectionMatches on LoggingFilterSelection {
  bool matches(LogRecord record) =>
      filters.every((filter) => !isSelected(filter) || filter.matches(record));
}
