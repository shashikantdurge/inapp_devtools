import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_inapp_devtools/flutter_inapp_devtools.dart';
import 'package:intl/intl.dart';

import '../common_widgets/devtools_filter_bar.dart';
import '../common_widgets/devtools_list_search_bar.dart';
import 'analytics_filter.dart';
import 'analytics_title.dart';

const _kAnalyticsItemHeight = 36.0;
const _kAnalyticsParamsHeight = 120.0;
const _kDividerHeight = 6.0;
const _numerator = 1;
const _denominator = 3;
const _flexSinglePartValue = 2 / (_denominator + _numerator);

/// In-app dev tool for inspecting analytics calls recorded from your app.
///
/// ## Recording events
///
/// From application code, call [AnalyticsProfiler.instance] (after the profiler
/// is initialized). Supported calls mirror common analytics SDKs:
///
/// * [AnalyticsProfiler.logEvent] — named event with optional parameters.
/// * [AnalyticsProfiler.logScreenView] — screen name with optional parameters.
/// * [AnalyticsProfiler.setUserId] — set or clear the current user id.
/// * [AnalyticsProfiler.setUserProperty] — a single user property.
/// * [AnalyticsProfiler.setGlobalParameters] — key–value map applied globally.
///
/// ## Integration with real analytics
///
/// This package does not replace Firebase Analytics, Amplitude, or similar
/// services. Forward calls from your analytics wrapper to
/// [AnalyticsProfiler.instance] in debug builds (or always) so the same
/// payloads appear in devtools while production SDKs still receive them.
///
/// # Example
///
/// ```dart
/// void main() {
///   //Required if you're triggering analytics events before the devtools are mounted.
///   AnalyticsProfiler.ensureInitialized();
///
///   runApp(
///     InAppDevTools(
///       tools: const [AnalyticsTool(), NetworkTool(), LoggingTool()],
///       child: MaterialApp(home: MyApp()),
///     ),
///   );
/// }
///
/// // Elsewhere in your app:
/// AnalyticsProfiler.instance.logEvent(
///   'button_tap',
///   parameters: {'id': 'checkout'},
/// );
/// ```
///
/// See also:
/// * [InAppDevTools] — host widget and tool registration.
/// * [AnalyticsProfiler] — API used to record entries.
/// * [AnalyticsProfileDataFilter] — list filtering.
class AnalyticsTool extends StatefulWidget with InAppDevToolsItem {
  /// Creates the Analytics devtools panel.
  const AnalyticsTool({super.key, this.initialFilters = const []});

  /// Filters offered in addition to the built-in type filters.
  ///
  /// Those with [AnalyticsProfileDataFilter.enabled] are selected initially;
  /// after that the user's choice is kept. A filter with the same group and
  /// label as a built-in one replaces it.
  final List<AnalyticsProfileDataFilter> initialFilters;

  @override
  String get label => 'Analytics';

  static void ensureInitialized() {
    AnalyticsProfiler.ensureInitialized();
  }

  @override
  void initTool() {
    ensureInitialized();
  }

  @override
  void disposeTool() {
    AnalyticsProfiler.instance = null;
  }

  @override
  State<AnalyticsTool> createState() => _AnalyticsToolState();
}

class _AnalyticsToolState extends State<AnalyticsTool>
    with PlayPauseBuilderMixin<AnalyticsTool> {
  bool showFiltersControls = false;
  bool showSearchBar = false;
  String _searchQuery = '';
  final FocusNode _searchFocusNode = FocusNode();
  late ToolStateNotifier _toolStateNotifier;
  late AnalyticsFilterSelection _filterSelection;
  bool _hasRestoredState = false;

  @override
  void initState() {
    super.initState();
    _filterSelection = AnalyticsFilterSelection.initial(_availableFilters);
  }

  /// Lists entries whose title contains the search query, ignoring case.
  AnalyticsProfileDataFilter? get _searchFilter {
    if (_searchQuery.isEmpty) return null;
    final query = _searchQuery.toLowerCase();
    return AnalyticsProfileDataFilter.custom(
      label: 'Search',
      enabled: false,
      predicate: (data) => analyticsTitleLowerCase(data).contains(query),
    );
  }

  void _toggleSearch() {
    setState(() {
      showSearchBar = !showSearchBar;
      if (showSearchBar) showFiltersControls = false;
    });
    if (showSearchBar) _searchFocusNode.requestFocus();
  }

  void _toggleFilters() {
    setState(() {
      showFiltersControls = !showFiltersControls;
      if (showFiltersControls) showSearchBar = false;
    });
  }

  void _closeSearch() {
    _searchFocusNode.unfocus();
    setState(() {
      showSearchBar = false;
      _searchQuery = '';
    });
  }

  List<AnalyticsProfileDataFilter> get _availableFilters => [
    ...defaultAnalyticsFilters,
    ...widget.initialFilters,
  ];

  void _onFilterToggled(AnalyticsProfileDataFilter filter) {
    setState(() {
      _filterSelection = _filterSelection.toggle(filter);
    });
  }

  @override
  void didUpdateWidget(covariant AnalyticsTool oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selection = _filterSelection.withFilters(_availableFilters);
    // Host rebuilds usually pass equivalent filters in a new list. Keeping the
    // selection then avoids resetting the entry list.
    if (!selection.hasSameFilters(_filterSelection)) {
      _filterSelection = selection;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _toolStateNotifier = InAppDevTools.toolStateNotifier(context);
    // Restore once; later dependency changes must not undo newer choices.
    if (_hasRestoredState) return;
    _hasRestoredState = true;
    if (_toolStateNotifier.get<_AnalyticsToolState>() case final savedState?) {
      showFiltersControls = savedState.showFiltersControls;
      showSearchBar = savedState.showSearchBar;
      _searchQuery = savedState._searchQuery;
      _filterSelection = savedState._filterSelection.withFilters(
        _availableFilters,
      );
    }
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _toolStateNotifier.set(this, notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InAppDevToolsScaffold(
      appBar: InAppDevToolsAppBar(
        customActions: [
          IconButton(
            tooltip: 'Delete analytics logs',
            onPressed: AnalyticsProfiler.instance.clear,
            icon: const Icon(Icons.delete_outline),
          ),
          buildPlayPauseButton(),
          IconButton(
            tooltip: showSearchBar ? 'Hide search' : 'Search analytics',
            onPressed: _toggleSearch,
            icon: Badge(
              isLabelVisible: _searchQuery.isNotEmpty,
              smallSize: 4,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: const Icon(Icons.search),
            ),
          ),
          IconButton(
            tooltip: showFiltersControls ? 'Hide filters' : 'Show filters',
            onPressed: _toggleFilters,
            icon: Badge(
              isLabelVisible: _filterSelection.hasSelection,
              smallSize: 4,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: const Icon(Icons.filter_list),
            ),
          ),
        ],
      ),
      body: _AnalyticsListView(
        filterSelection: _filterSelection,
        onFilterToggled: _onFilterToggled,
        showFilterControls: showFiltersControls,
        showSearchBar: showSearchBar,
        searchQuery: _searchQuery,
        searchFilter: _searchFilter,
        searchFocusNode: _searchFocusNode,
        onSearchChanged: (query) => setState(() => _searchQuery = query),
        onSearchClosed: _closeSearch,
        isPaused: isPaused,
        onHiddenItemsCountChanged: setHiddenItemsCount,
      ),
    );
  }
}

class _AnalyticsListView extends StatefulWidget {
  const _AnalyticsListView({
    required this.filterSelection,
    required this.isPaused,
    required this.onHiddenItemsCountChanged,
    required this.onFilterToggled,
    required this.showSearchBar,
    required this.searchQuery,
    required this.searchFocusNode,
    required this.onSearchChanged,
    required this.onSearchClosed,
    this.searchFilter,
    this.showFilterControls = false,
  });

  final bool showFilterControls;
  final bool showSearchBar;
  final String searchQuery;
  final AnalyticsProfileDataFilter? searchFilter;
  final FocusNode searchFocusNode;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSearchClosed;
  final AnalyticsFilterSelection filterSelection;
  final ValueChanged<AnalyticsProfileDataFilter> onFilterToggled;
  final bool isPaused;
  final ValueChanged<int> onHiddenItemsCountChanged;

  @override
  State<_AnalyticsListView> createState() => _AnalyticsListViewState();
}

class _AnalyticsListViewState extends State<_AnalyticsListView> {
  late final Stream<List<AnalyticsProfileData>> _filteredStream;
  StreamSubscription<List<AnalyticsProfileData>>? _matchCountSubscription;
  int _matchCount = 0;
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    _filteredStream = AnalyticsProfiler.instance.getProfileDataStream().map(
      _filterProfileData,
    );
    _matchCount = _getItems().length;
    // The list updates itself from the stream. The search bar needs the count.
    // The current value is delivered immediately, before the first build.
    _matchCountSubscription = _filteredStream.listen((items) {
      _matchCount = items.length;
      if (_isListening && mounted) setState(() {});
    });
    _isListening = true;
  }

  @override
  void didUpdateWidget(covariant _AnalyticsListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _matchCount = _getItems().length;
  }

  @override
  void dispose() {
    _matchCountSubscription?.cancel();
    super.dispose();
  }

  List<AnalyticsProfileData> _filterProfileData(
    List<AnalyticsProfileData> data,
  ) {
    return data.where((item) {
      if (!widget.filterSelection.matches(item)) return false;
      return widget.searchFilter?.matches(item) ?? true;
    }).toList();
  }

  List<AnalyticsProfileData> _getItems() {
    return _filterProfileData(
      AnalyticsProfiler.instance.getProfileData() ?? [],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (widget.showSearchBar)
          DevToolsListSearchBar(
            query: widget.searchQuery,
            matchCount: _matchCount,
            focusNode: widget.searchFocusNode,
            onChanged: widget.onSearchChanged,
            onClose: widget.onSearchClosed,
            singularNoun: 'entry',
            pluralNoun: 'entries',
          )
        else if (widget.showFilterControls)
          DevToolsFilterBar<AnalyticsProfileDataFilter>(
            filters: widget.filterSelection.filters,
            isSelected: widget.filterSelection.isSelected,
            onToggle: widget.onFilterToggled,
            labelOf: (filter) => filter.label,
            groupOf: (filter) => filter.group,
          ),
        Expanded(
          child: InAppDevToolsScrollView<AnalyticsProfileData>(
            key: ObjectKey((widget.filterSelection, widget.searchQuery)),
            padding: const EdgeInsets.only(bottom: 16),
            getItems: _getItems,
            itemsStream: _filteredStream,
            pause: !widget.isPaused,
            onHiddenItemsCountChanged: widget.onHiddenItemsCountChanged,
            separatorBuilder: (context, index, animation) {
              return const SizedBox.shrink();
            },
            itemBuilder: (context, itemInfo) {
              return _AnalyticsProfileWidget(
                key: ValueKey(itemInfo.item),
                profileData: itemInfo.item,
                hideBottomDivider: itemInfo.isLast,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AnalyticsProfileWidget extends StatefulWidget {
  const _AnalyticsProfileWidget({
    super.key,
    required this.profileData,
    this.hideBottomDivider = false,
  });
  final AnalyticsProfileData profileData;
  final bool hideBottomDivider;

  @override
  State<_AnalyticsProfileWidget> createState() =>
      _AnalyticsProfileWidgetState();
}

class _AnalyticsProfileWidgetState extends State<_AnalyticsProfileWidget> {
  String? _stringContent;
  late bool _expanded = false;

  bool get expanded => _stringContent != null && _expanded;
  @override
  void initState() {
    super.initState();
    if (_expanded) {
      _stringContent = getContentData();
    }
  }

  String getContentData() {
    String getParametersContent(Map<String, Object?>? parameters) {
      String parametersString;
      try {
        parametersString = JsonEncoder.withIndent('\t').convert(parameters);
      } catch (e) {
        parametersString = parameters.toString();
      }
      return parametersString;
    }

    String getUserPropertyContent(String name, Object? value) {
      String propertyString;
      try {
        propertyString = JsonEncoder.withIndent('\t').convert({name: value});
      } catch (e) {
        propertyString = {name: value}.toString();
      }
      return propertyString;
    }

    final data = widget.profileData;
    return switch (data) {
      Event() => getParametersContent(data.parameters),
      ScreenView() => getParametersContent(data.parameters),
      GlobalParameters() => getParametersContent(data.parameters),
      UserId() => jsonEncode(data.userId),
      UserProperty() => getUserPropertyContent(data.name, data.value),
    };
  }

  Future<void> _showCopyMenu(String? title) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final RelativeRect position;
    final box = context.findRenderObject()! as RenderBox;
    final copyDataFunction = InAppDevTools.of(context).copyDataCallback;
    position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset(box.size.width, 0), ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    final items = <PopupMenuEntry<String>>[
      const PopupMenuItem(value: 'all', child: Text('Copy all')),
      if (title != null) PopupMenuItem(value: 'title', child: Text(title)),
    ];

    final selected = await showMenu<String>(
      context: context,
      position: position,
      items: items,
    );
    if (selected == null || !context.mounted) return;

    final text = switch (selected) {
      'all' => widget.profileData.beautifyContentForCopy(),
      'title' => title,
      _ => null,
    };
    if (text != null) {
      copyDataFunction(text);
    }
  }

  void showData() {
    _expanded = true;
    _stringContent = getContentData();
    setState(() {});
  }

  void hideData() {
    _expanded = false;
    setState(() {});
  }

  void _resetDataState() {
    if (!_expanded) {
      _stringContent = null;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    const contentAlignment = Alignment(
      _numerator * _flexSinglePartValue - 1,
      -1,
    );
    Widget contentChild;
    Color color;
    String title;
    String? titleForCopy;

    // Accents: slightly higher chroma than before for clearer contrast on dark UIs.
    const accentEvent = Color(0xFFC49A6A); // warm amber
    const accentScreen = Color(0xFF5AA3AD); // teal / cyan
    const accentGlobal = Color(0xFF9E8FBD); // lavender
    const accentUserId = Color(0xFF6B9ED8); // steel blue
    const accentUserProp = Color(0xFF72B57A); // sage green

    final data = widget.profileData;
    final bgColor = Theme.of(context).scaffoldBackgroundColor;
    IconData iconData;
    title = analyticsTitle(data);
    switch (data) {
      case Event():
        titleForCopy = title;
        color = accentEvent;
        iconData = Icons.touch_app;
        break;
      case ScreenView():
        titleForCopy = title;
        color = accentScreen;
        iconData = Icons.smartphone;
        break;
      case GlobalParameters():
        color = accentGlobal;
        iconData = Icons.public;
        break;
      case UserId():
        color = accentUserId;
        iconData = Icons.person;
        break;
      case UserProperty():
        color = accentUserProp;
        iconData = Icons.badge;
        break;
    }

    if (_stringContent case final String contentText) {
      contentChild = OverflowBox(
        maxWidth: width,
        minWidth: width,
        minHeight: _kAnalyticsItemHeight,
        maxHeight: _kAnalyticsParamsHeight + _kAnalyticsItemHeight,
        alignment: contentAlignment,
        fit: OverflowBoxFit.deferToChild,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, _kAnalyticsItemHeight, 8, 8),
          child: CodeBlockBox(
            text: contentText,
            maxHeight: _kAnalyticsParamsHeight,
          ),
        ),
      );
    } else {
      contentChild = const SizedBox.shrink();
    }

    return GestureDetector(
      onLongPress: () => _showCopyMenu(titleForCopy),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: contentAlignment,
            child: SizedBox(
              width: _kAnalyticsItemHeight,
              height: _kDividerHeight,
              child: VerticalDivider(thickness: 2),
            ),
          ),
          Stack(
            alignment: contentAlignment,
            children: [
              AnimatedContainer(
                onEnd: _resetDataState,
                curve: Curves.easeInOut,
                duration: Duration(milliseconds: 200),
                constraints: expanded
                    ? BoxConstraints(
                        minWidth: _kAnalyticsItemHeight,
                        minHeight: _kAnalyticsItemHeight,
                        maxWidth: width,
                        maxHeight: 240,
                      )
                    : BoxConstraints.tightFor(
                        width: _kAnalyticsItemHeight,
                        height: _kAnalyticsItemHeight,
                      ),
                clipBehavior: Clip.hardEdge,
                foregroundDecoration: BoxDecoration(
                  border: Border.all(color: color, width: 1.25),
                  borderRadius: BorderRadius.circular(expanded ? 10 : 100),
                ),
                decoration: BoxDecoration(
                  color: expanded
                      ? Colors.black
                      : Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(expanded ? 10 : 100),
                ),
                child: contentChild,
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: expanded ? hideData : showData,
                child: _TileHeader(
                  dateTime: widget.profileData.loggedAt,
                  title: title,
                  showDateTime: widget.profileData.canShowDateTime || expanded,
                  color: expanded ? Colors.transparent : color,
                  icon: Icon(iconData, color: expanded ? color : bgColor),
                ),
              ),
            ],
          ),
          if (!widget.hideBottomDivider)
            Align(
              alignment: contentAlignment,
              child: SizedBox(
                width: _kAnalyticsItemHeight,
                height: _kDividerHeight,
                child: VerticalDivider(thickness: 2),
              ),
            ),
        ],
      ),
    );
  }
}

class _TileHeader extends StatelessWidget {
  const _TileHeader({
    required this.title,
    required this.showDateTime,
    required this.color,
    required this.icon,
    required this.dateTime,
  });
  final DateTime dateTime;
  final String title;
  final bool showDateTime;
  final Color color;
  final Widget icon;
  @override
  Widget build(BuildContext context) {
    return Row(
      // crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: _numerator,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              showDateTime ? _formatLoggedAt(dateTime) : '',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.grey,
              ),
            ),
          ),
        ),
        AnimatedContainer(
          duration: Duration(milliseconds: 300),
          margin: EdgeInsets.fromLTRB(0, 0, 0, 0),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(100),
          ),
          child: SizedBox.square(dimension: _kAnalyticsItemHeight, child: icon),
        ),
        Expanded(
          flex: _denominator,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    );
  }
}

String _formatLoggedAt(DateTime loggedAt) {
  return DateFormat('HH:mm:ss').format(loggedAt);
}
