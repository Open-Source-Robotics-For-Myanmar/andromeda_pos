import 'package:material_ui/material_ui.dart';

import '../auth/local_auth_service.dart';
import '../data/pos_service.dart';
import '../models/pos_models.dart';
import '../navigation.dart';
import '../utils/formatters.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    required this.service,
    required this.user,
    required this.revision,
    required this.onNavigate,
    super.key,
  });

  final PosService service;
  final LocalUser user;
  final int revision;
  final void Function(PosSection, {StockFilter filter}) onNavigate;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardData {
  const _DashboardData({
    required this.products,
    required this.sales,
    required this.suppliers,
    required this.expenses,
    required this.setting,
  });

  final List<Product> products;
  final List<Sale> sales;
  final List<ProductSupplier> suppliers;
  final List<Expense> expenses;
  final AppSetting setting;
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<_DashboardData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) {
      _future = _load();
    }
  }

  Future<_DashboardData> _load() async {
    final products = await widget.service.products();
    final sales = await widget.service.sales();
    final suppliers = await widget.service.suppliers();
    final expenses = await widget.service.expenses();
    final setting = await widget.service.setting();
    return _DashboardData(
      products: products,
      sales: sales,
      suppliers: suppliers,
      expenses: expenses,
      setting: setting,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final compact = useCompactLayout(context);
    return FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final data = snapshot.data!;
        final todaySales = data.sales
            .where((sale) => isSameDay(sale.createdAt, now))
            .toList();
        final todayTotal = todaySales.fold<double>(
          0,
          (sum, sale) => sum + sale.netTotal,
        );
        final lowStock = data.products.where((p) => p.isLowStock).length;
        final outOfStock = data.products.where((p) => p.isOutOfStock).length;
        final monthExpenses = data.expenses
            .where((expense) => isSameMonth(expense.createdAt, now))
            .fold<double>(0, (sum, expense) => sum + expense.amount);
        final recentSales = data.sales.take(5).toList();
        final alertProducts =
            data.products.where((p) => p.totalStock <= 10).toList()
              ..sort((a, b) => a.totalStock.compareTo(b.totalStock));
        final textScale = MediaQuery.textScalerOf(context)
            .scale(1)
            .clamp(1.0, 1.8);

        return RecordsPanel(
          maxWidth: 1240,
          header: [
            PageHeading(
              title: 'Good day, ${widget.user.name}',
              subtitle:
                  '${data.setting.name} · ${formatDate(now)} · '
                  'Local-first POS is running offline.',
              actions: [
                FilledButton.icon(
                  onPressed: () => widget.onNavigate(PosSection.cashier),
                  icon: const Icon(Icons.point_of_sale_rounded),
                  label: const Text('Open Point of Sale'),
                ),
              ],
            ),
            SizedBox(height: compact ? 12 : 22),
          ],
          body: ListView(
            children: [
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 6,
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: compact ? 260 : 280,
                  mainAxisExtent: (compact ? 112 : 128) * textScale,
                  crossAxisSpacing: compact ? 10 : 14,
                  mainAxisSpacing: compact ? 10 : 14,
                ),
                itemBuilder: (context, index) {
                  final scheme = Theme.of(context).colorScheme;
                  return switch (index) {
                    0 => MetricCard(
                      onTap: () => widget.onNavigate(PosSection.sales),
                      label: "Today's sales",
                      value: formatCurrency(todayTotal),
                      helper: '${todaySales.length} vouchers today',
                      icon: Icons.trending_up_rounded,
                    ),
                    1 => MetricCard(
                      onTap: () => widget.onNavigate(PosSection.products),
                      label: 'Products',
                      value: '${data.products.length}',
                      helper: 'Active catalogue items',
                      icon: Icons.inventory_2_outlined,
                      color: scheme.tertiary,
                    ),
                    2 => MetricCard(
                      onTap: () => widget.onNavigate(
                        PosSection.products,
                        filter: StockFilter.low,
                      ),
                      label: 'Low stock',
                      value: '$lowStock',
                      helper: '10 or fewer units left',
                      icon: Icons.warning_amber_rounded,
                      color: Colors.orange.shade700,
                    ),
                    3 => MetricCard(
                      onTap: () => widget.onNavigate(
                        PosSection.products,
                        filter: StockFilter.out,
                      ),
                      label: 'Out of stock',
                      value: '$outOfStock',
                      helper: 'Restock needed',
                      icon: Icons.error_outline_rounded,
                      color: scheme.error,
                    ),
                    4 => MetricCard(
                      onTap: () => widget.onNavigate(PosSection.suppliers),
                      label: 'Suppliers',
                      value: '${data.suppliers.length}',
                      helper: 'Available vendors',
                      icon: Icons.local_shipping_outlined,
                      color: Colors.blue.shade700,
                    ),
                    _ => MetricCard(
                      onTap: () => widget.onNavigate(PosSection.expenses),
                      label: 'Expenses this month',
                      value: formatCurrency(monthExpenses),
                      helper: '${data.expenses.length} total records',
                      icon: Icons.payments_outlined,
                      color: Colors.purple.shade600,
                    ),
                  };
                },
              ),
              SizedBox(height: compact ? 14 : 22),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide =
                      windowSizeClassForWidth(constraints.maxWidth) ==
                      WindowSizeClass.expanded;
                  final recent = _RecentSalesCard(
                    sales: recentSales,
                    onViewAll: () => widget.onNavigate(PosSection.sales),
                  );
                  final alerts = _StockAlertCard(
                    products: alertProducts,
                    onViewProducts: () =>
                        widget.onNavigate(PosSection.products),
                  );
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: recent),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: alerts),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      recent,
                      SizedBox(height: compact ? 12 : 16),
                      alerts,
                    ],
                  );
                },
              ),
              SizedBox(height: compact ? 12 : 16),
              Card(
                elevation: 0,
                child: Padding(
                  padding: EdgeInsets.all(compact ? 14 : 18),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => widget.onNavigate(PosSection.products),
                        icon: const Icon(Icons.inventory_2_outlined),
                        label: const Text('Manage products'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => widget.onNavigate(PosSection.sales),
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: const Text('View sales'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => widget.onNavigate(PosSection.expenses),
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Record expense'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => widget.onNavigate(PosSection.settings),
                        icon: const Icon(Icons.settings_outlined),
                        label: Text(
                          widget.user.isAdmin
                              ? 'Store settings'
                              : 'My settings',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RecentSalesCard extends StatelessWidget {
  const _RecentSalesCard({required this.sales, required this.onViewAll});

  final List<Sale> sales;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: adaptiveCardPadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent sales',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(onPressed: onViewAll, child: const Text('View all')),
              ],
            ),
            SizedBox(height: useCompactLayout(context) ? 4 : 8),
            if (sales.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(
                  vertical: useCompactLayout(context) ? 14 : 28,
                ),
                child: const EmptyHint(
                  icon: Icons.receipt_long_outlined,
                  title: 'No sales yet',
                  message: 'Open Point of Sale to record the first voucher.',
                ),
              )
            else
              ...sales.map(
                (sale) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Icon(
                      sale.paymentType == 'Cash'
                          ? Icons.payments_outlined
                          : Icons.account_balance_wallet_outlined,
                      size: 20,
                    ),
                  ),
                  title: Text(sale.voucherNumber),
                  subtitle: Text(
                    '${sale.cashierName.isEmpty ? 'Cashier' : sale.cashierName}'
                    ' · ${sale.paymentType} · '
                    '${formatShortDateTime(sale.createdAt)}',
                  ),
                  trailing: Text(
                    formatCurrency(sale.netTotal),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StockAlertCard extends StatelessWidget {
  const _StockAlertCard({required this.products, required this.onViewProducts});

  final List<Product> products;
  final VoidCallback onViewProducts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      child: Padding(
        padding: adaptiveCardPadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Stock alerts',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: onViewProducts,
                  child: const Text('Products'),
                ),
              ],
            ),
            SizedBox(height: useCompactLayout(context) ? 4 : 8),
            if (products.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(
                  vertical: useCompactLayout(context) ? 14 : 28,
                ),
                child: const EmptyHint(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'Stock levels look healthy',
                  message: 'No products are low or out of stock.',
                ),
              )
            else
              ...products
                  .take(6)
                  .map(
                    (product) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(product.name),
                      subtitle: Text(
                        product.totalStock == 0
                            ? 'Out of stock'
                            : 'Low stock · ${product.totalStock} ${product.unit}',
                      ),
                      trailing: InfoPill(
                        label: '${product.totalStock} ${product.unit}',
                        color: product.isOutOfStock
                            ? scheme.error
                            : Colors.orange.shade700,
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
