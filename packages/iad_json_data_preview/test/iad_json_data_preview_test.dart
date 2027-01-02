import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inapp_devtools/flutter_inapp_devtools.dart';
// ignore: implementation_imports
import 'package:flutter_inapp_devtools/src/network_tool/network_profile_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iad_json_data_preview/iad_json_data_preview.dart';

class _FakeRequest extends Fake implements NetworkProfileRequestData {
  @override
  List<int> get requestBody => const [];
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
  _FakeResponse(this.responseBody);

  @override
  final List<int> responseBody;
  @override
  bool get responseInProgress => false;
  @override
  Map<String, List<String>>? get headers => {
    'content-type': ['application/json; charset=utf-8'],
  };
  @override
  DateTime? get responseEndedAt => null;
  @override
  int? get statusCode => 200;
}

class _FakeData extends NetworkProfileData {
  _FakeData(Object? json)
    : response = _FakeResponse(utf8.encode(jsonEncode(json)));

  @override
  String get method => 'GET';
  @override
  Uri get uri => Uri.parse('https://example.com/data');
  @override
  final NetworkProfileRequestData request = _FakeRequest();
  @override
  final NetworkProfileResponseData response;
}

void main() {
  testWidgets(
    'searches a JSON response in the Network tool',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        InAppDevTools(
          tools: [
            NetworkTool(dataPreviewExtensions: [IadJsonDataPreview()]),
          ],
        ),
      );
      NetworkProfiler.instance.profileData(
        _FakeData({
          'users': [
            for (var i = 0; i < 300; i++)
              {'id': i, 'name': i % 100 == 99 ? 'Needle $i' : 'User $i'},
          ],
        }),
      );
      InAppDevTools.of(
        tester.element(find.byIcon(Icons.developer_mode)),
      ).setPanelMode(InAppDevToolsPanelWindowMode.maximized);
      await tester.pumpAndSettle();
      await tester.tap(find.text('data'));
      await tester.pumpAndSettle();
      final tab = find.widgetWithText(Tab, 'Response');
      await tester.ensureVisible(tab);
      await tester.pumpAndSettle();
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(find.text('"id" : 0'), findsOneWidget);

      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(TextField));
      expect(
        tester.getTopLeft(find.text('{').first).dy,
        greaterThan(bar.bottom),
      );

      await tester.enterText(find.byType(TextField), 'needle');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      // Typing one more letter must leave the match where it is.
      final firstMatch = find.text('"name" : "Needle 99"');
      final matchTop = tester.getTopLeft(firstMatch).dy;
      await tester.enterText(find.byType(TextField), 'needl');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(firstMatch).dy, matchTop);
      await tester.enterText(find.byType(TextField), 'needle');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      for (final (position, name) in [
        ('1/3', 'Needle 99'),
        ('2/3', 'Needle 199'),
        ('3/3', 'Needle 299'),
        ('1/3', 'Needle 99'),
      ]) {
        expect(find.text(position), findsOneWidget);
        final match = tester.getRect(find.text('"name" : "$name"'));
        expect(
          match.top,
          greaterThan(tester.getRect(find.byType(TextField)).bottom),
        );
        expect(match.bottom, lessThan(800));
        await tester.tap(find.byTooltip('Next match'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets('scrolls a long JSON preview after searching the middle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      InAppDevTools(
        tools: [
          NetworkTool(dataPreviewExtensions: [IadJsonDataPreview()]),
        ],
      ),
    );
    NetworkProfiler.instance.profileData(
      _FakeData({
        'users': [
          for (var i = 0; i < 1600; i++) {'id': i, 'name': 'User $i'},
        ],
      }),
    );
    InAppDevTools.of(
      tester.element(find.byIcon(Icons.developer_mode)),
    ).setPanelMode(InAppDevToolsPanelWindowMode.maximized);
    await tester.pumpAndSettle();
    await tester.tap(find.text('data'));
    await tester.pumpAndSettle();
    final tab = find.widgetWithText(Tab, 'Response');
    await tester.ensureVisible(tab);
    await tester.pumpAndSettle();
    await tester.tap(tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 800; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.text('"id" : 0').evaluate().isNotEmpty) break;
    }
    expect(find.text('"id" : 0'), findsOneWidget);

    double pixels() => tester
        .state<TwoDimensionalScrollableState>(
          find.byType(TwoDimensionalScrollable),
        )
        .verticalScrollable
        .position
        .pixels;

    final center = tester.getCenter(find.text('"id" : 0'));
    await tester.dragFrom(center, const Offset(0, -240));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(pixels(), greaterThan(100));

    await tester.tap(find.byTooltip('Search'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField), 'User 800');
    await tester.pump(const Duration(milliseconds: 250));
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 5));
      if (find.text('"name" : "User 800"').evaluate().isNotEmpty) break;
    }
    expect(find.text('"name" : "User 800"'), findsOneWidget);
    final searched = pixels();
    expect(searched, greaterThan(1000));

    await tester.dragFrom(
      tester.getCenter(find.text('"name" : "User 800"')),
      const Offset(0, -240),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final scrolledDown = pixels();
    expect(scrolledDown, greaterThan(searched));

    await tester.dragFrom(
      tester.getCenter(find.byType(CustomScrollView).last),
      const Offset(0, 240),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(pixels(), lessThan(scrolledDown));
    expect(tester.takeException(), isNull);
  });
}
