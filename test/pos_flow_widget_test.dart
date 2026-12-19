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
    final auth = LocalAuthService(repository);
    await auth.createFirstAdmin(
      name: 'Owner',
      email: 'owner@example.com',
      password: 'strong-pass-1',
    );
    final session = await auth.signIn(
      email: 'owner@example.com',
      password: 'strong-pass-1',
    );
    final service = PosService(
      repository,
      userId: session.id,
      userName: session.name,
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
        home: HomePage(
          repository: repository,
          user: session,
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Good day, Owner'), findsOneWidget);

    await tester.tap(find.text('Point of Sale').first);
    await tester.pumpAndSettle();
    expect(find.text('Current order'), findsOneWidget);

    await tester.tap(find.text('Tea'));
    await tester.pump();
    expect(find.byKey(const Key('checkout-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('checkout-button')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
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
    final auth = LocalAuthService(repository);
    await auth.createFirstAdmin(
      name: 'Owner',
      email: 'owner@example.com',
      password: 'strong-pass-1',
    );
    final session = await auth.signIn(
      email: 'owner@example.com',
      password: 'strong-pass-1',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: HomePage(
          repository: repository,
          user: session,
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-products')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('add-product-button')), findsOneWidget);
    expect(find.text('Products'), findsWidgets);

    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-expenses')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('add-expense-button')), findsOneWidget);
  });
}
