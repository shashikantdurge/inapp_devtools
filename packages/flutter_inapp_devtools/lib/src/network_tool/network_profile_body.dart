part of 'network_tool.dart';

class _NetworkProfileBodyWidget extends StatefulWidget {
  const _NetworkProfileBodyWidget({
    required this.profileData,
    this.popCallback,
    this.dataPreviewExtensions = const [],
  });

  final NetworkProfileData profileData;
  final VoidCallback? popCallback;
  final List<DataPreviewExtension> dataPreviewExtensions;

  @override
  State<_NetworkProfileBodyWidget> createState() =>
      _NetworkProfileBodyWidgetState();
}

class _Tab {
  final Widget tabView;
  final Tab tab;
  final String name;

  const _Tab({required this.tabView, required this.tab, required this.name});
}

class _NetworkProfileBodyWidgetState extends State<_NetworkProfileBodyWidget>
    with TickerProviderStateMixin {
  late ToolStateNotifier _toolStateNotifier;
  late TabController _tabController;
  late List<_Tab> tabViews;
  late _NetworkActionsNotifier _networkActionsNotifier;
  static const tabHeight = 32.0;
  late final ValueNotifier<String> _activeNetworkTabNotifier;

  String get tabName => tabViews[_tabController.index].name;

  @override
  void initState() {
    super.initState();
    _initializeTabViews();
    _tabController = TabController(
      length: tabViews.length,
      vsync: this,
      initialIndex: 0,
    );
    _activeNetworkTabNotifier = ValueNotifier<String>(tabName);
    _updateActiveNetworkTab();
    _tabController.addListener(_onTabStateChange);
    _networkActionsNotifier = _NetworkActionsNotifier();
  }

  void _onTabStateChange() {
    final currentIndex = _tabController.index;
    _activeNetworkTabNotifier.value = tabViews[currentIndex].name;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _toolStateNotifier = InAppDevTools.toolStateNotifier(context);
    final oldState = _toolStateNotifier.get<_NetworkProfileBodyWidgetState>();
    if (oldState != null) {
      final index = tabViews.indexWhere((tab) => tab.name == oldState.tabName);
      if (index != -1) {
        _tabController.index = index;
      }
    }
  }

  @override
  void didUpdateWidget(covariant _NetworkProfileBodyWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _initializeTabViews();
    if (_tabController.length != tabViews.length) {
      _tabController.dispose();
      _tabController = TabController(
        length: tabViews.length,
        vsync: this,
        animationDuration: _tabController.animationDuration,
        initialIndex: _tabController.index.clamp(0, tabViews.length - 1),
      );
      _tabController.addListener(_onTabStateChange);
      _updateActiveNetworkTab();
    }
  }

  void _updateActiveNetworkTab() => _activeNetworkTabNotifier.value = tabName;

  void _initializeTabViews() {
    ContentType? requestContentType, responseContentType;
    if (widget.profileData.request.headers?['content-type']?.firstOrNull
        case String requestContentTypeString) {
      requestContentType = ContentType.parse(requestContentTypeString);
    }
    if (widget.profileData.response.headers?['content-type']?.firstOrNull
        case String responseContentTypeString) {
      responseContentType = ContentType.parse(responseContentTypeString);
    }
    tabViews = [
      //Overview tab
      _Tab(
        tab: Tab(text: 'Overview', height: tabHeight),
        name: 'Overview',
        tabView: _TabViewOverview(
          profileData: widget.profileData,
          tabName: 'Overview',
        ),
      ),

      //Headers tab
      _Tab(
        tab: Tab(text: 'Headers', height: tabHeight),
        name: 'Headers',
        tabView: _TabViewHeaders(
          profileData: widget.profileData,
          tabName: 'Headers',
        ),
      ),

      //Request tab
      if (widget.profileData.request.requestBody.isNotEmpty &&
          !widget.profileData.request.requestInProgress)
        _Tab(
          tab: Tab(text: 'Request', height: tabHeight),
          name: 'Request',
          tabView: _DataPreviewTabView(
            tabName: 'Request',
            data: widget.profileData.request.requestBody,
            contentType: requestContentType,
            dataPreviewExtensions: widget.dataPreviewExtensions,
          ),
        ),

      //Response tab
      if (widget.profileData.response.responseBody.isNotEmpty &&
          widget.profileData.response.responseInProgress == false)
        _Tab(
          tab: Tab(text: 'Response', height: tabHeight),
          name: 'Response',
          tabView: _DataPreviewTabView(
            tabName: 'Response',
            data: widget.profileData.response.responseBody,
            contentType: responseContentType,
            dataPreviewExtensions: widget.dataPreviewExtensions,
          ),
        ),

      if (widget.profileData.request.error case Object error)
        _Tab(
          tab: Tab(text: 'Error', height: tabHeight),
          name: 'Error',
          tabView: Builder(
            builder: (context) {
              return CustomScrollView(
                key: PageStorageKey<String>('error_tab'),
                slivers: [
                  SliverOverlapInjector(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsetsGeometry.all(16),
                    sliver: SliverToBoxAdapter(child: Text('$error')),
                  ),
                ],
              );
            },
          ),
        ),
    ];
  }

  @override
  void dispose() {
    _tabController.dispose();
    _activeNetworkTabNotifier.dispose();
    _networkActionsNotifier.dispose();
    _toolStateNotifier.set(this, notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = InAppDevToolsTheme.of(context);

    final tabbar = TabBar(
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: const EdgeInsets.only(left: 8, right: 8),
      labelPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      indicatorSize: TabBarIndicatorSize.label,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: t.appBarMenuUnderlineColor, width: 2),
        insets: EdgeInsets.zero,
      ),
      dividerColor: Colors.transparent,
      dividerHeight: 1,
      labelColor: const Color(0xFFE0E0E0),
      unselectedLabelColor: const Color(0xFF9E9E9E),
      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      unselectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed) ||
            states.contains(WidgetState.hovered)) {
          return t.appBarToolSelectorBackgroundColor.withValues(alpha: 0.4);
        }
        return null;
      }),
      tabs: tabViews.map((tab) => tab.tab).toList(),
    );

    final tabbarWithActions = SizedBox(
      height: _kTabBarHeight,
      child: Row(
        children: [
          //Tab Bar
          Expanded(child: tabbar),

          //Search and copy buttons
          ListenableBuilder(
            listenable: Listenable.merge([
              _activeNetworkTabNotifier,
              _networkActionsNotifier,
            ]),
            builder: (context, _) {
              final activeTabName = _activeNetworkTabNotifier.value;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Search',
                    visualDensity: VisualDensity.compact,
                    onPressed: _networkActionsNotifier.searchCallback(
                      activeTabName,
                    ),
                    icon: Icon(Icons.search),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _networkActionsNotifier.copyContentCallback(
                      activeTabName,
                    ),
                    icon: Icon(Icons.copy),
                  ),
                ],
              );
            },
          ),

          //Close button
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: widget.popCallback,
            icon: Icon(Icons.close),
          ),
        ],
      ),
    );

    return _NetworkDetailWidgetScope(
      activeNetworkTabNotifier: _activeNetworkTabNotifier,
      networkActionsNotifier: _networkActionsNotifier,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          final handle = NestedScrollView.sliverOverlapAbsorberHandleFor(
            context,
          );

          return [
            SliverOverlapAbsorber(
              handle: handle,
              sliver: SliverPersistentHeader(
                pinned: true,
                floating: false,
                delegate: _NetworkProfileHeaderDelegate(
                  profileData: widget.profileData,
                  onTap: widget.popCallback,
                  tabBarWithActions: tabbarWithActions,
                ),
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: tabViews.indexed
              .map(
                (tab) => ListenableBuilder(
                  key: Key(tab.$1.toString()),
                  listenable: _tabController,
                  builder: (context, child) {
                    return SubordinateScrollControllerProvider(
                      isActive: _tabController.index == tab.$1,
                      child: tab.$2.tabView,
                    );
                  },
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

//################################## Overview tab widget ###################################

class _TabViewOverview extends StatefulWidget {
  const _TabViewOverview({required this.profileData, required this.tabName});
  final NetworkProfileData profileData;
  final String tabName;

  @override
  State<_TabViewOverview> createState() => _TabViewOverviewState();
}

class _TabViewOverviewState extends State<_TabViewOverview>
    with _TabStateChangeListener, AutomaticKeepAliveClientMixin {
  @override
  String get tabName => widget.tabName;

  @override
  bool get wantKeepAlive => true;

  @override
  void onTabActive() {
    _NetworkDetailWidgetScope.of(context).networkActionsNotifier
        .setCopyContentCallback(copyOverviewContent, tabName);
  }

  void copyOverviewContent() {
    final data = widget.profileData;
    final firstLine = '${data.method.toUpperCase()} ${data.uri}';

    final lines = <String>[firstLine, 'Status: ${data.statusCodeWithValue}'];

    if (data.response.headers case {'content-type': [var contentType]}) {
      lines.add('Content Type: $contentType');
    }

    DateTime? startTime;
    DateTime? endTime;
    if (data.request.requestStartedAt case final DateTime requestStartedAt) {
      startTime = requestStartedAt;
    }
    if (data.response.responseEndedAt case final DateTime responseEndedAt) {
      endTime = responseEndedAt;
    }
    if (startTime != null && endTime != null) {
      final responseTime = endTime.difference(startTime);
      lines.add('Response Time: ${responseTime.inMilliseconds} ms');
    }
    if (startTime != null) {
      lines.add('Start Time: ${formatLocalTime(startTime)}');
    }
    if (endTime != null) {
      lines.add('End Time: ${formatLocalTime(endTime)}');
    }

    final content = lines.join('\n');
    InAppDevTools.of(context).copyDataCallback(content);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Duration? responseTime;
    DateTime? startTime;
    DateTime? endTime;
    if (widget.profileData.request.requestStartedAt
        case DateTime requestStartedAt) {
      startTime = requestStartedAt;
    }
    if (widget.profileData.response.responseEndedAt
        case DateTime responseEndedAt) {
      endTime = responseEndedAt;
    }
    if (startTime != null && endTime != null) {
      responseTime = endTime.difference(startTime);
    }
    return CustomScrollView(
      key: PageStorageKey<String>('overview_tab'),
      slivers: [
        SliverOverlapInjector(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          sliver: SliverList.list(
            children: [
              _KeyValueRowWidget(
                keyName: 'Method',
                value: widget.profileData.method.toUpperCase(),
              ),
              _KeyValueRowWidget(
                keyName: 'Request URL',
                value: widget.profileData.uri.toString(),
              ),
              _KeyValueRowWidget(
                keyName: 'Status',
                value: widget.profileData.statusCodeWithValue,
              ),
              if (widget.profileData.response.headers case {
                'content-type': [var contentType],
              })
                _KeyValueRowWidget(keyName: 'Content Type', value: contentType),

              Divider(),
              if (responseTime != null)
                _KeyValueRowWidget(
                  keyName: 'Response Time',
                  value: '${responseTime.inMilliseconds} ms',
                ),
              if (startTime != null)
                _KeyValueRowWidget(
                  keyName: 'Start Time',
                  value: formatLocalTime(startTime),
                ),
              if (endTime != null)
                _KeyValueRowWidget(
                  keyName: 'End Time',
                  value: formatLocalTime(endTime),
                ),
              Divider(),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    InAppDevTools.of(
                      context,
                    ).copyDataCallback(widget.profileData.toCurl());
                  },
                  icon: Icon(Icons.copy),
                  label: Text('cURL Command'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

//################################## Headers tab widget ###################################

class _TabViewHeaders extends StatefulWidget {
  const _TabViewHeaders({required this.profileData, required this.tabName});
  final String tabName;
  final NetworkProfileData profileData;

  @override
  State<_TabViewHeaders> createState() => _TabViewHeadersState();
}

class _TabViewHeadersState extends State<_TabViewHeaders>
    with _TabStateChangeListener, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  String get tabName => widget.tabName;

  late ToolStateNotifier toolStateNotifier;
  bool generalTabExpanded = true;
  bool responseHeadersTabExpanded = true;
  bool requestHeadersTabExpanded = true;

  @override
  void onTabActive() {
    _NetworkDetailWidgetScope.of(context).networkActionsNotifier
        .setCopyContentCallback(copyHeadersContent, tabName);
  }

  void copyHeadersContent() {
    final d = widget.profileData;
    final buffer = StringBuffer()
      ..writeln('${d.method.toUpperCase()} ${d.uri}')
      ..writeln('Status Code: ${d.statusCodeWithValue}');

    if (d.response.headers case Map<String, List<String>> responseHeaders) {
      buffer.writeln();
      buffer.writeln('Response Headers');
      for (final e in responseHeaders.entries) {
        buffer.writeln('${e.key}: ${e.value.join(', ')}');
      }
    }

    if (d.request.headers case Map<String, List<String>> requestHeaders) {
      buffer.writeln();
      buffer.writeln('Request Headers');
      for (final e in requestHeaders.entries) {
        buffer.writeln('${e.key}: ${e.value.join(', ')}');
      }
    }

    final content = buffer.toString().trimRight();
    InAppDevTools.of(context).copyDataCallback(content);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    toolStateNotifier = InAppDevTools.toolStateNotifier(context);
    final oldState = toolStateNotifier.get<_TabViewHeadersState>();
    if (oldState != null) {
      generalTabExpanded = oldState.generalTabExpanded;
      responseHeadersTabExpanded = oldState.responseHeadersTabExpanded;
      requestHeadersTabExpanded = oldState.requestHeadersTabExpanded;
    }
  }

  @override
  void dispose() {
    toolStateNotifier.set(this, notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CustomScrollView(
      key: PageStorageKey<String>('headers_tab'),
      slivers: [
        SliverOverlapInjector(
          handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        ),
        SliverList.list(
          children: [
            ExpansionTile(
              key: PageStorageKey<String>('general_tab'),
              title: Text('General'),
              initiallyExpanded: generalTabExpanded,
              onExpansionChanged: (expanded) {
                setState(() {
                  generalTabExpanded = expanded;
                });
              },
              children: [
                _KeyValueRowWidget(
                  keyName: 'Method',
                  value: widget.profileData.method.toUpperCase(),
                ),
                _KeyValueRowWidget(
                  keyName: 'Request URL',
                  value: widget.profileData.uri.toString(),
                ),
                _KeyValueRowWidget(
                  keyName: 'Status Code',
                  value: widget.profileData.statusCodeWithValue,
                ),
              ],
            ),

            if (widget.profileData.response.headers
                case Map<String, List<String>> headers)
              ExpansionTile(
                key: PageStorageKey<String>('response_headers_tab'),
                title: Text('Response Headers'),
                initiallyExpanded: responseHeadersTabExpanded,
                onExpansionChanged: (expanded) {
                  setState(() {
                    responseHeadersTabExpanded = expanded;
                  });
                },
                children: [
                  for (final header in headers.entries)
                    _KeyValueRowWidget(
                      keyName: header.key,
                      value: header.value.join(', '),
                    ),
                ],
              ),

            if (widget.profileData.request.headers
                case Map<String, List<String>> headers)
              ExpansionTile(
                key: PageStorageKey<String>('request_headers_tab'),
                title: Text('Request Headers'),
                initiallyExpanded: requestHeadersTabExpanded,
                onExpansionChanged: (expanded) {
                  setState(() {
                    requestHeadersTabExpanded = expanded;
                  });
                },
                children: [
                  for (final header in headers.entries)
                    _KeyValueRowWidget(
                      keyName: header.key,
                      value: header.value.join(', '),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

//################################## Payload tab widget ###################################

class _DataPreviewTabView extends StatefulWidget {
  const _DataPreviewTabView({
    required this.tabName,
    required this.data,
    required this.contentType,
    required this.dataPreviewExtensions,
  });
  final String tabName;
  final List<int> data;
  final ContentType? contentType;

  final List<DataPreviewExtension> dataPreviewExtensions;

  @override
  State<_DataPreviewTabView> createState() => __DataPreviewTabViewState();
}

class __DataPreviewTabViewState extends State<_DataPreviewTabView>
    with AutomaticKeepAliveClientMixin, _TabStateChangeListener {
  DataPreviewExtension? _supportedDataPreviewExtension;
  dynamic _previewExtensionData;

  /// Null if the content can't be searched.
  DataPreviewSearch? _search;
  bool _isSearchOpen = false;
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    final dataContext = DataContext(
      data: widget.data,
      contentType: widget.contentType,
    );
    for (final dataPreviewExtension in [
      ...widget.dataPreviewExtensions,
      DefaultDataPreviewExtension(),
    ]) {
      final data = dataPreviewExtension.mayInitialize(dataContext);
      if (data != null) {
        _supportedDataPreviewExtension = dataPreviewExtension;
        _previewExtensionData = data;
        _search = dataPreviewExtension.createSearch(data);
        break;
      }
    }
  }

  @override
  void dispose() {
    _search?.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _openSearch() {
    if (!_isSearchOpen) setState(() => _isSearchOpen = true);
    _searchFocusNode.requestFocus();
  }

  void _closeSearch() {
    _search!.search('');
    setState(() => _isSearchOpen = false);
  }

  @override
  String get tabName => widget.tabName;

  @override
  bool get wantKeepAlive => true;

  @override
  void onTabActive() {
    final copyContenCallback = _supportedDataPreviewExtension
        ?.copyContentCallback
        .call(_previewExtensionData);
    final actions = _NetworkDetailWidgetScope.of(
      context,
    ).networkActionsNotifier;
    actions.setSearchCallback(_search != null ? _openSearch : null, tabName);
    actions.setCopyContentCallback(
      copyContenCallback != null
          ? () {
              final content = copyContenCallback();
              if (content != null) {
                InAppDevTools.of(context).copyDataCallback(content);
              }
            }
          : null,
      tabName,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final preview = _buildPreview();
    final search = _search;
    if (search == null) return preview;
    // The preview starts with a gap as high as the tab bar. Moving it down makes
    // room for the search bar, without previews having to know about it.
    return Stack(
      children: [
        Positioned.fill(
          top: _isSearchOpen ? DataPreviewSearchBar.height : 0,
          child: DataPreviewSearchScope(search: search, child: preview),
        ),
        if (_isSearchOpen)
          Positioned(
            top: _kTabBarHeight,
            left: 0,
            right: 0,
            height: DataPreviewSearchBar.height,
            child: DataPreviewSearchBar(
              search: search,
              focusNode: _searchFocusNode,
              onClose: _closeSearch,
            ),
          ),
      ],
    );
  }

  Widget _buildPreview() {
    return Builder(
      builder: (context) {
        if (_previewExtensionData != null &&
            _supportedDataPreviewExtension != null) {
          return _supportedDataPreviewExtension!.buildPreview(
            context,
            _previewExtensionData,
          );
        }
        return CustomScrollView(
          key: PageStorageKey<String>('data_preview_tab'),
          slivers: [
            SliverOverlapInjector(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
            ),
            DefaultTextStyle(
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [TextSpan(text: 'Data Preview not available')],
                    ),
                  ),
                  Text(
                    'Content Type: ${widget.contentType?.mimeType ?? 'unknown'}',
                  ),
                  Text('Data Size: ${readableSize(widget.data.length)}'),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

//################################## Common widgets ###################################

class _NetworkDetailWidgetScope extends InheritedWidget {
  final ValueNotifier<String> activeNetworkTabNotifier;
  final _NetworkActionsNotifier networkActionsNotifier;
  const _NetworkDetailWidgetScope({
    required this.activeNetworkTabNotifier,
    required this.networkActionsNotifier,
    required super.child,
  });

  @override
  bool updateShouldNotify(_NetworkDetailWidgetScope oldWidget) {
    return oldWidget.activeNetworkTabNotifier != activeNetworkTabNotifier ||
        oldWidget.networkActionsNotifier != networkActionsNotifier;
  }

  static _NetworkDetailWidgetScope of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_NetworkDetailWidgetScope>()!;
  }
}

/// Notifier for the actions of each tab, like copying or searching its content.
class _NetworkActionsNotifier extends ChangeNotifier {
  final Map<String, VoidCallback?> _copyContentCallbacks = {};
  final Map<String, VoidCallback?> _searchCallbacks = {};

  VoidCallback? copyContentCallback(String tabName) =>
      _copyContentCallbacks[tabName];

  void setCopyContentCallback(VoidCallback? callback, String tabName) {
    _copyContentCallbacks[tabName] = callback;
    Future.microtask(notifyListeners);
  }

  /// Null if the content of the tab can't be searched.
  VoidCallback? searchCallback(String tabName) => _searchCallbacks[tabName];

  void setSearchCallback(VoidCallback? callback, String tabName) {
    _searchCallbacks[tabName] = callback;
    Future.microtask(notifyListeners);
  }
}

//################################## Key Value Row Widget ###################################

class _KeyValueRowWidget extends StatelessWidget {
  const _KeyValueRowWidget({required this.keyName, required this.value});
  final String keyName;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: Row(
        spacing: 8,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              keyName,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            flex: 2,
            child: Tooltip(
              message: value,
              onTriggered: () {
                InAppDevTools.of(context).copyDataCallback(value);
              },
              child: Text(value, style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}

mixin _TabStateChangeListener<T extends StatefulWidget> on State<T> {
  String get tabName;
  ValueNotifier<String>? _activeNetworkTabNotifier;
  bool? _lastIsActive;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lastIsActive == null) {
      _activeNetworkTabNotifier ??= _NetworkDetailWidgetScope.of(
        context,
      ).activeNetworkTabNotifier;
      _activeNetworkTabNotifier!.removeListener(_onActiveTabChanged);
      _activeNetworkTabNotifier!.addListener(_onActiveTabChanged);
      _onActiveTabChanged();
    }
  }

  void _onActiveTabChanged() {
    final isActive = _activeNetworkTabNotifier!.value == tabName;
    if (_lastIsActive != isActive) {
      _lastIsActive = isActive;
      if (isActive) {
        onTabActive();
      }
    }
  }

  void onTabActive();

  @override
  void dispose() {
    _activeNetworkTabNotifier?.removeListener(_onActiveTabChanged);
    super.dispose();
  }
}

class _NetworkProfileHeaderDelegate extends SliverPersistentHeaderDelegate {
  _NetworkProfileHeaderDelegate({
    required this.profileData,
    required this.tabBarWithActions,
    required this.onTap,
  });

  final NetworkProfileData profileData;
  final Widget tabBarWithActions;
  final VoidCallback? onTap;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(
      color: Color.fromARGB(255, 39, 39, 39),
      child: Column(
        children: [
          Expanded(
            child: OverflowBox(
              maxHeight: _kRequestRowHeight,
              minHeight: _kRequestRowHeight,
              alignment: Alignment.topCenter,
              fit: OverflowBoxFit.deferToChild,
              child: Transform.translate(
                offset: Offset(0, -shrinkOffset),
                child: _NetworkProfileHeaderWidget(
                  profileData: profileData,
                  onTap: onTap,
                ),
              ),
            ),
          ),
          tabBarWithActions,
        ],
      ),
    );
  }

  @override
  double get maxExtent => _kRequestRowHeight + _kTabBarHeight;

  @override
  double get minExtent => _kTabBarHeight;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return true;
  }
}
