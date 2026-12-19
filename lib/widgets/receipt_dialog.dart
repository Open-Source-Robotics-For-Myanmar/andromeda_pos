import 'package:material_ui/material_ui.dart';

import '../models/pos_models.dart';
import '../utils/formatters.dart';

Future<void> showReceiptDialog(
  BuildContext context, {
  required Sale sale,
  required List<SaleItem> items,
  required AppSetting setting,
}) => showDialog<void>(
  context: context,
  builder: (context) => _ReceiptDialog(
    sale: sale,
    items: items,
    setting: setting,
  ),
);

class _ReceiptDialog extends StatelessWidget {
  const _ReceiptDialog({
    required this.sale,
    required this.items,
    required this.setting,
  });

  final Sale sale;
  final List<SaleItem> items;
  final AppSetting setting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          setting.name,
                          style: theme.textTheme.titleLarge,
                        ),
                        if (setting.address.isNotEmpty)
                          Text(
                            setting.address,
                            style: theme.textTheme.bodySmall,
                          ),
                        if (setting.phone.isNotEmpty)
                          Text(
                            setting.phone,
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close receipt',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Divider(height: 24),
              Wrap(
                spacing: 20,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    'Voucher: ${sale.voucherNumber}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text('Payment: ${sale.paymentType}'),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Cashier: ${sale.cashierName.isEmpty ? 'Cashier' : sale.cashierName}'
                ' · ${formatDateTime(sale.createdAt)}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              const Divider(),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.productName),
                                    Text(
                                      '${item.quantity} × '
                                      '${formatNumber(item.salePrice)}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(formatNumber(item.cost)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              const SizedBox(height: 8),
              _TotalRow(label: 'Subtotal', value: formatCurrency(sale.total)),
              _TotalRow(label: 'Tax', value: formatCurrency(sale.tax)),
              const SizedBox(height: 4),
              _TotalRow(
                label: 'Total',
                value: formatCurrency(sale.netTotal),
                bold: true,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          )
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
