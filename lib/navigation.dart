import 'package:material_ui/material_ui.dart';

enum StockFilter { all, low, out }

enum PosSection {
  dashboard,
  cashier,
  products,
  gallery,
  categories,
  brands,
  suppliers,
  sales,
  expenses,
  users,
  settings,
}

extension PosSectionDetails on PosSection {
  String get label => switch (this) {
    PosSection.dashboard => 'Dashboard',
    PosSection.cashier => 'Point of Sale',
    PosSection.products => 'Products',
    PosSection.gallery => 'Gallery',
    PosSection.categories => 'Categories',
    PosSection.brands => 'Brands',
    PosSection.suppliers => 'Suppliers',
    PosSection.sales => 'Sales & Vouchers',
    PosSection.expenses => 'Expenses',
    PosSection.users => 'Users',
    PosSection.settings => 'Settings',
  };

  IconData get icon => switch (this) {
    PosSection.dashboard => Icons.space_dashboard_outlined,
    PosSection.cashier => Icons.point_of_sale_rounded,
    PosSection.products => Icons.inventory_2_outlined,
    PosSection.gallery => Icons.photo_library_outlined,
    PosSection.categories => Icons.category_outlined,
    PosSection.brands => Icons.sell_outlined,
    PosSection.suppliers => Icons.local_shipping_outlined,
    PosSection.sales => Icons.receipt_long_outlined,
    PosSection.expenses => Icons.payments_outlined,
    PosSection.users => Icons.group_outlined,
    PosSection.settings => Icons.settings_outlined,
  };

  IconData get selectedIcon => switch (this) {
    PosSection.dashboard => Icons.space_dashboard_rounded,
    PosSection.cashier => Icons.point_of_sale_rounded,
    PosSection.products => Icons.inventory_2_rounded,
    PosSection.gallery => Icons.photo_library_rounded,
    PosSection.categories => Icons.category_rounded,
    PosSection.brands => Icons.sell_rounded,
    PosSection.suppliers => Icons.local_shipping_rounded,
    PosSection.sales => Icons.receipt_long_rounded,
    PosSection.expenses => Icons.payments_rounded,
    PosSection.users => Icons.group_rounded,
    PosSection.settings => Icons.settings_rounded,
  };

  bool get adminOnly => this == PosSection.users;
}
