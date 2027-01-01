import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_pretty_json/flutter_pretty_json.dart';
import 'package:flutter_pretty_json/src/highlighted_text.dart';
import 'package:flutter_test/flutter_test.dart';

final _json = jsonEncode({
  'name': 'Anna',
  'tags': ['banana', 10],
  'nested': {
    'deep': {'fruit': 'Banana'},
  },
});

Widget _app(
  String json,
  PrettyJsonSearchController search, {
  bool expanded = true,
  bool withBar = false,
  VoidCallback? onClose,
  ScrollDetails? details,
}) => MaterialApp(
  theme: ThemeData.dark(),
  home: Scaffold(
    body: Column(
      children: [
        if (withBar) PrettyJsonSearchBar(controller: search, onClose: onClose),
        Expanded(
          child: PrettyJson(
            encodedJson: json,
            expanded: expanded,
            searchController: search,
            verticalDetails: ScrollableDetails.vertical(
              controller: details?.vertical,
            ),
            horizontalDetails: ScrollableDetails.horizontal(
              controller: details?.horizontal,
            ),
          ),
        ),
      ],
    ),
  ),
);

typedef ScrollDetails = ({
  ScrollController vertical,
  ScrollController horizontal,
});

PrettyJsonSearchController _controller({String query = ''}) {
  final controller = PrettyJsonSearchController(query: query);
  addTearDown(controller.dispose);
  return controller;
}

ScrollDetails _scrollDetails() {
  final details = (
    vertical: ScrollController(),
    horizontal: ScrollController(),
  );
  addTearDown(details.vertical.dispose);
  addTearDown(details.horizontal.dispose);
  return details;
}

/// The highlighted parts of the texts on screen, the current one in brackets.
List<String> _highlights(WidgetTester tester) => [
  for (final element in find.byType(HighlightedText).evaluate())
    if (element.widget case final HighlightedText widget)
      for (final (i, start) in widget.starts.indexed)
        () {
          final text = (widget.child as Text).textSpan!.toPlainText();
          final match = text.substring(start, start + widget.length);
          return i == widget.current ? '[$match]' : match;
        }(),
];

Future<void> _pumpUntilFound(
  WidgetTester tester,
  PrettyJsonSearchController search,
) async {
  for (var i = 0; i < 1000 && search.isSearching; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(search.isSearching, isFalse);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('finds names and values ignoring case', (tester) async {
    final search = _controller();
    await tester.pumpWidget(_app(_json, search));
    expect(search.currentMatch, isNull);

    search.search('BANANA');
    await tester.pumpAndSettle();
    expect(search.matchCount, 2);
    expect(_highlights(tester), ['[banana]', 'Banana']);
    search.next();
    await tester.pumpAndSettle();
    expect(_highlights(tester), ['banana', '[Banana]']);
    search.next();
    expect(search.currentMatch, 0);
    search.previous();
    expect(search.currentMatch, 1);

    // As displayed, but without array indices.
    search.search('"name" : "a');
    expect(search.matchCount, 1);
    search.search('1');
    expect(search.matchCount, 1);
    search.search('.');
    expect(search.matchCount, 0);

    search.clear();
    await tester.pumpAndSettle();
    expect(_highlights(tester), isEmpty);
  });

  testWidgets('expands only the parents of the current match', (tester) async {
    final search = _controller();
    await tester.pumpWidget(_app(_json, search, expanded: false));
    search.search('banana');
    await tester.pumpAndSettle();
    expect(search.matchCount, 2);
    expect(_highlights(tester), ['[banana]']);
    expect(find.textContaining('"deep"'), findsNothing);
    search.next();
    await tester.pumpAndSettle();
    expect(_highlights(tester), ['banana', '[Banana]']);
  });

  testWidgets('searches a new document and a new controller', (tester) async {
    final search = _controller(query: 'x');
    await tester.pumpWidget(_app('{"a":"x"}', search));
    await tester.pumpAndSettle();
    expect(search.matchCount, 1);
    await tester.pumpWidget(_app('["x","y","x"]', search));
    await tester.pumpAndSettle();
    expect(search.matchCount, 2);

    final other = _controller(query: 'y');
    await tester.pumpWidget(_app('["x","y","x"]', other));
    await tester.pumpAndSettle();
    expect(search.matchCount, 0);
    expect(_highlights(tester), ['[y]']);

    await tester.pumpWidget(const SizedBox());
    expect(other.matchCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolls to matches in both directions', (tester) async {
    final search = _controller();
    final details = _scrollDetails();
    final json = jsonEncode([
      for (var i = 0; i < 500; i++) i == 400 ? '${'-' * 500}needle' : 'row $i',
      'needle',
    ]);
    await tester.pumpWidget(_app(json, search, details: details));
    search.search('needle');
    await tester.pumpAndSettle();
    expect(details.vertical.offset, greaterThan(5000));
    expect(details.horizontal.offset, greaterThan(1000));
    expect(_highlights(tester), contains('[needle]'));

    search.next();
    await tester.pumpAndSettle();
    expect(details.vertical.offset, details.vertical.position.maxScrollExtent);
    expect(details.horizontal.offset, 0);

    // Goes back to the only match after scrolling away.
    search.search('row 250');
    await tester.pumpAndSettle();
    final offset = details.vertical.offset;
    details.vertical.jumpTo(0);
    search.next();
    await tester.pumpAndSettle();
    expect(details.vertical.offset, offset);
  });

  testWidgets('searches a large document in steps', (tester) async {
    final search = _controller();
    final json = jsonEncode([
      for (var i = 0; i < 60000; i++) {'id': i, 'name': 'item number $i'},
    ]);
    await tester.pumpWidget(_app(json, search, expanded: false));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 3)),
    );
    await tester.pump();
    search.search('e');
    expect(search.isSearching, isTrue);
    search.search('number');
    await _pumpUntilFound(tester, search);
    expect(search.matchCount, 60000);
    search.previous();
    await tester.pumpAndSettle();
    expect(_highlights(tester), ['[number]']);
  });

  testWidgets('goes through matches in a very long string', (tester) async {
    final search = _controller();
    final details = _scrollDetails();
    final json = jsonEncode({'data': 'abcdefghij' * 50000});
    await tester.pumpWidget(_app(json, search, details: details));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    search.search('a');
    await _pumpUntilFound(tester, search);
    expect(search.matchCount, 50002);
    for (final move in [search.next, search.previous, search.previous]) {
      move();
      await tester.pumpAndSettle();
    }
    expect(details.horizontal.offset, greaterThan(100000));
  });

  testWidgets('keeps the match in view while the query is refined', (
    tester,
  ) async {
    final search = _controller();
    final details = _scrollDetails();
    final json = jsonEncode([
      for (var i = 0; i < 400; i++) i == 250 ? 'beautiful' : 'row $i',
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NestedScrollView(
            headerSliverBuilder: (_, _) => [
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
            body: Column(
              children: [
                PrettyJsonSearchBar(controller: search),
                Expanded(
                  child: PrettyJson(
                    encodedJson: json,
                    searchController: search,
                    verticalDetails: ScrollableDetails.vertical(
                      controller: details.vertical,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'beau');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    final scrolled = details.vertical.offset;
    expect(scrolled, greaterThan(0));

    await tester.enterText(find.byType(TextField), 'beaut');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(details.vertical.offset, scrolled);
    expect(find.text('1/1'), findsOneWidget);
  });

  testWidgets('search bar', (tester) async {
    final search = _controller();
    var isClosed = false;
    await tester.pumpWidget(
      _app(_json, search, withBar: true, onClose: () => isClosed = true),
    );
    IconButton button(String tooltip) => tester.widget(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    expect(button('Next match').onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'banana');
    expect(search.query, isEmpty);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('1/2'), findsOneWidget);
    await tester.tap(find.byTooltip('Next match'));
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(find.text('1/2'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
      isTrue,
    );

    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(find.text('0/0'), findsOneWidget);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(isClosed, isTrue);
    expect(search.query, isEmpty);
  });
}
