import 'package:flutter/material.dart';

import '../common_widgets/devtools_filter_bar.dart';
import 'network_request_filter.dart';

/// Horizontally scrollable, left-aligned row of filter controls.
class NetworkFilterBar extends StatelessWidget {
  const NetworkFilterBar({
    super.key,
    required this.selection,
    required this.onToggle,
  });

  final NetworkFilterSelection selection;
  final ValueChanged<NetworkProfileDataFilter> onToggle;

  @override
  Widget build(BuildContext context) {
    return DevToolsFilterBar<NetworkProfileDataFilter>(
      filters: selection.filters,
      isSelected: selection.isSelected,
      onToggle: onToggle,
      labelOf: (filter) => filter.label,
      groupOf: (filter) => filter.group,
    );
  }
}
