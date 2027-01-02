import 'package:flutter/material.dart';

import '../common_widgets/devtools_list_search_bar.dart';

/// Search field for the request list, with the number of matching requests and
/// a button to close it.
class NetworkRequestSearchBar extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return DevToolsListSearchBar(
      query: query,
      matchCount: matchCount,
      focusNode: focusNode,
      onChanged: onChanged,
      onClose: onClose,
      singularNoun: 'request',
      pluralNoun: 'requests',
    );
  }
}
