import 'package:flutter/material.dart';
import 'package:flutter_inapp_devtools/flutter_inapp_devtools.dart';
import 'package:flutter_inapp_devtools/src/logging_tool/logging_title.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _openLogging(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    InAppDevTools(
      tools: [
        LoggingTool(
          initialFilters: [
            LogRecordFilter.custom(
              label: 'Auth',
              enabled: false,
              predicate: (record) => record.loggerName.contains('auth'),
            ),
          ],
        ),
      ],
    ),
  );
  Logger.root.level = Level.ALL;
  Logger('app').info('User signed in');
  Logger('app.auth').warning('Cache miss');
  Logger('app').severe('Request failed', StateError('boom'));
  await tester.tap(find.byIcon(Icons.developer_mode));
  await tester.pumpAndSettle();
}

void main() {
  test('log title matches the list row and ignores case when cached', () {
    final info = LogRecord(Level.INFO, 'User signed in', 'app');
    expect(logRecordTitle(info), 'User signed in');
    expect(logRecordTitleLowerCase(info), 'user signed in');

    final error = StateError('boom');
    final severe = LogRecord(Level.SEVERE, error.toString(), 'app', error);
    expect(logRecordTitle(severe), 'StateError');
  });

  testWidgets('filters and searches the logging list', (tester) async {
    await _openLogging(tester);

    expect(find.text('User signed in'), findsOneWidget);
    expect(find.text('Cache miss'), findsOneWidget);
    expect(find.text('Request failed'), findsOneWidget);

    final searchButton = tester.getCenter(find.byTooltip('Search logs'));
    final filterButton = tester.getCenter(find.byIcon(Icons.filter_list));
    expect(searchButton.dx, lessThan(filterButton.dx));

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    expect(find.text('INFO'), findsWidgets);
    expect(find.text('WARNING'), findsWidgets);
    expect(find.text('SEVERE'), findsWidgets);
    expect(find.text('Auth'), findsOneWidget);

    final infoFilter = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.text('INFO'),
    );
    await tester.ensureVisible(infoFilter);
    await tester.tap(infoFilter);
    await tester.pumpAndSettle();
    expect(find.text('User signed in'), findsOneWidget);
    expect(find.text('Cache miss'), findsNothing);
    expect(find.text('Request failed'), findsNothing);

    await tester.tap(find.byTooltip('Search logs'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'SIGNED');
    await tester.pumpAndSettle();
    expect(find.text('1 log'), findsOneWidget);
    expect(find.text('User signed in'), findsOneWidget);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    await tester.ensureVisible(infoFilter);
    await tester.tap(infoFilter);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Auth'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auth'));
    await tester.pumpAndSettle();
    expect(find.text('User signed in'), findsNothing);
    expect(find.text('Cache miss'), findsOneWidget);

    await tester.tap(find.byTooltip('Search logs'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'cache');
    await tester.pumpAndSettle();
    expect(find.text('1 log'), findsOneWidget);
    expect(find.text('Cache miss'), findsOneWidget);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.text('Cache miss'), findsOneWidget);
    expect(find.text('User signed in'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
