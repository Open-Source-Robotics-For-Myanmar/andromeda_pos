import 'package:material_ui/material_ui.dart';

import '../data/pos_service.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';
import '../widgets/common_widgets.dart';
import '../widgets/receipt_dialog.dart';

enum SalesPeriod { day, month, year }

extension on SalesPeriod {
  String get label => switch (this) {
    SalesPeriod.day => 'Daily',
    SalesPeriod.month => 'Monthly',
    SalesPeriod.year => 'Yearly',
  };
}

class SalesPage extends StatefulWidget {
  const SalesPage({required this.service, super.key});

  final PosService service;

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesData {
  const _SalesData({
    required this.sales,
    required this.itemsBySale,
    required this.setting,
  });

  final List<Sale> sales;
  final Map<String, List<SaleItem>> itemsBySale;
  final AppSetting setting;
}

class _SalesPageState extends State<SalesPage> {
  Future<_SalesData>? _future;
  SalesPeriod _period = SalesPeriod.day;
  DateTime _anchor = DateTime.now();

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_SalesData> _load() async {
    final sales = await widget.service.sales();
    final items = await widget.service.allSaleItems();
    final setting = await widget.service.setting();
    final itemsBySale = <String, List<SaleItem>>{};
    for (final item in items) {
      itemsBySale.putIfAbsent(item.saleId, () => <SaleItem>[]).add(item);
    }
    return _SalesData(
      sales: sales,
      itemsBySale: itemsBySale,
      setting: setting,
    );
  }

  void _reload() {
    setState(() => _future = _load());
  }

  bool _inPeriod(DateTime date) => switch (_period) {
    SalesPeriod.day => isSameDay(date, _anchor),
    SalesPeriod.month => isSameMonth(date, _anchor),
    SalesPeriod.year => isSameYear(date, _anchor),
  };

  void _step(int direction) {
    setState(() {
      _anchor = switch (_period) {
        SalesPeriod.day => _anchor.add(Duration(days: direction)),
        SalesPeriod.month => DateTime(_anchor.year, _anchor.month + direction, 1),
        SalesPeriod.year => DateTime(_anchor.year + direction, 1, 1),
      };
    });
  }

  String _rangeLabel() => switch (_period) {
    SalesPeriod.day => formatDate(_anchor),
    SalesPeriod.month => formatMonthYear(_anchor),
    SalesPeriod.year => '${_anchor.year}',
  };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_SalesData>(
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
        final filtered = data.sales
            .where((sale) => _inPeriod(sale.createdAt))
            .toList();
        final totalSales = filtered.fold<double>(
          0,
          (sum, sale) => sum + sale.netTotal,
        );
        final totalProfit = filtered.fold<double>(
          0,
          (sum, sale) => sum + sale.profit,
        );
        final totalTax = filtered.fold<double>(
          0,
          (sum, sale) => sum + sale.tax,
        );
        final itemsSold = filtered.fold<int>(
          0,
          (sum, sale) =>
              sum +
              (data.itemsBySale[sale.id] ?? const <SaleItem>[]).fold<int>(
                0,
                (itemSum, item) => itemSum + item.quantity,
              ),
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PageHeading(
                    title: 'Sales & Vouchers',
                    subtitle:
                        'Review vouchers and totals for the selected period.',
                    actions: [
                      OutlinedButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Refresh'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<SalesPeriod>(
                        segments: [
                          for (final period in SalesPeriod.values)
                            ButtonSegment(
                              value: period,
                              label: Text(period.label),
                            ),
                        ],
                        selected: {_period},
                        onSelectionChanged: (selection) => setState(() {
                          _period = selection.first;
                        }),
                        showSelectedIcon: false,
                      ),
                      Card(
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Previous period',
                                onPressed: () => _step(-1),
                                icon: const Icon(Icons.chevron_left_rounded),
                              ),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 110,
                                ),
                                child: Text(
                                  _rangeLabel(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Next period',
                                onPressed: () => _step(1),
                                icon: const Icon(Icons.chevron_right_rounded),
                              ),
                            ],
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _anchor = DateTime.now()),
                        child: const Text('Today'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 4,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 280,
                          mainAxisExtent: 112,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                    itemBuilder: (context, index) {
                      final scheme = Theme.of(context).colorScheme;
                      return switch (index) {
                        0 => MetricCard(
                          label: 'Net sales · ${_rangeLabel()}',
                          value: formatCurrency(totalSales),
                          helper: '${filtered.length} vouchers',
                          icon: Icons.trending_up_rounded,
                        ),
                        1 => MetricCard(
                          label: 'Gross profit',
                          value: formatCurrency(totalProfit),
                          helper: 'Sale price minus cost',
                          icon: Icons.savings_outlined,
                          color: scheme.tertiary,
                        ),
                        2 => MetricCard(
                          label: 'Tax collected',
                          value: formatCurrency(totalTax),
                          helper: 'Recorded on vouchers',
                          icon: Icons.account_balance_outlined,
                          color: Colors.blue.shade700,
                        ),
                        _ => MetricCard(
                          label: 'Items sold',
                          value: formatNumber(itemsSold),
                          helper: 'Units across all vouchers',
                          icon: Icons.shopping_bag_outlined,
                          color: Colors.orange.shade800,
                        ),
                      };
                    },
                  ),
                  const SizedBox(height: 18),
                  Card(
                    elevation: 0,
                    clipBehavior: Clip.antiAlias,
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 36),
                            child: EmptyHint(
                              icon: Icons.receipt_long_outlined,
                              title: 'No sales in this period',
                              message:
                                  'Complete a checkout or pick another date range.',
                            ),
                          )
                        : Column(
                            children: [
                              for (var index = 0; index < filtered.length; index++)
                                _SaleRow(
                                  sale: filtered[index],
                                  items:
                                      data.itemsBySale[filtered[index].id] ??
                                      const <SaleItem>[],
                                  onTap: () => showReceiptDialog(
                                    context,
                                    sale: filtered[index],
                                    items:
                                        data.itemsBySale[filtered[index].id] ??
                                        const <SaleItem>[],
                                    setting: data.setting,
                                  ),
                                  showDivider: index < filtered.length - 1,
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({
    required this.sale,
    required this.items,
    required this.onTap,
    required this.showDivider,
  });

  final Sale sale;
  final List<SaleItem> items;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final units = items.fold<int>(0, (sum, item) => sum + item.quantity);
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: scheme.primaryContainer,
            child: Icon(
              sale.paymentType == 'Cash'
                  ? Icons.payments_outlined
                  : Icons.credit_card_rounded,
              size: 20,
              color: scheme.primary,
            ),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  sale.voucherNumber,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              InfoPill(label: sale.paymentType),
            ],
          ),
          subtitle: Text(
            '${formatShortDateTime(sale.createdAt)} · '
            '${sale.cashierName.isEmpty ? 'Cashier' : sale.cashierName} · '
            '$units item${units == 1 ? '' : 's'}',
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCurrency(sale.netTotal),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Profit ${formatNumber(sale.profit)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}
