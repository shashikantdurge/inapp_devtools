import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inapp_devtools/flutter_inapp_devtools.dart';
import 'package:flutter_inapp_devtools/src/network_tool/network_profile_data.dart';
import 'package:flutter_inapp_devtools/src/network_tool/network_request_filter.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHeaders extends Fake implements HttpHeaders {
  _FakeHeaders(this._contentType);
  final String _contentType;

  @override
  List<String>? operator [](String name) =>
      name == 'content-type' ? [_contentType] : null;
}

class _FakeRequest extends Fake implements NetworkProfileRequestData {
  @override
  bool get requestInProgress => false;
  @override
  Map<String, List<String>>? get headers => null;
  @override
  List<int> get requestBody => const [];
  @override
  DateTime? get requestStartedAt => null;
  @override
  String? get error => null;
}

class _FakeResponse extends Fake implements NetworkProfileResponseData {
  String? contentType;

  @override
  int? statusCode;

  @override
  String? get reasonPhrase => null;

  @override
  Map<String, List<String>>? get headers => null;
  @override
  List<int> get responseBody => const [];
  @override
  bool get responseInProgress => false;
  @override
  DateTime? get responseEndedAt => null;

  @override
  HttpHeaders? get httpHeaders =>
      contentType == null ? null : _FakeHeaders(contentType!);
}

class _FakeData extends NetworkProfileData {
  _FakeData(
    String url, {
    this.method = 'GET',
    String? contentType,
    int? statusCode,
  }) : uri = Uri.parse(url) {
    response
      ..contentType = contentType
      ..statusCode = statusCode;
  }

  @override
  final String method;
  @override
  final Uri uri;
  @override
  final _FakeRequest request = _FakeRequest();
  @override
  final _FakeResponse response = _FakeResponse();
}

NetworkProfileDataFilter _filter(
  String label, {
  String? group,
  bool enabled = false,
}) => NetworkProfileDataFilter.custom(
  label: label,
  group: group,
  enabled: enabled,
  predicate: (_) => true,
);

List<String> _selected(NetworkFilterSelection selection) => [
  for (final filter in selection.filters)
    if (selection.isSelected(filter)) filter.label,
];

void main() {
  group('NetworkFilterSelection', () {
    test('keeps built-in filters of the same kind or group', () {
      final selection = NetworkFilterSelection.initial([
        NetworkProfileDataFilter.includeDomains({'a.com'}),
        NetworkProfileDataFilter.excludeDomains({'b.com'}),
        NetworkProfileDataFilter.includeMethods({'get'}, group: 'Method'),
        NetworkProfileDataFilter.includeMethods({'post'}, group: 'Method'),
      ]);
      expect(selection.filters.map((f) => f.label), [
        'a.com',
        'Not b.com',
        'GET',
        'POST',
      ]);
    });

    test('a filter with the same group and label replaces the default', () {
      final replacement = _filter('Text', group: 'Content-Type', enabled: true);
      final selection = NetworkFilterSelection.initial([
        ...defaultNetworkFilters,
        replacement,
      ]);
      expect(selection.filters, hasLength(3));
      expect(selection.filters.first, same(replacement));
      expect(_selected(selection), ['Text']);
    });

    test('selected filters narrow the list', () {
      final selection = NetworkFilterSelection.initial([
        NetworkProfileDataFilter.includeDomains({'A.com'}),
        NetworkProfileDataFilter.excludeMethods({'get'}),
      ]);
      expect(
        selection.matches(_FakeData('https://a.com', method: 'POST')),
        isTrue,
      );
      expect(selection.matches(_FakeData('https://a.com')), isFalse);
      expect(
        selection.matches(_FakeData('https://b.com', method: 'POST')),
        isFalse,
      );
    });

    test('allows one or no selection per group', () {
      final a = _filter('A', group: 'G', enabled: true);
      final b = _filter('B', group: 'G', enabled: true);
      final c = _filter('C', enabled: true);
      var selection = NetworkFilterSelection.initial([a, b, c]);
      expect(_selected(selection), ['A', 'C']);
      selection = selection.toggle(b);
      expect(_selected(selection), ['B', 'C']);
      selection = selection.toggle(b);
      expect(_selected(selection), ['C']);
    });

    test('withFilters keeps existing choices', () {
      final selection = NetworkFilterSelection.initial([
        _filter('A', group: 'G'),
        _filter('B', enabled: true),
      ]);
      final updated = selection
          .toggle(selection.filters.first)
          .toggle(selection.filters.last)
          .withFilters([
            _filter('New', group: 'G', enabled: true),
            _filter('A', group: 'G'),
            _filter('B', enabled: true),
          ]);
      expect(_selected(updated), ['A']);
    });
  });

  test('every response belongs to exactly one content type filter', () {
    const expected = {
      'text/html; charset=utf-8': 'Text',
      'application/json': 'Text',
      'Application/Problem+JSON': 'Text',
      'image/png': 'Media',
      'image/svg+xml': 'Media',
      'application/pdf': 'Others',
      'application/octet-stream': 'Others',
      'malformed': 'Others',
      null: 'Others',
    };
    for (final MapEntry(key: contentType, value: label) in expected.entries) {
      final data = _FakeData('https://a.com', contentType: contentType);
      expect(
        defaultNetworkFilters.where((f) => f.matches(data)).map((f) => f.label),
        [label],
        reason: '$contentType',
      );
    }
  });

  testWidgets('scroll view follows items that appear or vanish mid-list', (
    tester,
  ) async {
    final controller = StreamController<List<String>>.broadcast();
    addTearDown(controller.close);
    await tester.pumpWidget(
      MaterialApp(
        home: InAppDevToolsScrollView<String>(
          getItems: () => ['b'],
          itemsStream: controller.stream,
          itemBuilder: (_, info) => Text(info.item),
        ),
      ),
    );

    controller.add(['a', 'b']);
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);

    controller.add(['a']);
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsNothing);
  });

  testWidgets('filter choice filters the list and survives a tool switch', (
    tester,
  ) async {
    await tester.pumpWidget(
      InAppDevTools(
        tools: [
          NetworkTool(
            initialFilters: [
              NetworkProfileDataFilter.excludeMethods({'GET'}, enabled: false),
            ],
          ),
          const LoggingTool(),
        ],
      ),
    );
    NetworkProfiler.instance
      ..profileData(_FakeData('https://a.com/one', statusCode: 200))
      ..profileData(
        _FakeData('https://a.com/two', method: 'POST', statusCode: 200),
      );

    await tester.tap(find.byIcon(Icons.developer_mode));
    await tester.pumpAndSettle();
    expect(find.text('one'), findsOneWidget);
    expect(find.text('two'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not GET'));
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(find.text('two'), findsOneWidget);

    final controller = InAppDevTools.of(
      tester.element(find.byType(NetworkTool)),
    );
    controller.setSelectedToolIndex(1);
    await tester.pumpAndSettle();
    expect(find.byType(NetworkTool), findsNothing);
    controller.setSelectedToolIndex(0);
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(find.text('two'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('searches request URIs and shares the bar with filters', (
    tester,
  ) async {
    await tester.pumpWidget(
      InAppDevTools(
        tools: [
          NetworkTool(
            initialFilters: [
              NetworkProfileDataFilter.excludeMethods({'GET'}, enabled: false),
            ],
          ),
        ],
      ),
    );
    NetworkProfiler.instance
      ..profileData(_FakeData('https://a.com/alpha', statusCode: 200))
      ..profileData(
        _FakeData('https://a.com/beta', method: 'POST', statusCode: 200),
      )
      ..profileData(_FakeData('https://a.com/alphabet', statusCode: 200));

    await tester.tap(find.byIcon(Icons.developer_mode));
    await tester.pumpAndSettle();

    final searchButton = tester.getCenter(find.byTooltip('Search requests'));
    final filterButton = tester.getCenter(find.byIcon(Icons.filter_list));
    expect(searchButton.dx, lessThan(filterButton.dx));

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    expect(find.text('Not GET'), findsOneWidget);

    await tester.tap(find.byTooltip('Search requests'));
    await tester.pumpAndSettle();
    expect(find.text('Not GET'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).textInputAction,
      TextInputAction.done,
    );
    expect(find.byTooltip('Previous match'), findsNothing);
    expect(find.byTooltip('Next match'), findsNothing);

    await tester.enterText(find.byType(TextField), 'ALPHA');
    await tester.pumpAndSettle();
    expect(find.text('2 requests'), findsOneWidget);
    expect(find.text('alpha'), findsOneWidget);
    expect(find.text('alphabet'), findsOneWidget);
    expect(find.text('beta'), findsNothing);

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Not GET'), findsOneWidget);
    await tester.tap(find.text('Not GET'));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsNothing);
    expect(find.text('alphabet'), findsNothing);

    await tester.tap(find.byTooltip('Search requests'));
    await tester.pumpAndSettle();
    expect(find.text('Not GET'), findsNothing);
    expect(find.text('0 requests'), findsOneWidget);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('beta'), findsOneWidget);

    await tester.tap(find.text('beta'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Search requests'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Show filters'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
