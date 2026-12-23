import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/cashier_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:andromeda_pos/widgets/floating_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets(
    'floating quantities and swipe checkout preserve quantities and payment',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = PosService(
        await createMemoryRepository(),
        userId: 'owner',
        userName: 'Owner',
      );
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
          theme: buildPosTheme(compact: true),
          builder: (context, child) => FloatingKeyboardHost(
            preferences: MemoryJsonStorage(),
            child: child!,
          ),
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

      expect(
        tester.getSize(find.byKey(const Key('pos-catalog-panel'))).width,
        512,
      );
      expect(
        tester.getSize(find.byKey(const Key('pos-order-panel'))).width,
        512,
      );
      expect(find.byKey(const Key('pos-number-panel')), findsNothing);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.byKey(const Key('payment-Cash')), findsOneWidget);
      expect(
        tester.widget(find.byKey(const Key('payment-Cash'))),
        isA<FilledButton>(),
      );
      await tester.tap(find.text('Tea'));
      await tester.pumpAndSettle();
      await tap('order-quantity-${tea.id}');
      expect(find.byKey(const Key('floating-number-pad')), findsOneWidget);
      expect(find.byKey(const Key('sale-quantity-input')), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const Key('key-q')), findsNothing);
      expect(find.byKey(const Key('key-symbols-toggle')), findsNothing);
      final numberPadRect = tester.getRect(
        find.byKey(const Key('floating-number-pad')),
      );
      final quantityRect = tester.getRect(
        find.byKey(const Key('sale-quantity-input')),
      );
      expect(numberPadRect.overlaps(quantityRect), isFalse);
      expect(
        (numberPadRect.center - quantityRect.center).distance,
        lessThan(500),
      );
      await tap('number-key-1');
      await tap('number-key-2');
      await tap('number-key-done');
      expect(find.byKey(const Key('sale-quantity-input')), findsNothing);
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
      await tap('order-quantity-${cake.id}');
      await tap('number-key-9');
      await tap('number-key-done');
      expect(find.text('Quantity exceeds available stock.'), findsOneWidget);
      await tap('number-key-backspace');
      await tap('number-key-2');
      await tap('number-key-done');
      await tap('order-quantity-${tea.id}');
      await tap('number-key-0');
      await tap('number-key-done');
      expect(find.byKey(Key('order-item-${tea.id}')), findsNothing);
      await tap('payment-Pay');
      expect(
        tester.widget(find.byKey(const Key('payment-Pay'))),
        isA<FilledButton>(),
      );
      await tap('payment-Bank');
      expect(
        tester.widget(find.byKey(const Key('payment-Bank'))),
        isA<FilledButton>(),
      );
      await tester.tap(find.byKey(const Key('checkout-button')));
      await tester.pumpAndSettle();
      expect(await service.sales(), isEmpty);
      await tester.drag(
        find.byKey(const Key('checkout-slide-handle')),
        const Offset(70, 0),
      );
      await tester.pumpAndSettle();
      expect(await service.sales(), isEmpty);
      await tester.drag(
        find.byKey(const Key('checkout-slide-handle')),
        const Offset(-200, 0),
      );
      await tester.pumpAndSettle();
      expect(await service.sales(), isEmpty);
      await tester.drag(
        find.byKey(const Key('checkout-slide-handle')),
        Offset(
          tester.getSize(find.byKey(const Key('checkout-button'))).width,
          0,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('print-receipt')), findsOneWidget);
      expect(find.textContaining('Voucher: POS-'), findsOneWidget);
      expect(await service.sales(), hasLength(1));
      expect((await service.sales()).single.paymentType, 'Bank');
      expect((await service.sales()).single.netTotal, 20);
      expect(
        (await service.products())
            .firstWhere((p) => p.id == cake.id)
            .totalStock,
        4,
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('print-receipt')), findsNothing);
      expect(
        tester.widget(find.byKey(const Key('payment-Cash'))),
        isA<FilledButton>(),
      );
    },
  );

  testWidgets(
    'phone quantity field uses digits-only popup instead of a fixed pad',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = PosService(
        await createMemoryRepository(),
        userId: 'u',
        userName: 'Owner',
      );
      final p = await service.saveProduct(
        name: 'Tea',
        actualPrice: 1,
        salePrice: 2,
        unit: 'cup',
        initialStock: 10,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          builder: (context, child) => FloatingKeyboardHost(
            preferences: MemoryJsonStorage(),
            child: child!,
          ),
          home: Scaffold(
            body: CashierPage(service: service, onDataChanged: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tea'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Current order (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('order-quantity-${p.id}')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const Key('sale-quantity-input')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('sale-quantity-input')),
        'a5.!',
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('sale-quantity-input')))
            .controller!
            .text,
        '5',
      );
      await tester.tap(find.byKey(const Key('number-key-done')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('floating-number-pad')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(Key('order-quantity-${p.id}')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
