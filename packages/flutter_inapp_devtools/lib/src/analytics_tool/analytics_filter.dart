import 'package:flutter/foundation.dart' show immutable;

import '../common_widgets/devtools_filter_selection.dart';
import 'analytics_profile_data.dart';

typedef AnalyticsProfileDataFilterPredicate =
    bool Function(AnalyticsProfileData profileData);

const _analyticsTypeGroup = 'Type';

/// Filters available in every AnalyticsTool. All of them start deselected.
final List<AnalyticsProfileDataFilter> defaultAnalyticsFilters =
    List.unmodifiable([
      AnalyticsProfileDataFilter.events(enabled: false),
      AnalyticsProfileDataFilter.screenViews(enabled: false),
      AnalyticsProfileDataFilter.userProperties(enabled: false),
      AnalyticsProfileDataFilter.globalParameters(enabled: false),
      AnalyticsProfileDataFilter.userIds(enabled: false),
    ]);

/// Controls which entries are listed in the AnalyticsTool.
///
/// An entry is listed only when it matches every selected filter.
///
/// * [label] - Text shown on the filter control.
/// * [group] - Filters sharing a group are shown as one joined control in which
///   at most one can be selected. Filters without a group toggle independently.
/// * [enabled] - Whether the filter is selected initially. If several filters
///   of a group are enabled, the first one is selected.
///
/// [group] and [label] together identify a filter. When two filters share both,
/// the later one replaces the earlier one.
@immutable
final class AnalyticsProfileDataFilter implements DevToolsFilterOption {
  /// Lists the entries for which [predicate] returns true.
  AnalyticsProfileDataFilter.custom({
    required this.label,
    required this.predicate,
    this.enabled = true,
    String? group,
  }) : group = (group?.isEmpty ?? true) ? null : group;

  factory AnalyticsProfileDataFilter.events({bool enabled = true}) =>
      AnalyticsProfileDataFilter.custom(
        label: 'Event',
        group: _analyticsTypeGroup,
        enabled: enabled,
        predicate: (data) => data is Event,
      );

  factory AnalyticsProfileDataFilter.screenViews({bool enabled = true}) =>
      AnalyticsProfileDataFilter.custom(
        label: 'Screen view',
        group: _analyticsTypeGroup,
        enabled: enabled,
        predicate: (data) => data is ScreenView,
      );

  factory AnalyticsProfileDataFilter.userProperties({bool enabled = true}) =>
      AnalyticsProfileDataFilter.custom(
        label: 'User property',
        group: _analyticsTypeGroup,
        enabled: enabled,
        predicate: (data) => data is UserProperty,
      );

  factory AnalyticsProfileDataFilter.globalParameters({bool enabled = true}) =>
      AnalyticsProfileDataFilter.custom(
        label: 'Global params',
        group: _analyticsTypeGroup,
        enabled: enabled,
        predicate: (data) => data is GlobalParameters,
      );

  factory AnalyticsProfileDataFilter.userIds({bool enabled = true}) =>
      AnalyticsProfileDataFilter.custom(
        label: 'User ID',
        group: _analyticsTypeGroup,
        enabled: enabled,
        predicate: (data) => data is UserId,
      );

  @override
  final String label;
  @override
  final String? group;
  @override
  final bool enabled;
  final AnalyticsProfileDataFilterPredicate predicate;

  bool matches(AnalyticsProfileData profileData) => predicate(profileData);

  @override
  DevToolsFilterId get id => (group: group, label: label);
}

/// The available analytics [filters] and which of them are selected.
typedef AnalyticsFilterSelection =
    DevToolsFilterSelection<AnalyticsProfileDataFilter>;

/// Whether [data] matches every selected filter.
extension AnalyticsFilterSelectionMatches on AnalyticsFilterSelection {
  bool matches(AnalyticsProfileData data) =>
      filters.every((filter) => !isSelected(filter) || filter.matches(data));
}
