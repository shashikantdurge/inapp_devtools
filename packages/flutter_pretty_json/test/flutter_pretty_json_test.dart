import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_pretty_json/flutter_pretty_json.dart';
import 'package:flutter_pretty_json/src/json_tree_data.dart';
import 'package:flutter_test/flutter_test.dart';

const _json =
    r'{"user":{"name":"A\nB","tags":["x",1,null]},"empty":{},"ok":true}';

String _largeJson(int count) => jsonEncode({
  'items': [
    for (var i = 0; i < count; i++)
      {
        'id': i,
        'tags': ['a', 'b'],
      },
  ],
});

Widget _app(
  String json, {
  bool expanded = true,
  int? expandDepth,
  CopyContentCallback? onCopy,
  ScrollController? controller,
}) => MaterialApp(
  home: Scaffold(
    body: PrettyJson(
      encodedJson: json,
      expanded: expanded,
      expandDepth: expandDepth,
      copyContentCallback: onCopy ?? (_) {},
      verticalDetails: ScrollableDetails.vertical(controller: controller),
    ),
  ),
);

/// Waits for a document that is parsed in the background.
Future<void> _pumpUntilParsed(WidgetTester tester) async {
  final indicator = find.byType(CircularProgressIndicator);
  expect(indicator, findsOneWidget);
  for (var i = 0; i < 500 && indicator.evaluate().isNotEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(indicator, findsNothing);
}

Future<void> _selectMenu(WidgetTester tester, Finder row, String item) async {
  await tester.longPress(row);
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

List<int> _visibleLines(JsonTree tree) => [
  for (var row = 0; row < tree.rowCount; row++) tree.nodeAt(row).lineNumber,
];

void main() {
  group('JsonTree', () {
    test('lists the document line by line', () {
      final nodes = JsonDocument.parse(_json).nodes;
      expect(
        nodes.map((node) => (node.depth, node.keyText, node.isClosingBracket)),
        [
          (0, null, false),
          (1, '"user"', false),
          (2, '"name"', false),
          (2, '"tags"', false),
          (3, '[0]', false),
          (3, '[1]', false),
          (3, '[2]', false),
          (2, null, true),
          (1, null, true),
          (1, '"empty"', false),
          (1, '"ok"', false),
          (0, null, true),
        ],
      );
      expect(nodes[2].literal, r'"A\nB"');
      expect(nodes[2].copyableValue, 'A\nB');
      expect(nodes[6].propertyPath, '["user"]["tags"][2]');
      expect(nodes[1].preview, 'name: A\nB, tags: [x, 1, null]');
      expect(nodes[9].isExpandable, isFalse);
    });

    test('expands and collapses', () {
      final tree = JsonTree(JsonDocument.parse(_json), expandDepth: 1);
      final [root, user, _, tags, ...] = tree.document.nodes;
      expect(_visibleLines(tree), [1, 2, 10, 11, 12]);

      // A nested node keeps its state while its parent is collapsed.
      tree.setExpanded(user, true);
      expect(_visibleLines(tree), [1, 2, 3, 4, 9, 10, 11, 12]);
      tree.setExpanded(tags, true);
      tree.setExpanded(user, false);
      tree.setExpanded(user, true);
      expect(tree.rowCount, 12);
      expect(tree.rowsOf(tags), (start: 3, end: 8));

      tree.setAllExpanded(root, false);
      expect(_visibleLines(tree), [1]);
      tree.setExpanded(root, true);
      expect(_visibleLines(tree), [1, 2, 10, 11, 12]);
      tree.setAllExpanded(root, true);
      expect(tree.rowCount, 12);
    });

    test('preview is bounded for large values', () {
      final document = JsonDocument.parse(_largeJson(10000));
      expect(document.nodes.first.preview.length, lessThan(500));
    });
  });

  testWidgets('toggles a node by tapping its line number', (tester) async {
    await tester.pumpWidget(_app(_json));
    expect(find.text('"ok" : true'), findsOneWidget);
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('"name"'), findsNothing);
    expect(find.text('"ok" : true'), findsOneWidget);
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('"name"'), findsOneWidget);
  });

  testWidgets('copies from the menu', (tester) async {
    final copied = <String>[];
    await tester.pumpWidget(_app(_json, onCopy: copied.add));
    final row = find.textContaining('"name"');
    for (final item in [
      'Copy Value',
      'Copy Name',
      'Copy property path',
      'Copy string as JSON literal',
    ]) {
      await _selectMenu(tester, row, item);
    }
    expect(copied, ['A\nB', '"name"', '["user"]["name"]', r'"A\nB"']);
  });

  testWidgets('follows changes of expanded and expandDepth', (tester) async {
    await tester.pumpWidget(_app(_json, expandDepth: 1));
    expect(find.textContaining('"name"'), findsNothing);
    await tester.pumpWidget(_app(_json));
    expect(find.textContaining('"name"'), findsOneWidget);
    await tester.pumpWidget(_app(_json, expanded: false));
    expect(find.text('"ok" : true'), findsNothing);
  });

  testWidgets('expands and collapses a large document, building only the rows '
      'on screen', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(_largeJson(20000), expandDepth: 1, controller: controller),
    );
    await _pumpUntilParsed(tester);
    expect(controller.position.maxScrollExtent, 0);

    await _selectMenu(tester, find.text('{'), 'Expand all');
    expect(find.text('"id" : 0'), findsOneWidget);
    expect(find.byType(VerticalDivider).evaluate().length, lessThan(300));

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('"id" : 19999'), findsOneWidget);

    // Collapsing from the end must move back to where there is content.
    await _selectMenu(tester, find.text('}').last, 'Collapse all');
    expect(controller.offset, 0);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolls by dragging inside a NestedScrollView', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NestedScrollView(
            headerSliverBuilder: (_, _) => [
              const SliverToBoxAdapter(child: SizedBox(height: 200)),
            ],
            body: Builder(
              builder: (context) => PrettyJson(
                encodedJson: _largeJson(100),
                verticalDetails: ScrollableDetails.vertical(
                  controller: PrimaryScrollController.of(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final top = tester.getTopLeft(find.byType(PrettyJson)).dy;
    expect(top, 200);
    for (var i = 0; i < 4; i++) {
      await tester.dragFrom(const Offset(400, 500), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    expect(tester.getTopLeft(find.byType(PrettyJson)).dy, 0);
    expect(find.text('"id" : 0'), findsNothing);
    expect(find.textContaining('"id"'), findsWidgets);
  });

  testWidgets('ignores a background parse that is outdated', (tester) async {
    await tester.pumpWidget(_app(_largeJson(5000)));
    await tester.pumpWidget(_app('{"new":1}'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
    expect(find.text('"new" : 1'), findsOneWidget);
  });

  testWidgets('reports malformed JSON', (tester) async {
    await tester.pumpWidget(_app('{"a":'));
    expect(tester.takeException(), isFormatException);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app('${_largeJson(5000)}!'));
    await _pumpUntilParsed(tester);
    expect(tester.takeException(), isFormatException);
  });
}
