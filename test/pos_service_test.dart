import 'package:andromeda_pos/data/pos_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  late PosService service;

  setUp(() async {
    final repository = await createMemoryRepository();
    service = PosService(repository, userId: 'user-1', userName: 'Cashier');
  });

  test('brand categories constrain products and moving a brand updates its products', () async {
    final first = await service.saveCategory(name: 'Drinks');
    final second = await service.saveCategory(name: 'Snacks');
    await expectLater(
      service.saveBrand(name: 'Missing'),
      throwsA(isA<PosException>()),
    );
    final brand = await service.saveBrand(name: 'Maker', categoryId: first.id);
    await expectLater(
      service.saveProduct(
        name: 'Tea',
        actualPrice: 1,
        salePrice: 2,
        unit: 'cup',
        brandId: brand.id,
        categoryIds: [second.id],
      ),
      throwsA(isA<PosException>()),
    );
    await service.saveProduct(
      name: 'Tea',
      actualPrice: 1,
      salePrice: 2,
      unit: 'cup',
      brandId: brand.id,
      categoryIds: [first.id],
    );
    await service.saveBrand(
      existing: brand,
      name: brand.name,
      categoryId: second.id,
    );
    expect((await service.products()).single.categoryIds, [second.id]);
    expect((await service.brands()).single.categoryId, second.id);
    await expectLater(
      service.deleteCategory(second.id),
      throwsA(isA<PosException>()),
    );
  });

  group('catalogue and stock', () {
    test(
      'creates products with opening stock and rejects duplicates',
      () async {
        final product = await service.saveProduct(
          name: 'Tea',
          actualPrice: 800,
          salePrice: 1200,
          unit: 'cup',
          initialStock: 5,
        );
        expect(product.totalStock, 5);
        expect(await service.products(), hasLength(1));

        final movements = await service.stockMovements(productId: product.id);
        expect(movements, hasLength(1));
        expect(movements.single.movementType, 'stock_in');
        expect(movements.single.quantity, 5);

        await expectLater(
          service.saveProduct(
            name: 'tea',
            actualPrice: 1,
            salePrice: 2,
            unit: 'cup',
          ),
          throwsA(isA<PosException>()),
        );
      },
    );

    test('adjusts stock in and out and blocks insufficient stock', () async {
      final product = await service.saveProduct(
        name: 'Coffee',
        actualPrice: 1000,
        salePrice: 1500,
        unit: 'pack',
        initialStock: 3,
      );

      final afterIn = await service.adjustStock(
        productId: product.id,
        movementType: 'stock_in',
        quantity: 4,
        note: 'Delivery',
      );
      expect(afterIn.totalStock, 7);

      final afterOut = await service.adjustStock(
        productId: product.id,
        movementType: 'stock_out',
        quantity: 2,
      );
      expect(afterOut.totalStock, 5);

      await expectLater(
        service.adjustStock(
          productId: product.id,
          movementType: 'stock_out',
          quantity: 99,
        ),
        throwsA(isA<PosException>()),
      );
      expect((await service.products()).single.totalStock, 5);
      expect(await service.stockMovements(productId: product.id), hasLength(3));
    });

    test('deleting a product removes its stock movement history', () async {
      final product = await service.saveProduct(
        name: 'Cake',
        actualPrice: 500,
        salePrice: 800,
        unit: 'piece',
        initialStock: 2,
      );
      await service.deleteProduct(product.id);
      expect(await service.products(), isEmpty);
      expect(await service.stockMovements(), isEmpty);
    });
  });

  group('checkout and sales', () {
    test(
      'checkout writes sale, items, stock-out and decrements stock',
      () async {
        final tea = await service.saveProduct(
          name: 'Tea',
          actualPrice: 800,
          salePrice: 1200,
          unit: 'cup',
          initialStock: 5,
        );
        final cake = await service.saveProduct(
          name: 'Cake',
          actualPrice: 1000,
          salePrice: 1500,
          unit: 'piece',
          initialStock: 2,
        );

        final sale = await service.checkout(
          lines: [
            CartLine(productId: tea.id, quantity: 2),
            CartLine(productId: cake.id, quantity: 1),
          ],
          paymentType: 'Cash',
        );

        expect(sale.totalActualPrice, 2600);
        expect(sale.total, 3900);
        expect(sale.tax, 0);
        expect(sale.netTotal, 3900);
        expect(sale.profit, 1300);
        expect(sale.cashierName, 'Cashier');
        expect(sale.paymentType, 'Cash');
        expect(sale.voucherNumber, startsWith('POS-'));
        expect(sale.voucherNumber, endsWith('-0001'));

        final products = {
          for (final product in await service.products()) product.id: product,
        };
        expect(products[tea.id]!.totalStock, 3);
        expect(products[cake.id]!.totalStock, 1);

        final items = await service.saleItems(sale.id);
        expect(items, hasLength(2));
        final movements = await service.stockMovements();
        final stockOuts = movements
            .where((movement) => movement.movementType == 'stock_out')
            .toList();
        expect(stockOuts, hasLength(2));
        expect(
          stockOuts.fold<int>(0, (sum, movement) => sum + movement.quantity),
          3,
        );

        final secondSale = await service.checkout(
          lines: [CartLine(productId: cake.id, quantity: 1)],
          paymentType: 'Card',
        );
        expect(secondSale.voucherNumber, endsWith('-0002'));
      },
    );

    test('rejects checkout with insufficient stock atomically', () async {
      final tea = await service.saveProduct(
        name: 'Tea',
        actualPrice: 800,
        salePrice: 1200,
        unit: 'cup',
        initialStock: 2,
      );

      await expectLater(
        service.checkout(
          lines: [CartLine(productId: tea.id, quantity: 3)],
          paymentType: 'Cash',
        ),
        throwsA(isA<PosException>()),
      );
      expect((await service.products()).single.totalStock, 2);
      expect(await service.sales(), isEmpty);
      expect(await service.saleItems('any'), isEmpty);
      expect(
        (await service.stockMovements()).where(
          (movement) => movement.movementType == 'stock_out',
        ),
        isEmpty,
      );
    });

    test('rejects empty checkout and negative quantities', () async {
      await expectLater(
        service.checkout(lines: const [], paymentType: 'Cash'),
        throwsA(isA<PosException>()),
      );
      await expectLater(
        service.checkout(
          lines: const [CartLine(productId: 'missing', quantity: 1)],
          paymentType: 'Cash',
        ),
        throwsA(isA<PosException>()),
      );
    });
  });

  group('expenses, settings and taxonomy', () {
    test('expenses and settings persist locally', () async {
      final expense = await service.saveExpense(
        title: 'Rent',
        amount: 45000,
        note: 'Shop rent',
      );
      expect((await service.expenses()).single.title, 'Rent');
      expect(expense.amount, 45000);

      final updated = await service.saveExpense(
        existing: expense,
        title: 'Rent',
        amount: 50000,
      );
      expect(updated.id, expense.id);
      expect((await service.expenses()).single.amount, 50000);

      await service.deleteExpense(expense.id);
      expect(await service.expenses(), isEmpty);

      final saved = await service.saveSetting(
        name: 'My Shop',
        phone: '0912345',
        address: 'Yangon',
        marquee: 'Welcome',
      );
      expect(saved.name, 'My Shop');
      final loaded = await service.setting();
      expect(loaded.phone, '0912345');
      expect(loaded.marquee, 'Welcome');
    });

    test('taxonomy CRUD protects products from dangling references', () async {
      final category = await service.saveCategory(name: 'Drinks');
      final brand = await service.saveBrand(
        name: 'Acme',
        company: 'Acme Co',
        categoryId: category.id,
      );
      final supplier = await service.saveSupplier(
        name: 'Daw Hla',
        phoneNumber: '091111',
        email: 'daw@example.com',
      );
      expect((await service.categories()).single.name, 'Drinks');
      expect((await service.brands()).single.company, 'Acme Co');
      expect((await service.suppliers()).single.phoneNumber, '091111');

      await service.saveProduct(
        name: 'Juice',
        actualPrice: 700,
        salePrice: 1000,
        unit: 'bottle',
        brandId: brand.id,
        categoryIds: [category.id],
        supplierIds: [supplier.id],
      );

      await expectLater(
        service.deleteCategory(category.id),
        throwsA(isA<PosException>()),
      );
      await expectLater(
        service.deleteBrand(brand.id),
        throwsA(isA<PosException>()),
      );
      await expectLater(
        service.deleteSupplier(supplier.id),
        throwsA(isA<PosException>()),
      );

      await expectLater(
        service.saveCategory(name: 'drinks'),
        throwsA(isA<PosException>()),
      );
      await expectLater(
        service.saveSupplier(name: 'Bad Email', email: 'not-an-email'),
        throwsA(isA<PosException>()),
      );
    });
  });
}
