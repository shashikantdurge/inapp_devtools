import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inapp_devtools/flutter_inapp_devtools.dart';
import 'package:flutter_inapp_devtools/src/network_tool/data_preview_search_bar.dart';
import 'package:flutter_inapp_devtools/src/network_tool/highlighted_text.dart';
import 'package:flutter_inapp_devtools/src/network_tool/network_profile_data.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRequest extends Fake implements NetworkProfileRequestData {
  _FakeRequest(this.requestBody);

  @override
  final List<int> requestBody;
  @override
  bool get requestInProgress => false;
  @override
  Map<String, List<String>>? get headers => null;
  @override
  DateTime? get requestStartedAt => null;
  @override
  String? get error => null;
}

class _FakeResponse extends Fake implements NetworkProfileResponseData {
  _FakeResponse(this.responseBody, this.contentType);

  final String contentType;
  @override
  final List<int> responseBody;
  @override
  bool get responseInProgress => false;
  @override
  Map<String, List<String>>? get headers => {
    'content-type': [contentType],
  };
  @override
  DateTime? get responseEndedAt => null;
  @override
  int? get statusCode => 200;
}

class _FakeData extends NetworkProfileData {
  _FakeData({String request = '', required String response, String? type})
    : request = _FakeRequest(utf8.encode(request)),
      response = _FakeResponse(utf8.encode(response), type ?? 'text/plain');

  @override
  String get method => 'GET';
  @override
  Uri get uri => Uri.parse('https://example.com/data');
  @override
  final NetworkProfileRequestData request;
  @override
  final NetworkProfileResponseData response;
}

/// A preview written before search was supported.
class _UnsearchablePreview extends DataPreviewExtension<String> {
  @override
  String? mayInitialize(DataContext dataContext) => 'custom';

  @override
  Widget buildPreview(BuildContext context, String data) => Text(data);
}

/// Opens the details of a request with [data] in the maximized panel.
Future<void> _openDetails(
  WidgetTester tester,
  NetworkProfileData data, {
  List<DataPreviewExtension> extensions = const [],
  InAppDevToolsPanelWindowMode mode = InAppDevToolsPanelWindowMode.maximized,
}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    InAppDevTools(tools: [NetworkTool(dataPreviewExtensions: extensions)]),
  );
  NetworkProfiler.instance.profileData(data);
  InAppDevTools.of(
    tester.element(find.byIcon(Icons.developer_mode)),
  ).setPanelMode(mode);
  await tester.pumpAndSettle();
  await tester.tap(find.text('data'));
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String name) async {
  final tab = find.widgetWithText(Tab, name);
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.tap(find.byTooltip('Search'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), query);
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
}

bool _isSearchEnabled(WidgetTester tester) =>
    tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.search),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed !=
    null;

/// Where the current match is on screen.
Rect _currentMatch(WidgetTester tester) {
  final text = tester.renderObject<RenderHighlightedText>(
    find.byType(HighlightedText),
  );
  return MatrixUtils.transformRect(
    text.getTransformTo(null),
    text.currentMatch!,
  );
}

final _longText = [
  for (var i = 0; i < 1000; i++) i % 300 == 299 ? 'Needle $i' : 'line $i',
].join('\n');

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets(
      'searches the visible tab on ${platform.name}',
      (tester) async {
        await _openDetails(
          tester,
          _FakeData(request: 'my needle', response: _longText),
        );
        expect(_isSearchEnabled(tester), isFalse);
        await _openTab(tester, 'Headers');
        expect(_isSearchEnabled(tester), isFalse);

        await _openTab(tester, 'Response');
        await _search(tester, 'needle');
        expect(find.text('1/3'), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField)).textInputAction,
          TextInputAction.next,
        );
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        expect(find.text('2/3'), findsOneWidget);
        await tester.tap(find.byTooltip('Previous match'));
        await tester.pumpAndSettle();
        expect(find.text('1/3'), findsOneWidget);
        final bar = tester.getRect(find.byType(DataPreviewSearchBar));
        void expectMatchVisible() {
          final match = _currentMatch(tester);
          expect(match.top, greaterThanOrEqualTo(bar.bottom));
          expect(match.bottom, lessThanOrEqualTo(800));
        }

        expectMatchVisible();
        for (final (tooltip, position) in [
          ('Next match', '2/3'),
          ('Next match', '3/3'),
          ('Next match', '1/3'),
          ('Previous match', '3/3'),
        ]) {
          await tester.tap(find.byTooltip(tooltip));
          await tester.pumpAndSettle();
          expect(find.text(position), findsOneWidget);
          expectMatchVisible();
        }
        // Stays below the tab bar while scrolling.
        final tabBar = tester.getRect(find.byType(TabBar));
        final top = tester.getTopLeft(find.byType(DataPreviewSearchBar)).dy;
        expect(top - tabBar.bottom, inInclusiveRange(0, 8));

        // The other tab has its own search.
        await _openTab(tester, 'Request');
        expect(find.byType(DataPreviewSearchBar), findsNothing);
        await _search(tester, 'needle');
        expect(find.text('1/1'), findsOneWidget);

        await _openTab(tester, 'Response');
        expect(find.text('3/3'), findsOneWidget);
        await tester.tap(find.byTooltip('Close search'));
        await tester.pumpAndSettle();
        expect(find.byType(DataPreviewSearchBar), findsNothing);
        expect(
          tester.widget<HighlightedText>(find.byType(HighlightedText)).starts,
          isEmpty,
        );
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets('is disabled for content without searchable text', (
    tester,
  ) async {
    await _openDetails(
      tester,
      _FakeData(response: 'text'),
      extensions: [_UnsearchablePreview()],
    );
    await _openTab(tester, 'Response');
    expect(find.text('custom'), findsOneWidget);
    expect(_isSearchEnabled(tester), isFalse);
  });

  testWidgets('keeps the match in view while the query is refined', (
    tester,
  ) async {
    final text = [
      for (var i = 0; i < 400; i++) i == 250 ? 'beautiful view' : 'line $i',
    ].join('\n');
    await _openDetails(tester, _FakeData(response: text));
    await _openTab(tester, 'Response');
    await _search(tester, 'beau');
    double offset() => tester
        .state<ScrollableState>(
          find
              .ancestor(
                of: find.byType(HighlightedText),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .pixels;
    final scrolled = offset();
    expect(scrolled, greaterThan(0));

    await tester.enterText(find.byType(TextField), 'beaut');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(offset(), scrolled);
    expect(find.text('1/1'), findsOneWidget);
  });

  testWidgets('stays above the keyboard', (tester) async {
    await _openDetails(
      tester,
      _FakeData(response: _longText),
      mode: InAppDevToolsPanelWindowMode.windowed,
    );
    await _openTab(tester, 'Response');
    await _search(tester, 'needle');
    final before = tester.getRect(find.byType(NetworkTool));

    tester.view.viewInsets = const FakeViewPadding(bottom: 500);
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byType(NetworkTool));
    expect(panel.bottom, lessThanOrEqualTo(300));
    expect(panel.height, before.height);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(NetworkTool)), before);
  });
}
