import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_inapp_devtools/flutter_inapp_devtools.dart';
import 'package:flutter_pretty_json/flutter_pretty_json.dart' as pj;

class IadJsonDataPreview extends DataPreviewExtension<String> {
  /// The depth to expand the tree. Defaults to null.
  /// If the [expanded] is set to false, this will be ignored.
  final int? expandDepth;

  /// Whether the tree is expanded. Defaults to true.
  /// For custom expand depth, check [expandDepth].
  final bool expanded;

  IadJsonDataPreview({this.expandDepth, this.expanded = true});

  @override
  String? mayInitialize(DataContext dataContext) {
    if (dataContext.contentType case ContentType(
      mimeType: 'application/json',
    )) {
      return utf8.decode(dataContext.data);
    }
    return null;
  }

  @override
  Widget buildPreview(BuildContext context, String data) {
    return CustomScrollView(
      // PrettyJson scrolls itself with the primary controller. This view only
      // injects the header overlap, so it must not take the drag.
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        SliverOverlapInjector(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        ),
        SliverFillRemaining(
          child: pj.PrettyJson(
            encodedJson: data,
            expandDepth: expandDepth,
            expanded: expanded,
            searchController: DataPreviewSearch.maybeOf<_JsonSearch>(
              context,
            )?.controller,
            copyContentCallback: (data) {
              InAppDevTools.of(context).copyDataCallback(data);
            },
            verticalDetails: ScrollableDetails.vertical(
              controller: PrimaryScrollController.maybeOf(context),
            ),
          ),
        ),
      ],
    );
  }

  @override
  CopyContentCallback<String>? copyContentCallback(String data) {
    return () {
      return JsonEncoder.withIndent('\t').convert(jsonDecode(data));
    };
  }

  @override
  DataPreviewSearch? createSearch(String data) => _JsonSearch();
}

/// Lets the Network tool control the search of [pj.PrettyJson].
class _JsonSearch extends DataPreviewSearch {
  final controller = pj.PrettyJsonSearchController();

  @override
  String get query => controller.query;

  @override
  int get matchCount => controller.matchCount;

  @override
  int? get currentMatch => controller.currentMatch;

  @override
  void search(String query) => controller.search(query);

  @override
  void next() => controller.next();

  @override
  void previous() => controller.previous();

  @override
  void addListener(VoidCallback listener) => controller.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      controller.removeListener(listener);

  @override
  void dispose() => controller.dispose();
}
