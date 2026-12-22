import '../models/pos_models.dart';
import 'json_pos_repository.dart';
import 'pos_repository.dart';

class PosException implements Exception {
  const PosException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CartLine {
  const CartLine({required this.productId, required this.quantity});

  final String productId;
  final int quantity;
}

class PosService {
  PosService(this._repository, {required this.userId, required this.userName});

  final PosRepository _repository;
  final String userId;
  final String userName;

  Future<List<ProductBrand>> brands() async {
    final documents = await _repository.list('brands');
    final result = documents.map(ProductBrand.fromDocument).toList();
    result.sort(
      (left, right) =>
          left.name.toLowerCase().compareTo(right.name.toLowerCase()),
    );
    return result;
  }

  Future<List<ProductCategory>> categories() async {
    final documents = await _repository.list('categories');
    final result = documents.map(ProductCategory.fromDocument).toList();
    result.sort(
      (left, right) =>
          left.name.toLowerCase().compareTo(right.name.toLowerCase()),
    );
    return result;
  }

  Future<List<ProductSupplier>> suppliers() async {
    final documents = await _repository.list('suppliers');
    final result = documents.map(ProductSupplier.fromDocument).toList();
    result.sort(
      (left, right) =>
          left.name.toLowerCase().compareTo(right.name.toLowerCase()),
    );
    return result;
  }

  Future<ProductBrand> saveBrand({
    ProductBrand? existing,
    required String name,
    String categoryId = '',
    String company = '',
    String note = '',
    String photo = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw const PosException('Brand name is required.');
    if (!(await categories()).any((c) => c.id == categoryId)) {
      throw const PosException('Choose a category for this brand.');
    }
    final all = await brands();
    if (all.any(
      (item) =>
          item.id != existing?.id &&
          item.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      throw const PosException('A brand with this name already exists.');
    }
    final now = DateTime.now().toUtc();
    final brand = ProductBrand(
      id: existing?.id ?? newDocumentId(),
      name: cleanName,
      categoryId: categoryId,
      company: company.trim(),
      note: note.trim(),
      photo: photo.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    final updates = (await products())
        .where((p) => p.brandId == brand.id)
        .map((p) => p.copyWith(categoryIds: [categoryId]).toDocument())
        .toList();
    await _repository.applyChanges(
      upserts: {
        'brands': [brand.toDocument()],
        if (updates.isNotEmpty) 'products': updates,
      },
    );
    return brand;
  }

  Future<void> deleteBrand(String id) async {
    final products = await this.products();
    if (products.any((product) => product.brandId == id)) {
      throw const PosException(
        'This brand is used by one or more products and cannot be deleted.',
      );
    }
    await _repository.delete('brands', id);
  }

  Future<ProductCategory> saveCategory({
    ProductCategory? existing,
    required String name,
    String note = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const PosException('Category name is required.');
    }
    final all = await categories();
    if (all.any(
      (item) =>
          item.id != existing?.id &&
          item.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      throw const PosException('A category with this name already exists.');
    }
    final now = DateTime.now().toUtc();
    final category = ProductCategory(
      id: existing?.id ?? newDocumentId(),
      name: cleanName,
      note: note.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    await _repository.save('categories', category.toDocument());
    return category;
  }

  Future<void> deleteCategory(String id) async {
    if ((await brands()).any((b) => b.categoryId == id)) {
      throw const PosException('This category is used by a brand.');
    }
    final products = await this.products();
    if (products.any((product) => product.categoryIds.contains(id))) {
      throw const PosException(
        'This category is used by one or more products and cannot be deleted.',
      );
    }
    await _repository.delete('categories', id);
  }

  Future<ProductSupplier> saveSupplier({
    ProductSupplier? existing,
    required String name,
    String companyName = '',
    String phoneNumber = '',
    String secondaryPhoneNumber = '',
    String address = '',
    String email = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const PosException('Supplier name is required.');
    }
    final all = await suppliers();
    if (all.any(
      (item) =>
          item.id != existing?.id &&
          item.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      throw const PosException('A supplier with this name already exists.');
    }
    final cleanEmail = email.trim();
    if (cleanEmail.isNotEmpty &&
        (!cleanEmail.contains('@') || !cleanEmail.contains('.'))) {
      throw const PosException('Enter a valid supplier email address.');
    }
    final now = DateTime.now().toUtc();
    final supplier = ProductSupplier(
      id: existing?.id ?? newDocumentId(),
      name: cleanName,
      companyName: companyName.trim(),
      phoneNumber: phoneNumber.trim(),
      secondaryPhoneNumber: secondaryPhoneNumber.trim(),
      address: address.trim(),
      email: cleanEmail,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    await _repository.save('suppliers', supplier.toDocument());
    return supplier;
  }

  Future<void> deleteSupplier(String id) async {
    final products = await this.products();
    if (products.any((product) => product.supplierIds.contains(id))) {
      throw const PosException(
        'This supplier is used by one or more products and cannot be deleted.',
      );
    }
    await _repository.delete('suppliers', id);
  }

  Future<List<Product>> products() async {
    final documents = await _repository.list('products');
    final result = documents.map(Product.fromDocument).toList();
    result.sort(
      (left, right) =>
          left.name.toLowerCase().compareTo(right.name.toLowerCase()),
    );
    return result;
  }

  Future<Product> saveProduct({
    Product? existing,
    required String name,
    required double actualPrice,
    required double salePrice,
    required String unit,
    String description = '',
    String photo = '',
    String brandId = '',
    List<String> categoryIds = const <String>[],
    List<String> supplierIds = const <String>[],
    int initialStock = 0,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const PosException('Product name is required.');
    }
    if (!actualPrice.isFinite || !salePrice.isFinite) {
      throw const PosException('Enter valid prices.');
    }
    if (actualPrice < 0 || salePrice < 0) {
      throw const PosException('Prices cannot be negative.');
    }
    if (brandId.isNotEmpty) {
      final selected = (await brands())
          .where((b) => b.id == brandId)
          .firstOrNull;
      if (selected == null ||
          selected.categoryId.isEmpty ||
          categoryIds.length != 1 ||
          categoryIds.single != selected.categoryId) {
        throw const PosException(
          'Choose a brand belonging to the selected category.',
        );
      }
    }
    final cleanUnit = unit.trim();
    if (cleanUnit.isEmpty) throw const PosException('Unit is required.');
    if (initialStock < 0) {
      throw const PosException('Initial stock cannot be negative.');
    }
    final all = await products();
    if (all.any(
      (item) =>
          item.id != existing?.id &&
          item.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      throw const PosException('A product with this name already exists.');
    }
    final now = DateTime.now().toUtc();
    final product = Product(
      id: existing?.id ?? newDocumentId(),
      name: cleanName,
      actualPrice: actualPrice,
      salePrice: salePrice,
      totalStock: existing?.totalStock ?? initialStock,
      unit: cleanUnit,
      description: description.trim(),
      photo: photo.trim(),
      brandId: brandId,
      categoryIds: List<String>.unmodifiable(categoryIds),
      supplierIds: List<String>.unmodifiable(supplierIds),
      userId: userId,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final movements = <StockMovement>[];
    if (existing == null && initialStock > 0) {
      movements.add(
        StockMovement(
          id: newDocumentId(),
          productId: product.id,
          userId: userId,
          movementType: 'stock_in',
          quantity: initialStock,
          note: 'Opening stock',
          createdAt: now,
        ),
      );
    }

    await _repository.applyChanges(
      upserts: {
        'products': [product.toDocument()],
        if (movements.isNotEmpty)
          'stock_movements': movements
              .map((item) => item.toDocument())
              .toList(),
      },
    );
    return product;
  }

  Future<void> deleteProduct(String productId) async {
    final movements = await _repository.list('stock_movements');
    final movementIds = movements
        .where((document) => document['productId'] == productId)
        .map((document) => posString(document['_id']))
        .where((id) => id.isNotEmpty)
        .toList();
    await _repository.applyChanges(
      deletions: {
        'products': [productId],
        if (movementIds.isNotEmpty) 'stock_movements': movementIds,
      },
    );
  }

  Future<Product> adjustStock({
    required String productId,
    required String movementType,
    required int quantity,
    String note = '',
  }) async {
    if (quantity <= 0) {
      throw const PosException('Quantity must be greater than zero.');
    }
    if (!const ['stock_in', 'stock_out', 'return'].contains(movementType)) {
      throw const PosException('Invalid stock movement type.');
    }
    final products = await this.products();
    Product? product;
    for (final item in products) {
      if (item.id == productId) {
        product = item;
        break;
      }
    }
    if (product == null) throw const PosException('Product not found.');

    int newStock;
    if (movementType == 'stock_out') {
      if (product.totalStock < quantity) {
        throw const PosException('Insufficient stock for this movement.');
      }
      newStock = product.totalStock - quantity;
    } else {
      newStock = product.totalStock + quantity;
    }

    final now = DateTime.now().toUtc();
    final updated = product.copyWith(totalStock: newStock, updatedAt: now);
    final movement = StockMovement(
      id: newDocumentId(),
      productId: productId,
      userId: userId,
      movementType: movementType,
      quantity: quantity,
      note: note.trim(),
      createdAt: now,
    );
    await _repository.applyChanges(
      upserts: {
        'products': [updated.toDocument()],
        'stock_movements': [movement.toDocument()],
      },
    );
    return updated;
  }

  Future<List<StockMovement>> stockMovements({String? productId}) async {
    final documents = await _repository.list('stock_movements');
    final result = documents
        .map(StockMovement.fromDocument)
        .where((item) => productId == null || item.productId == productId)
        .toList();
    result.sort((left, right) => right.createdAt.compareTo(left.createdAt));
    return result;
  }

  Future<List<Sale>> sales() async {
    final documents = await _repository.list('sales');
    final result = documents.map(Sale.fromDocument).toList();
    result.sort((left, right) => right.createdAt.compareTo(left.createdAt));
    return result;
  }

  Future<List<SaleItem>> saleItems(String saleId) async {
    final documents = await _repository.list('sale_items');
    return documents
        .map(SaleItem.fromDocument)
        .where((item) => item.saleId == saleId)
        .toList(growable: false);
  }

  Future<List<SaleItem>> allSaleItems() async {
    final documents = await _repository.list('sale_items');
    return documents.map(SaleItem.fromDocument).toList(growable: false);
  }

  Future<Sale> checkout({
    required List<CartLine> lines,
    required String paymentType,
  }) async {
    if (lines.isEmpty) {
      throw const PosException('Add at least one product before checkout.');
    }
    final cleanPayment = paymentType.trim();
    if (cleanPayment.isEmpty) {
      throw const PosException('Select a payment method.');
    }

    final quantities = <String, int>{};
    for (final line in lines) {
      if (line.quantity <= 0) {
        throw const PosException('Quantities must be greater than zero.');
      }
      quantities[line.productId] =
          (quantities[line.productId] ?? 0) + line.quantity;
    }

    final products = await this.products();
    final productsById = {for (final product in products) product.id: product};
    final now = DateTime.now().toUtc();

    double totalActualPrice = 0;
    double total = 0;
    final updatedProducts = <Product>[];
    final saleItems = <SaleItem>[];
    final movements = <StockMovement>[];
    final saleId = newDocumentId();
    final saleItemsPending = <Map<String, Object?>>[];

    for (final entry in quantities.entries) {
      final product = productsById[entry.key];
      if (product == null) {
        throw const PosException(
          'One of the selected products no longer exists.',
        );
      }
      final quantity = entry.value;
      if (quantity > product.totalStock) {
        throw PosException(
          'Insufficient stock for ${product.name}. '
          'Available: ${product.totalStock} ${product.unit}.',
        );
      }
      final lineCost = product.salePrice * quantity;
      totalActualPrice += product.actualPrice * quantity;
      total += lineCost;
      updatedProducts.add(
        product.copyWith(
          totalStock: product.totalStock - quantity,
          updatedAt: now,
        ),
      );
      final item = SaleItem(
        id: newDocumentId(),
        saleId: saleId,
        productId: product.id,
        productName: product.name,
        actualPrice: product.actualPrice,
        salePrice: product.salePrice,
        quantity: quantity,
        cost: lineCost,
        createdAt: now,
      );
      saleItems.add(item);
      saleItemsPending.add(item.toDocument());
      movements.add(
        StockMovement(
          id: newDocumentId(),
          productId: product.id,
          userId: userId,
          movementType: 'stock_out',
          quantity: quantity,
          note: 'Product sold during checkout',
          createdAt: now,
        ),
      );
    }

    final existingSales = await sales();
    final voucherNumber = _generateVoucherNumber(existingSales, now);
    const tax = 0.0;
    final sale = Sale(
      id: saleId,
      voucherNumber: voucherNumber,
      totalActualPrice: totalActualPrice,
      total: total,
      tax: tax,
      netTotal: total + tax,
      paymentType: cleanPayment,
      userId: userId,
      cashierName: userName,
      createdAt: now,
    );

    await _repository.applyChanges(
      upserts: {
        'products': updatedProducts
            .map((product) => product.toDocument())
            .toList(),
        'sales': [sale.toDocument()],
        'sale_items': saleItemsPending,
        'stock_movements': movements
            .map((movement) => movement.toDocument())
            .toList(),
      },
    );
    return sale;
  }

  String _generateVoucherNumber(List<Sale> existing, DateTime now) {
    final stamp =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    final used = existing.map((sale) => sale.voucherNumber).toSet();
    var sequence =
        existing
            .where((sale) => sale.voucherNumber.startsWith('POS-$stamp-'))
            .length +
        1;
    while (true) {
      final candidate = 'POS-$stamp-${sequence.toString().padLeft(4, '0')}';
      if (!used.contains(candidate)) return candidate;
      sequence++;
    }
  }

  Future<List<Expense>> expenses() async {
    final documents = await _repository.list('expenses');
    final result = documents.map(Expense.fromDocument).toList();
    result.sort((left, right) => right.createdAt.compareTo(left.createdAt));
    return result;
  }

  Future<Expense> saveExpense({
    Expense? existing,
    required String title,
    required double amount,
    String note = '',
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const PosException('Expense title is required.');
    }
    if (amount <= 0) {
      throw const PosException('Expense amount must be greater than zero.');
    }
    final now = DateTime.now().toUtc();
    final expense = Expense(
      id: existing?.id ?? newDocumentId(),
      title: cleanTitle,
      amount: amount,
      note: note.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    await _repository.save('expenses', expense.toDocument());
    return expense;
  }

  Future<void> deleteExpense(String id) async {
    await _repository.delete('expenses', id);
  }

  Future<AppSetting> setting() async {
    final document = await _repository.findById('settings', 'app_settings');
    return document == null
        ? const AppSetting()
        : AppSetting.fromDocument(document);
  }

  Future<AppSetting> saveSetting({
    required String name,
    required String phone,
    required String address,
    required String marquee,
  }) async {
    final setting = AppSetting(
      name: name.trim().isEmpty ? 'Andromeda POS' : name.trim(),
      phone: phone.trim(),
      address: address.trim(),
      marquee: marquee.trim(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _repository.save('settings', setting.toDocument());
    return setting;
  }
}
