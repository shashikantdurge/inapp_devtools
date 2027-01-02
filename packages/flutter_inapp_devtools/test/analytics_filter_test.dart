import 'package:flutter/material.dart';
import 'package:flutter_inapp_devtools/flutter_inapp_devtools.dart';
import 'package:flutter_inapp_devtools/src/analytics_tool/analytics_filter.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _openAnalytics(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    InAppDevTools(
      initialSelectedToolIndex: 0,
      tools: [
        AnalyticsTool(
          initialFilters: [
            AnalyticsProfileDataFilter.custom(
              label: 'Checkout',
              enabled: false,
              predicate: (data) =>
                  data.title.toLowerCase().contains('checkout'),
            ),
          ],
        ),
      ],
    ),
  );
  AnalyticsProfiler.instance
    ..logEvent('button_tap')
    ..logScreenView('CheckoutScreen')
    ..setUserProperty('plan', 'pro')
    ..setGlobalParameters({'env': 'debug'})
    ..setUserId('user-1');
  await tester.tap(find.byIcon(Icons.developer_mode));
  await tester.pumpAndSettle();
}

void main() {
  test('type filters match one analytics entry kind', () {
    final event = AnalyticsProfileData.event(
      name: 'button_tap',
      loggedAt: DateTime(2026),
    );
    expect(
      defaultAnalyticsFilters
          .where((f) => f.matches(event))
          .map((f) => f.label),
      ['Event'],
    );
    expect(event.title, 'button_tap');
    expect(
      AnalyticsProfileData.userProperty(
        name: 'plan',
        value: 'pro',
        loggedAt: DateTime(2026),
      ).title,
      'plan=pro',
    );
  });

  testWidgets('filters and searches the analytics list', (tester) async {
    await _openAnalytics(tester);

    expect(find.text('button_tap'), findsOneWidget);
    expect(find.text('CheckoutScreen'), findsOneWidget);

    final searchButton = tester.getCenter(find.byTooltip('Search analytics'));
    final filterButton = tester.getCenter(find.byIcon(Icons.filter_list));
    expect(searchButton.dx, lessThan(filterButton.dx));

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    expect(find.text('Event'), findsOneWidget);
    expect(find.text('Screen view'), findsOneWidget);
    expect(find.text('User property'), findsOneWidget);
    expect(find.text('Global params'), findsOneWidget);
    expect(find.text('User ID'), findsOneWidget);
    expect(find.text('Checkout'), findsOneWidget);

    await tester.tap(find.text('Screen view'));
    await tester.pumpAndSettle();
    expect(find.text('CheckoutScreen'), findsOneWidget);
    expect(find.text('button_tap'), findsNothing);
    expect(find.text('plan=pro'), findsNothing);

    await tester.tap(find.byTooltip('Search analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Screen view'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'checkout');
    await tester.pumpAndSettle();
    expect(find.text('1 entry'), findsOneWidget);
    expect(find.text('CheckoutScreen'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('0 entries'), findsOneWidget);
    expect(find.text('CheckoutScreen'), findsNothing);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('CheckoutScreen'), findsOneWidget);
    expect(find.text('button_tap'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
