import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/cashier_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets(
    '1024x600 keeps the catalogue left and groups order with keypad right',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = await createMemoryRepository();
      final service = PosService(repo, userId: 'owner', userName: 'Owner');
      final tea = await service.saveProduct(
        name: 'Tea',
        actualPrice: 2,
        salePrice: 5,
        unit: 'cup',
        initialStock: 50,
      );
      final cake = await service.saveProduct(
        name: 'Cake',
        actualPrice: 4,
        salePrice: 10,
        unit: 'pc',
        initialStock: 6,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: Scaffold(
            body: CashierPage(service: service, onDataChanged: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String key) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      final widths = [
        for (final key in [
          'pos-catalog-panel',
          'pos-order-panel',
          'pos-number-panel',
        ])
          tester.getSize(find.byKey(Key(key))).width,
      ];
      expect(widths[0], closeTo(1024 * 7 / 10, 0.1));
      expect(widths[1], closeTo(1024 * 3 / 10 - 10, 0.1));
      expect(widths[2], closeTo(1024 * 3 / 10 - 10, 0.1));
      await tester.tap(find.text('Tea'));
      await tester.pumpAndSettle();
      await tap('quantity-1');
      await tap('quantity-2');
      expect(
        tester.widget<Text>(find.byKey(const Key('quantity-display'))).data,
        '12',
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('checkout-button')))
            .onPressed,
        isNull,
      );
      await tap('apply-quantity');
      expect(
        find.descendant(
          of: find.byKey(Key('order-quantity-${tea.id}')),
          matching: find.text('12'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Increase quantity'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(Key('order-quantity-${tea.id}')),
          matching: find.text('13'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cake'));
      await tester.pumpAndSettle();
      await tap('quantity-9');
      expect(find.text('Quantity exceeds available stock.'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('apply-quantity')))
            .onPressed,
        isNull,
      );
      await tap('quantity-clear');
      await tap('quantity-4');
      await tap('quantity-backspace');
      expect(find.text('Enter a quantity.'), findsOneWidget);
      await tap('quantity-2');
      await tap('apply-quantity');
      await tap('order-item-${tea.id}');
      await tap('quantity-0');
      await tap('apply-quantity');
      expect(find.byKey(Key('order-item-${tea.id}')), findsNothing);
      await tap('checkout-button');
      expect(await service.sales(), hasLength(1));
      final products = await service.products();
      expect(products.firstWhere((p) => p.id == tea.id).totalStock, 50);
      expect(products.firstWhere((p) => p.id == cake.id).totalStock, 4);
      expect((await service.sales()).single.netTotal, 20);
    },
  );

  testWidgets('phone layout keeps number pad available in Quantity tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = PosService(
      await createMemoryRepository(),
      userId: 'u',
      userName: 'Owner',
    );
    final product = await service.saveProduct(
      name: 'Tea',
      actualPrice: 1,
      salePrice: 2,
      unit: 'cup',
      initialStock: 10,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: Scaffold(
          body: CashierPage(service: service, onDataChanged: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quantity').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quantity-5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply-quantity')));
    await tester.pumpAndSettle();
    final orderTab = find.text('Current order (5)');
    await tester.ensureVisible(orderTab);
    await tester.tap(orderTab);
    await tester.pumpAndSettle();
    expect(find.byKey(Key('order-quantity-${product.id}')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
