import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/home_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('cashier navigation adds product and completes checkout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = await createMemoryRepository();
    const owner = LocalUser(
      id: 'owner-1',
      name: 'Owner',
      email: 'owner@example.com',
      role: 'admin',
    );
    final service = PosService(
      repository,
      userId: owner.id,
      userName: owner.name,
    );
    await service.saveProduct(
      name: 'Tea',
      actualPrice: 800,
      salePrice: 1200,
      unit: 'cup',
      initialStock: 5,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: HomePage(repository: repository, user: owner, onSignOut: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Good day, Owner'), findsOneWidget);

    await tester.tap(find.text('Point of Sale').first);
    await tester.pumpAndSettle();
    expect(find.text('Current order'), findsOneWidget);
    expect(find.byKey(const Key('pos-catalog-panel')), findsOneWidget);
    expect(find.byKey(const Key('pos-order-panel')), findsOneWidget);
    expect(find.byKey(const Key('pos-number-panel')), findsNothing);
    expect(find.byKey(const Key('pos-grouped-keypad')), findsNothing);

    await tester.tap(find.text('Tea'));
    await tester.pump();
    expect(find.byKey(const Key('checkout-button')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('checkout-slide-handle')),
      Offset(tester.getSize(find.byKey(const Key('checkout-button'))).width, 0),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Voucher: POS-'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final sales = await service.sales();
    expect(sales, hasLength(1));
    expect(sales.single.netTotal, 1200);
    expect((await service.products()).single.totalStock, 4);
  });

  testWidgets('narrow layout opens navigation drawer to manage products', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = await createMemoryRepository();
    const owner = LocalUser(
      id: 'owner-1',
      name: 'Owner',
      email: 'owner@example.com',
      role: 'admin',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: HomePage(repository: repository, user: owner, onSignOut: () {}),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-products')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('add-product-button')), findsOneWidget);

    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    final header = find.text('Andromeda POS');
    final headerTop = tester.getTopLeft(header);
    await tester.scrollUntilVisible(
      find.byKey(const Key('nav-expenses')),
      120,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(header), headerTop);
    await tester.tap(find.byKey(const Key('nav-expenses')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('add-expense-button')), findsOneWidget);
  });
}
