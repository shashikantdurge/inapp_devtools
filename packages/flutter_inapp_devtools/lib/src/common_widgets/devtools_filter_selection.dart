import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show immutable;

/// Identity of a filter control. [group] and [label] together identify a filter.
typedef DevToolsFilterId = ({String? group, String label});

/// A filter that can be shown in [DevToolsFilterBar] and selected or cleared.
abstract interface class DevToolsFilterOption {
  String get label;
  String? get group;
  bool get enabled;
  DevToolsFilterId get id;
}

/// The available [filters] and which of them are selected.
///
/// Immutable: [toggle] and [withFilters] return a new selection. At most one
/// filter per group is ever selected.
@immutable
class DevToolsFilterSelection<F extends DevToolsFilterOption> {
  const DevToolsFilterSelection._(this.filters, this._selectedIds);

  /// Selects the filters that are [DevToolsFilterOption.enabled].
  factory DevToolsFilterSelection.initial(Iterable<F> filters) =>
      DevToolsFilterSelection<F>._(const [], {}).withFilters(filters);

  final List<F> filters;
  final Set<DevToolsFilterId> _selectedIds;

  bool get hasSelection => _selectedIds.isNotEmpty;

  bool isSelected(F filter) => _selectedIds.contains(filter.id);

  /// Whether [other] offers the same filters, regardless of what is selected.
  bool hasSameFilters(DevToolsFilterSelection<F> other) =>
      const IterableEquality<DevToolsFilterId>().equals(
        filters.map((filter) => filter.id),
        other.filters.map((filter) => filter.id),
      );

  /// Selects or deselects [filter], deselecting the others in its group.
  DevToolsFilterSelection<F> toggle(F filter) {
    final selectedIds = {..._selectedIds};
    if (!selectedIds.remove(filter.id)) {
      if (filter.group case final group?) {
        selectedIds.removeWhere((id) => id.group == group);
      }
      selectedIds.add(filter.id);
    }
    return DevToolsFilterSelection<F>._(filters, selectedIds);
  }

  /// Replaces [filters], keeping the current choice for those already known.
  DevToolsFilterSelection<F> withFilters(Iterable<F> filters) {
    final filtersById = {for (final filter in filters) filter.id: filter};
    final knownIds = {for (final filter in this.filters) filter.id};

    final selectedIds = <DevToolsFilterId>{};
    final groupsWithSelection = <String>{};
    // Existing choices come first so they win over newly added filters.
    for (final id in [
      ...filtersById.keys.where(_selectedIds.contains),
      for (final MapEntry(key: id, value: filter) in filtersById.entries)
        if (filter.enabled && !knownIds.contains(id)) id,
    ]) {
      final group = id.group;
      if (group == null || groupsWithSelection.add(group)) {
        selectedIds.add(id);
      }
    }
    return DevToolsFilterSelection<F>._(
      List.unmodifiable(filtersById.values),
      selectedIds,
    );
  }
}
