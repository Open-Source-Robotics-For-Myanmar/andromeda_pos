import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/cashier_page.dart';
import 'package:andromeda_pos/screens/home_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:andromeda_pos/utils/layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  test('window classes use compact, medium and expanded width breakpoints', () {
    expect(windowSizeClassForWidth(599), WindowSizeClass.compact);
    expect(windowSizeClassForWidth(600), WindowSizeClass.medium);
    expect(windowSizeClassForWidth(839), WindowSizeClass.medium);
    expect(windowSizeClassForWidth(840), WindowSizeClass.expanded);
  });

  testWidgets('home navigation and app bar adapt at 1.8x text scaling', (
    tester,
  ) async {
    final repository = await createMemoryRepository();
    const user = LocalUser(
      id: 'owner',
      name: 'Owner',
      email: 'owner@example.com',
      role: 'admin',
    );

    for (final size in [
      const Size(390, 844),
      const Size(800, 600),
      const Size(840, 600),
      const Size(1024, 600),
      const Size(1400, 900),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(compact: size.height < 680),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              devicePixelRatio: 1,
              textScaler: TextScaler.linear(1.8),
            ),
            child: HomePage(
              repository: repository,
              user: user,
              onSignOut: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull, reason: 'layout at $size');
      if (size.width < 840) {
        expect(find.byTooltip('Open navigation'), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
      } else {
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byTooltip('Open navigation'), findsNothing);
      }
    }

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('cashier stays scroll-safe at 1.8x text scaling', (tester) async {
    final service = PosService(
      await createMemoryRepository(),
      userId: 'owner',
      userName: 'Owner',
    );
    await service.saveProduct(
      name: 'A very long product name for responsive layout',
      actualPrice: 1,
      salePrice: 2,
      unit: 'pieces',
      initialStock: 12,
    );

    for (final size in [
      const Size(390, 700),
      const Size(1024, 600),
      const Size(1400, 900),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(compact: size.height < 680),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              devicePixelRatio: 1,
              textScaler: TextScaler.linear(1.8),
            ),
            child: Scaffold(
              body: CashierPage(service: service, onDataChanged: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'cashier at $size');
      if (size.width >= expandedWidthBreakpoint) {
        expect(find.byKey(const Key('pos-grouped-keypad')), findsNothing);
        expect(find.byKey(const Key('pos-order-panel')), findsOneWidget);
        for (final payment in ['Cash', 'Pay', 'Bank']) {
          expect(
            find.byKey(Key('payment-$payment')).hitTestable(),
            findsOneWidget,
          );
        }
      } else {
        expect(find.byType(TabBar), findsOneWidget);
      }
    }

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
