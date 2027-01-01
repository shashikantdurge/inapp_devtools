/// The Network tool: the list of requests, and the details of a selected one.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../common_widgets/common_widgets.dart';
import '../common_widgets/subordinate_scroll_controller.dart';
import '../inapp_devtool/inapp_devtools.dart';
import '../inapp_devtool/theme.dart';
import '../inapp_devtool/utils.dart';
import 'data_preview.dart';
import 'data_preview_search.dart';
import 'data_preview_search_bar.dart';
import 'iad_clients/iad_http_client.dart';
import 'network_filter_bar.dart';
import 'network_profile_data.dart';
import 'network_profiler.dart';
import 'network_request_filter.dart';
import 'network_request_search_bar.dart';

part 'network_profile_body.dart';

const _kRequestRowHeight = 36.0;

/// Height of the tab bar, which stays visible while scrolling.
const _kTabBarHeight = 48.0;

/// In-app dev tool for inspecting HTTP traffic captured from your Flutter app.
///
/// * [dataPreviewExtensions] - Optional plugins that render custom view for request or response
///   bodies (for example JSON, HTML, or image views from
///   companion packages). Extensions are tried in order; the built-in default
///   preview is used when none match. Implement [DataPreviewExtension] for
///   custom content types.
///
/// * [initialFilters] - Filters offered in addition to the built-in content type
///   filters. A request is listed only when it matches every selected filter.
///
/// ## HttpOverrides
///
/// [initTool] sets [HttpOverrides.global] for profiling. [disposeTool] restores
/// it to `null` when the devtools host is removed. If your app already uses
/// custom [HttpOverrides] such as mockito, only one global override can be active—compose.
/// Raise a issue if you need both behaviors in your app [here](https://github.com/shashikantdurge/inapp_devtools/issues).
///
/// ## Example
///
/// ```dart
/// InAppDevTools(
///   tools: [
///     NetworkTool(
///       dataPreviewExtensions: [
///         IadJsonDataPreview(),
///         IadImageDataPreview(),
///         IadHtmlDataPreview(),
///       ],
///       initialFilters: [
///         NetworkProfileDataFilter.excludeDomains({'localhost'}),
///       ],
///     ),
///     const LoggingTool(),
///   ],
///   child: MaterialApp(home: MyApp()),
/// )
/// ```
///
/// See also:
/// * [InAppDevTools] — host widget and tool registration.
/// * [NetworkProfileDataFilter] — list filtering.
/// * [DataPreviewExtension] — custom body rendering.
/// * [NetworkProfiler] — low-level access to captured profile data.
class NetworkTool extends StatefulWidget with InAppDevToolsItem {
  /// Creates the Network devtools panel.
  const NetworkTool({
    super.key,
    this.dataPreviewExtensions = const [],
    this.initialFilters = const [],
  });

  /// Preview plugins for request/response body tabs in the detail view.
  final List<DataPreviewExtension> dataPreviewExtensions;

  /// Filters offered in addition to the built-in content type filters.
  ///
  /// Those with [NetworkProfileDataFilter.enabled] are selected initially; after
  /// that the user's choice is kept. A filter with the same group and label as a
  /// built-in one replaces it.
  final List<NetworkProfileDataFilter> initialFilters;

  @override
  String get label => 'Network';

  static void ensureInitialized() {
    NetworkProfiler.ensureInitialized();
    HttpOverrides.global = IADNetworkHttpOverrides();
  }

  @override
  void initTool() {
    ensureInitialized();
  }

  @override
  void disposeTool() {
    HttpOverrides.global = null;
    NetworkProfiler.instance = null;
  }

  @override
  State<NetworkTool> createState() => _NetworkToolState();
}

class _NetworkToolState extends State<NetworkTool>
    with PlayPauseBuilderMixin<NetworkTool> {
  bool showFiltersControls = false;
  bool showSearchBar = false;
  String _searchQuery = '';
  final FocusNode _searchFocusNode = FocusNode();
  final HeroController _heroController = HeroController();
  late ToolStateNotifier _toolStateNotifier;
  NetworkProfileData? _selectedProfileData;
  late NetworkFilterSelection _filterSelection;
  bool _hasRestoredState = false;

  @override
  void initState() {
    super.initState();
    _filterSelection = NetworkFilterSelection.initial(_availableFilters);
  }

  /// Lists requests whose URI contains the search query, ignoring case.
  NetworkProfileDataFilter? get _searchFilter {
    if (_searchQuery.isEmpty) return null;
    final query = _searchQuery.toLowerCase();
    return NetworkProfileDataFilter.custom(
      label: 'Search',
      enabled: false,
      predicate: (data) => data.uri.toString().toLowerCase().contains(query),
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

  List<NetworkProfileDataFilter> get _availableFilters => [
    ...defaultNetworkFilters,
    ...widget.initialFilters,
  ];

  void _onFilterToggled(NetworkProfileDataFilter filter) {
    setState(() {
      _filterSelection = _filterSelection.toggle(filter);
    });
  }

  @override
  void didUpdateWidget(covariant NetworkTool oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selection = _filterSelection.withFilters(_availableFilters);
    // Host rebuilds usually pass equivalent filters in a new list. Keeping the
    // selection then avoids resetting the request list.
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
    if (_toolStateNotifier.get<_NetworkToolState>() case final savedState?) {
      _selectedProfileData = savedState._selectedProfileData;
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
    _heroController.dispose();
    _toolStateNotifier.set(this, notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InAppDevToolsScaffold(
      appBar: InAppDevToolsAppBar(
        customActions: [
          IconButton(
            tooltip: 'Delete network logs',
            onPressed: () {
              NetworkProfiler.instance.clear();
              setState(() {
                _selectedProfileData = null;
              });
            },
            icon: Icon(Icons.delete_outline),
          ),
          buildPlayPauseButton(),
          IconButton(
            tooltip: showSearchBar ? 'Hide search' : 'Search requests',
            onPressed: _selectedProfileData == null ? _toggleSearch : null,
            icon: Badge(
              isLabelVisible: _searchQuery.isNotEmpty,
              smallSize: 4,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: const Icon(Icons.search),
            ),
          ),
          IconButton(
            tooltip: showFiltersControls ? 'Hide filters' : 'Show filters',
            onPressed: _selectedProfileData == null ? _toggleFilters : null,
            icon: Badge(
              isLabelVisible: _filterSelection.hasSelection,
              smallSize: 4,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Icon(Icons.filter_list),
            ),
          ),
        ],
      ),
      body: HeroControllerScope(
        controller: _heroController,
        child: Navigator(
          requestFocus: false,
          pages: [
            //Requests list page
            MaterialPage(
              child: _NetworkRequestListView(
                filterSelection: _filterSelection,
                onFilterToggled: _onFilterToggled,
                showFilterControls: showFiltersControls,
                showSearchBar: showSearchBar,
                searchQuery: _searchQuery,
                searchFilter: _searchFilter,
                searchFocusNode: _searchFocusNode,
                onSearchChanged: (query) =>
                    setState(() => _searchQuery = query),
                onSearchClosed: _closeSearch,
                isPaused: isPaused,
                onHiddenItemsCountChanged: setHiddenItemsCount,
                onItemTap: (data) {
                  setState(() {
                    _selectedProfileData = data;
                  });
                },
              ),
            ),

            //Selected request details page
            if (_selectedProfileData != null)
              _FadeTransitionPage(
                child: ListenableBuilder(
                  listenable: _selectedProfileData!,
                  builder: (_, _) {
                    return _NetworkProfileBodyWidget(
                      profileData: _selectedProfileData!,
                      dataPreviewExtensions: widget.dataPreviewExtensions,
                      popCallback: () {
                        setState(() {
                          _selectedProfileData = null;
                        });
                      },
                    );
                  },
                ),
              ),
          ],
          onDidRemovePage: (page) {
            setState(() {
              _selectedProfileData = null;
            });
          },
        ),
      ),
    );
  }
}

class _NetworkRequestListView extends StatefulWidget {
  const _NetworkRequestListView({
    required this.onItemTap,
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
  final NetworkProfileDataFilter? searchFilter;
  final FocusNode searchFocusNode;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSearchClosed;
  final void Function(NetworkProfileData) onItemTap;
  final NetworkFilterSelection filterSelection;
  final ValueChanged<NetworkProfileDataFilter> onFilterToggled;
  final bool isPaused;
  final ValueChanged<int> onHiddenItemsCountChanged;
  @override
  State<_NetworkRequestListView> createState() =>
      __NetworkRequestListViewState();
}

class __NetworkRequestListViewState extends State<_NetworkRequestListView> {
  late final Stream<List<NetworkProfileData>> _filteredStream;
  StreamSubscription<List<NetworkProfileData>>? _matchCountSubscription;
  int _matchCount = 0;
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    _filteredStream = NetworkProfiler.instance.getProfileDataStream().map(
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
  void didUpdateWidget(covariant _NetworkRequestListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _matchCount = _getItems().length;
  }

  @override
  void dispose() {
    _matchCountSubscription?.cancel();
    super.dispose();
  }

  List<NetworkProfileData> _filterProfileData(List<NetworkProfileData> data) {
    return data.where((item) {
      if (!widget.filterSelection.matches(item)) return false;
      return widget.searchFilter?.matches(item) ?? true;
    }).toList();
  }

  List<NetworkProfileData> _getItems() {
    return _filterProfileData(NetworkProfiler.instance.getProfileData() ?? []);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (widget.showSearchBar)
          NetworkRequestSearchBar(
            query: widget.searchQuery,
            matchCount: _matchCount,
            focusNode: widget.searchFocusNode,
            onChanged: widget.onSearchChanged,
            onClose: widget.onSearchClosed,
          )
        else if (widget.showFilterControls)
          NetworkFilterBar(
            selection: widget.filterSelection,
            onToggle: widget.onFilterToggled,
          ),
        Expanded(
          child: InAppDevToolsScrollView<NetworkProfileData>(
            key: ObjectKey((widget.filterSelection, widget.searchQuery)),
            getItems: _getItems,
            pause: !widget.isPaused,
            onHiddenItemsCountChanged: widget.onHiddenItemsCountChanged,
            itemsStream: _filteredStream,
            itemBuilder: (context, data) {
              return DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: Color.fromARGB(255, 37, 37, 37),
                      width: 1,
                    ),
                  ),
                ),
                child: _NetworkProfileHeaderWidget(
                  profileData: data.item,
                  onTap: () => widget.onItemTap(data.item),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _NetworkProfileHeaderWidget extends StatelessWidget {
  const _NetworkProfileHeaderWidget({required this.profileData, this.onTap});
  final EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 8);
  final NetworkProfileData profileData;
  final VoidCallback? onTap;
  Color getColorByMethod(String method) {
    switch (method.toUpperCase()) {
      case 'GET':
        return const Color(0xFF2AA198); // Postman Teal
      case 'POST':
        return const Color(0xFFFF6C37); // Postman Orange
      case 'PUT':
        return const Color(0xFF007AFF); // Postman Blue
      case 'DELETE':
        return const Color(0xFFD7263D); // Postman Red
      case 'PATCH':
        return const Color(0xFF6C71C4); // Postman Purple
      case 'HEAD':
        return const Color(0xFFB58900); // Postman Yellow
      case 'OPTIONS':
        return const Color(0xFF6C71C4); // Postman Purple
      case 'CONNECT':
        return const Color(0xFFB58900); // Postman Yellow
      case 'TRACE':
        return const Color(0xFF6C71C4); // Postman Purple
      default:
        return Colors.white;
    }
  }

  /// Postman-style status colors: 1xx blue, 2xx green, 3xx amber, 4xx orange, 5xx red.
  Color getColorByStatusCode(int? statusCode) {
    if (statusCode == null) {
      if (profileData.request.requestInProgress) {
        return const Color(0xFF9E9E9E);
      } else {
        return const Color(0xFFFF6C37);
      }
    }
    if (statusCode >= 100 && statusCode < 200) {
      return const Color(0xFF42A5F5);
    }
    if (statusCode >= 200 && statusCode < 300) {
      return const Color(0xFF4CAF50);
    }
    if (statusCode >= 300 && statusCode < 400) {
      return const Color(0xFFFFB74D);
    }
    if (statusCode >= 400 && statusCode < 500) {
      return const Color(0xFFFF6C37);
    }
    if (statusCode >= 500 && statusCode < 600) {
      return const Color(0xFFD7263D);
    }
    return const Color(0xFF9E9E9E);
  }

  String getDisplayText() {
    final uri = profileData.uri;
    final segs = uri.pathSegments;

    if (!segs.any((s) => s.isNotEmpty)) {
      return uri.toString();
    }

    StringBuffer result = StringBuffer();
    if (segs.isNotEmpty && segs.last.isNotEmpty) {
      result.write(segs.last);
    } else if (segs.length >= 2) {
      result.write(segs.sublist(segs.length - 2).join('/'));
    } else {
      return uri.toString();
    }

    if (uri.hasQuery) {
      result.write('?${uri.query}');
    }
    if (uri.hasFragment) {
      result.write('#${uri.fragment}');
    }
    return result.toString();
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = getColorByStatusCode(profileData.response.statusCode);
    final displayUrl = getDisplayText();

    Widget child = SizedBox(
      height: _kRequestRowHeight,
      child: Padding(
        padding: padding,
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                profileData.method.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: getColorByMethod(profileData.method),
                ),
              ),
            ),
            Expanded(
              flex: 7,
              child: Text(
                displayUrl,
                style: TextStyle(fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    profileData.statusCodeWithValue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: statusColor),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Hero(
        tag: profileData,
        child: Tooltip(
          message: profileData.uri.toString(),
          showDuration: Duration(seconds: 3),
          child: child,
        ),
      ),
    );
  }
}

String readableSize(int size) {
  var bytes = 1024;
  if (size < 1024) {
    return '$size B';
  }
  bytes *= 1024;
  if (size < bytes) {
    return '${(size / 1024).toStringAsFixed(2)} KB';
  }
  bytes *= 1024;
  if (size < bytes) {
    return '${(size / 1024 / 1024).toStringAsFixed(2)} MB';
  }
  bytes *= 1024;
  return '${(size / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

//################################## Fade Transition Page ###################################

class _FadeTransitionPage extends Page<void> {
  const _FadeTransitionPage({required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) {
    return PageRouteBuilder<void>(
      settings: this,
      barrierColor: Theme.of(context).colorScheme.surface,
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) => child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInExpo,
        );
        return FadeTransition(opacity: curvedAnimation, child: child);
      },
    );
  }
}
