import 'package:flutter/widgets.dart';

import 'data_preview.dart';

/// Searches the text of a request or response body.
///
/// The Network tool provides the text field and buttons, and calls [search],
/// [next] and [previous]. The preview highlights the matches and scrolls to the
/// current one. Listeners must be notified when any of the getters change.
///
/// To make a custom preview searchable, return an instance from
/// [DataPreviewExtension.createSearch], and get it with [maybeOf] in
/// [DataPreviewExtension.buildPreview].
abstract class DataPreviewSearch implements Listenable {
  const DataPreviewSearch();

  /// The text last passed to [search].
  String get query;

  int get matchCount;

  /// The index of the current match, or null if there are no matches.
  int? get currentMatch;

  /// Searches for [query] and moves to the first match. An empty [query] ends
  /// the search and removes the highlights.
  void search(String query);

  void next();
  void previous();

  void dispose();

  /// The search created for the preview around [context], or null if there is
  /// none of type [T].
  static T? maybeOf<T extends DataPreviewSearch>(BuildContext context) {
    final search = context
        .dependOnInheritedWidgetOfExactType<DataPreviewSearchScope>()
        ?.search;
    return search is T ? search : null;
  }
}

/// Provides [search] to the preview below it.
class DataPreviewSearchScope extends InheritedWidget {
  const DataPreviewSearchScope({
    super.key,
    required this.search,
    required super.child,
  });

  final DataPreviewSearch search;

  @override
  bool updateShouldNotify(DataPreviewSearchScope oldWidget) =>
      search != oldWidget.search;
}
