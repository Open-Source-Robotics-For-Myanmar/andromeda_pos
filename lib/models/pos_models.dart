import '../data/pos_repository.dart';

double posDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

int posInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

String posString(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

bool posBool(Object? value, [bool fallback = false]) =>
    value is bool ? value : fallback;

DateTime posDateTime(Object? value) {
  if (value is String) {
    return DateTime.tryParse(value)?.toUtc() ?? DateTime.now().toUtc();
  }
  return DateTime.now().toUtc();
}

List<String> posStringList(Object? value) {
  if (value is! List) return <String>[];
  return value.whereType<String>().toList(growable: false);
}

String _iso(DateTime value) => value.toUtc().toIso8601String();

class ProductBrand {
  const ProductBrand({
    required this.id,
    required this.name,
    this.company = '',
    this.note = '',
    this.photo = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String company;
  final String note;
  final String photo;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ProductBrand.fromDocument(PosDocument document) => ProductBrand(
    id: posString(document['_id']),
    name: posString(document['name']),
    company: posString(document['company']),
    note: posString(document['note']),
    photo: posString(document['photo']),
    createdAt: posDateTime(document['createdAt']),
    updatedAt: posDateTime(document['updatedAt'] ?? document['createdAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'name': name,
    'company': company,
    'note': note,
    'photo': photo,
    'createdAt': _iso(createdAt),
    'updatedAt': _iso(updatedAt),
  };
}

class ProductCategory {
  const ProductCategory({
    required this.id,
    required this.name,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ProductCategory.fromDocument(PosDocument document) => ProductCategory(
    id: posString(document['_id']),
    name: posString(document['name']),
    note: posString(document['note']),
    createdAt: posDateTime(document['createdAt']),
    updatedAt: posDateTime(document['updatedAt'] ?? document['createdAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'name': name,
    'note': note,
    'createdAt': _iso(createdAt),
    'updatedAt': _iso(updatedAt),
  };
}

class ProductSupplier {
  const ProductSupplier({
    required this.id,
    required this.name,
    this.companyName = '',
    this.phoneNumber = '',
    this.secondaryPhoneNumber = '',
    this.address = '',
    this.email = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String companyName;
  final String phoneNumber;
  final String secondaryPhoneNumber;
  final String address;
  final String email;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ProductSupplier.fromDocument(PosDocument document) =>
      ProductSupplier(
        id: posString(document['_id']),
        name: posString(document['name']),
        companyName: posString(document['companyName']),
        phoneNumber: posString(document['phoneNumber']),
        secondaryPhoneNumber: posString(document['secondaryPhoneNumber']),
        address: posString(document['address']),
        email: posString(document['email']),
        createdAt: posDateTime(document['createdAt']),
        updatedAt: posDateTime(document['updatedAt'] ?? document['createdAt']),
      );

  PosDocument toDocument() => {
    '_id': id,
    'name': name,
    'companyName': companyName,
    'phoneNumber': phoneNumber,
    'secondaryPhoneNumber': secondaryPhoneNumber,
    'address': address,
    'email': email,
    'createdAt': _iso(createdAt),
    'updatedAt': _iso(updatedAt),
  };
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.actualPrice,
    required this.salePrice,
    required this.totalStock,
    required this.unit,
    this.description = '',
    this.photo = '',
    this.brandId = '',
    this.categoryIds = const <String>[],
    this.supplierIds = const <String>[],
    this.userId = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double actualPrice;
  final double salePrice;
  final int totalStock;
  final String unit;
  final String description;
  final String photo;
  final String brandId;
  final List<String> categoryIds;
  final List<String> supplierIds;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isOutOfStock => totalStock <= 0;
  bool get isLowStock => totalStock > 0 && totalStock <= 10;

  Product copyWith({
    String? name,
    double? actualPrice,
    double? salePrice,
    int? totalStock,
    String? unit,
    String? description,
    String? photo,
    String? brandId,
    List<String>? categoryIds,
    List<String>? supplierIds,
    String? userId,
    DateTime? updatedAt,
  }) => Product(
    id: id,
    name: name ?? this.name,
    actualPrice: actualPrice ?? this.actualPrice,
    salePrice: salePrice ?? this.salePrice,
    totalStock: totalStock ?? this.totalStock,
    unit: unit ?? this.unit,
    description: description ?? this.description,
    photo: photo ?? this.photo,
    brandId: brandId ?? this.brandId,
    categoryIds: categoryIds ?? this.categoryIds,
    supplierIds: supplierIds ?? this.supplierIds,
    userId: userId ?? this.userId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  factory Product.fromDocument(PosDocument document) => Product(
    id: posString(document['_id']),
    name: posString(document['name']),
    actualPrice: posDouble(document['actualPrice']),
    salePrice: posDouble(document['salePrice']),
    totalStock: posInt(document['totalStock']),
    unit: posString(document['unit'], 'pcs'),
    description: posString(document['description']),
    photo: posString(document['photo']),
    brandId: posString(document['brandId']),
    categoryIds: posStringList(document['categoryIds']),
    supplierIds: posStringList(document['supplierIds']),
    userId: posString(document['userId']),
    createdAt: posDateTime(document['createdAt']),
    updatedAt: posDateTime(document['updatedAt'] ?? document['createdAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'name': name,
    'actualPrice': actualPrice,
    'salePrice': salePrice,
    'totalStock': totalStock,
    'unit': unit,
    'description': description,
    'photo': photo,
    'brandId': brandId,
    'categoryIds': categoryIds,
    'supplierIds': supplierIds,
    'userId': userId,
    'createdAt': _iso(createdAt),
    'updatedAt': _iso(updatedAt),
  };
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.productId,
    required this.userId,
    required this.movementType,
    required this.quantity,
    this.note = '',
    required this.createdAt,
  });

  final String id;
  final String productId;
  final String userId;
  final String movementType;
  final int quantity;
  final String note;
  final DateTime createdAt;

  factory StockMovement.fromDocument(PosDocument document) => StockMovement(
    id: posString(document['_id']),
    productId: posString(document['productId']),
    userId: posString(document['userId']),
    movementType: posString(document['movementType'], 'stock_in'),
    quantity: posInt(document['quantity']),
    note: posString(document['note']),
    createdAt: posDateTime(document['createdAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'productId': productId,
    'userId': userId,
    'movementType': movementType,
    'quantity': quantity,
    'note': note,
    'createdAt': _iso(createdAt),
  };
}

class Sale {
  const Sale({
    required this.id,
    required this.voucherNumber,
    required this.totalActualPrice,
    required this.total,
    required this.tax,
    required this.netTotal,
    required this.paymentType,
    required this.userId,
    this.cashierName = '',
    required this.createdAt,
  });

  final String id;
  final String voucherNumber;
  final double totalActualPrice;
  final double total;
  final double tax;
  final double netTotal;
  final String paymentType;
  final String userId;
  final String cashierName;
  final DateTime createdAt;

  double get profit => total - totalActualPrice;

  factory Sale.fromDocument(PosDocument document) => Sale(
    id: posString(document['_id']),
    voucherNumber: posString(document['voucherNumber']),
    totalActualPrice: posDouble(document['totalActualPrice']),
    total: posDouble(document['total']),
    tax: posDouble(document['tax']),
    netTotal: posDouble(document['netTotal']),
    paymentType: posString(document['paymentType']),
    userId: posString(document['userId']),
    cashierName: posString(document['cashierName']),
    createdAt: posDateTime(document['createdAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'voucherNumber': voucherNumber,
    'totalActualPrice': totalActualPrice,
    'total': total,
    'tax': tax,
    'netTotal': netTotal,
    'paymentType': paymentType,
    'userId': userId,
    'cashierName': cashierName,
    'createdAt': _iso(createdAt),
  };
}

class SaleItem {
  const SaleItem({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.actualPrice,
    required this.salePrice,
    required this.quantity,
    required this.cost,
    required this.createdAt,
  });

  final String id;
  final String saleId;
  final String productId;
  final String productName;
  final double actualPrice;
  final double salePrice;
  final int quantity;
  final double cost;
  final DateTime createdAt;

  factory SaleItem.fromDocument(PosDocument document) => SaleItem(
    id: posString(document['_id']),
    saleId: posString(document['saleId']),
    productId: posString(document['productId']),
    productName: posString(document['productName']),
    actualPrice: posDouble(document['actualPrice']),
    salePrice: posDouble(document['salePrice']),
    quantity: posInt(document['quantity']),
    cost: posDouble(document['cost']),
    createdAt: posDateTime(document['createdAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'saleId': saleId,
    'productId': productId,
    'productName': productName,
    'actualPrice': actualPrice,
    'salePrice': salePrice,
    'quantity': quantity,
    'cost': cost,
    'createdAt': _iso(createdAt),
  };
}

class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.amount,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final double amount;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Expense.fromDocument(PosDocument document) => Expense(
    id: posString(document['_id']),
    title: posString(document['title']),
    amount: posDouble(document['amount']),
    note: posString(document['note']),
    createdAt: posDateTime(document['createdAt']),
    updatedAt: posDateTime(document['updatedAt'] ?? document['createdAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'title': title,
    'amount': amount,
    'note': note,
    'createdAt': _iso(createdAt),
    'updatedAt': _iso(updatedAt),
  };
}

class AppSetting {
  const AppSetting({
    this.id = 'app_settings',
    this.name = 'Andromeda POS',
    this.logo = '',
    this.phone = '',
    this.address = '',
    this.marquee = 'Welcome to Andromeda POS',
    this.updatedAt,
  });

  final String id;
  final String name;
  final String logo;
  final String phone;
  final String address;
  final String marquee;
  final DateTime? updatedAt;

  factory AppSetting.fromDocument(PosDocument document) => AppSetting(
    id: posString(document['_id'], 'app_settings'),
    name: posString(document['name'], 'Andromeda POS'),
    logo: posString(document['logo']),
    phone: posString(document['phone']),
    address: posString(document['address']),
    marquee: posString(document['marquee'], 'Welcome to Andromeda POS'),
    updatedAt: document['updatedAt'] == null
        ? null
        : posDateTime(document['updatedAt']),
  );

  PosDocument toDocument() => {
    '_id': id,
    'name': name,
    'logo': logo,
    'phone': phone,
    'address': address,
    'marquee': marquee,
    'updatedAt': _iso(updatedAt ?? DateTime.now().toUtc()),
  };
}
