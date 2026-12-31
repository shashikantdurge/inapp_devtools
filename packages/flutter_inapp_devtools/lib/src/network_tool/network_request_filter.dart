import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show immutable;

import 'network_profile_data.dart';

typedef NetworkProfileDataFilterPredicate =
    bool Function(NetworkProfileData profileData);

const _contentTypeGroup = 'Content-Type';

/// Filters available in every NetworkTool. All of them start deselected.
final List<NetworkProfileDataFilter> defaultNetworkFilters = List.unmodifiable([
  NetworkProfileDataFilter.contentTypeText(enabled: false),
  NetworkProfileDataFilter.contentTypeMedia(enabled: false),
  NetworkProfileDataFilter.contentTypeOthers(enabled: false),
]);

enum _ContentCategory { text, media, others }

/// `application/*` subtypes that are human readable. Subtypes with a `+json`,
/// `+xml` or `+yaml` suffix are recognised separately.
const _textApplicationSubtypes = {
  'json',
  'x-ndjson',
  'xml',
  'yaml',
  'x-yaml',
  'javascript',
  'x-javascript',
  'ecmascript',
  'graphql',
  'sql',
  'x-www-form-urlencoded',
};

/// Responses without a content type (pending, failed or empty) are
/// [_ContentCategory.others], so every request belongs to exactly one category.
_ContentCategory _contentCategoryOf(NetworkProfileData data) {
  // Read as a plain string because ContentType.parse can throw on bad headers.
  final header = data.response.httpHeaders?['content-type']?.firstOrNull;
  final mimeType = header?.split(';').first.trim().toLowerCase() ?? '';
  final [primaryType, ...rest] = mimeType.split('/');
  final subtype = rest.firstOrNull ?? '';

  return switch (primaryType) {
    'image' || 'video' || 'audio' => _ContentCategory.media,
    'text' => _ContentCategory.text,
    'application'
        when _textApplicationSubtypes.contains(subtype) ||
            subtype.endsWith('+json') ||
            subtype.endsWith('+xml') ||
            subtype.endsWith('+yaml') =>
      _ContentCategory.text,
    _ => _ContentCategory.others,
  };
}

/// Controls which requests are listed in the NetworkTool.
///
/// A request is listed only when it matches every selected filter.
///
/// * [label] - Text shown on the filter control. The built-in filters default
///   to a description of their values, for example `Not GET`.
/// * [group] - Filters sharing a group are shown as one joined control in which
///   at most one can be selected. Filters without a group toggle independently.
/// * [enabled] - Whether the filter is selected initially. If several filters
///   of a group are enabled, the first one is selected.
///
/// [group] and [label] together identify a filter. When two filters share both,
/// the later one replaces the earlier one.
@immutable
final class NetworkProfileDataFilter {
  /// Lists the requests for which [predicate] returns true.
  NetworkProfileDataFilter.custom({
    required this.label,
    required this.predicate,
    this.enabled = true,
    String? group,
  }) : group = (group?.isEmpty ?? true) ? null : group;

  factory NetworkProfileDataFilter.contentTypeText({bool enabled = true}) =>
      NetworkProfileDataFilter.custom(
        label: 'Text',
        group: _contentTypeGroup,
        enabled: enabled,
        predicate: (data) => _contentCategoryOf(data) == _ContentCategory.text,
      );

  factory NetworkProfileDataFilter.contentTypeMedia({bool enabled = true}) =>
      NetworkProfileDataFilter.custom(
        label: 'Media',
        group: _contentTypeGroup,
        enabled: enabled,
        predicate: (data) => _contentCategoryOf(data) == _ContentCategory.media,
      );

  factory NetworkProfileDataFilter.contentTypeOthers({bool enabled = true}) =>
      NetworkProfileDataFilter.custom(
        label: 'Others',
        group: _contentTypeGroup,
        enabled: enabled,
        predicate: (data) =>
            _contentCategoryOf(data) == _ContentCategory.others,
      );

  /// Lists only the requests sent to [domains].
  factory NetworkProfileDataFilter.includeDomains(
    Set<String> domains, {
    String? label,
    String? group,
    bool enabled = true,
  }) => _domains(domains, false, label, group, enabled);

  /// Hides the requests sent to [domains].
  factory NetworkProfileDataFilter.excludeDomains(
    Set<String> domains, {
    String? label,
    String? group,
    bool enabled = true,
  }) => _domains(domains, true, label, group, enabled);

  /// Lists only the requests using [methods], ignoring case.
  factory NetworkProfileDataFilter.includeMethods(
    Set<String> methods, {
    String? label,
    String? group,
    bool enabled = true,
  }) => _methods(methods, false, label, group, enabled);

  /// Hides the requests using [methods], ignoring case.
  factory NetworkProfileDataFilter.excludeMethods(
    Set<String> methods, {
    String? label,
    String? group,
    bool enabled = true,
  }) => _methods(methods, true, label, group, enabled);

  /// Lists only the responses with one of [statusCodes].
  factory NetworkProfileDataFilter.includeStatusCodes(
    Set<int> statusCodes, {
    String? label,
    String? group,
    bool enabled = true,
  }) => _statusCodes(statusCodes, false, label, group, enabled);

  /// Hides the responses with one of [statusCodes]. Requests without a response
  /// yet stay listed.
  factory NetworkProfileDataFilter.excludeStatusCodes(
    Set<int> statusCodes, {
    String? label,
    String? group,
    bool enabled = true,
  }) => _statusCodes(statusCodes, true, label, group, enabled);

  final String label;
  final String? group;
  final bool enabled;
  final NetworkProfileDataFilterPredicate predicate;

  bool matches(NetworkProfileData profileData) => predicate(profileData);

  _FilterId get _id => (group: group, label: label);

  static NetworkProfileDataFilter _domains(
    Set<String> domains,
    bool exclude,
    String? label,
    String? group,
    bool enabled,
  ) => _byValue(
    values: {for (final domain in domains) domain.toLowerCase()},
    valueOf: (data) => data.uri.host.toLowerCase(),
    exclude: exclude,
    label: label,
    group: group,
    enabled: enabled,
  );

  static NetworkProfileDataFilter _methods(
    Set<String> methods,
    bool exclude,
    String? label,
    String? group,
    bool enabled,
  ) => _byValue(
    values: {for (final method in methods) method.toUpperCase()},
    valueOf: (data) => data.method.toUpperCase(),
    exclude: exclude,
    label: label,
    group: group,
    enabled: enabled,
  );

  static NetworkProfileDataFilter _statusCodes(
    Set<int> statusCodes,
    bool exclude,
    String? label,
    String? group,
    bool enabled,
  ) => _byValue(
    values: {...statusCodes},
    valueOf: (data) => data.response.statusCode,
    exclude: exclude,
    label: label,
    group: group,
    enabled: enabled,
  );

  static NetworkProfileDataFilter _byValue({
    required Set<Object> values,
    required Object? Function(NetworkProfileData data) valueOf,
    required bool exclude,
    required String? label,
    required String? group,
    required bool enabled,
  }) => NetworkProfileDataFilter.custom(
    label: label ?? '${exclude ? 'Not ' : ''}${values.join(', ')}',
    group: group,
    enabled: enabled,
    predicate: (data) => values.contains(valueOf(data)) != exclude,
  );
}

typedef _FilterId = ({String? group, String label});

/// The available [filters] and which of them are selected.
///
/// Immutable: [toggle] and [withFilters] return a new selection. At most one
/// filter per group is ever selected.
@immutable
class NetworkFilterSelection {
  const NetworkFilterSelection._(this.filters, this._selectedIds);

  /// Selects the filters that are [NetworkProfileDataFilter.enabled].
  factory NetworkFilterSelection.initial(
    Iterable<NetworkProfileDataFilter> filters,
  ) => const NetworkFilterSelection._([], {}).withFilters(filters);

  final List<NetworkProfileDataFilter> filters;
  final Set<_FilterId> _selectedIds;

  bool get hasSelection => _selectedIds.isNotEmpty;

  bool isSelected(NetworkProfileDataFilter filter) =>
      _selectedIds.contains(filter._id);

  /// Whether [data] matches every selected filter.
  bool matches(NetworkProfileData data) =>
      filters.every((filter) => !isSelected(filter) || filter.matches(data));

  /// Whether [other] offers the same filters, regardless of what is selected.
  bool hasSameFilters(NetworkFilterSelection other) =>
      const IterableEquality<_FilterId>().equals(
        filters.map((filter) => filter._id),
        other.filters.map((filter) => filter._id),
      );

  /// Selects or deselects [filter], deselecting the others in its group.
  NetworkFilterSelection toggle(NetworkProfileDataFilter filter) {
    final selectedIds = {..._selectedIds};
    if (!selectedIds.remove(filter._id)) {
      if (filter.group case final group?) {
        selectedIds.removeWhere((id) => id.group == group);
      }
      selectedIds.add(filter._id);
    }
    return NetworkFilterSelection._(filters, selectedIds);
  }

  /// Replaces [filters], keeping the current choice for those already known.
  NetworkFilterSelection withFilters(
    Iterable<NetworkProfileDataFilter> filters,
  ) {
    final filtersById = {for (final filter in filters) filter._id: filter};
    final knownIds = {for (final filter in this.filters) filter._id};

    final selectedIds = <_FilterId>{};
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
    return NetworkFilterSelection._(
      List.unmodifiable(filtersById.values),
      selectedIds,
    );
  }
}
