import 'package:material_ui/material_ui.dart';

import 'store_logo.dart';
import '../data/printer_service.dart';
import 'common_widgets.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';
import '../utils/layout.dart';

Future<void> showReceiptDialog(
  BuildContext context, {
  required Sale sale,
  required List<SaleItem> items,
  required AppSetting setting,
  PrinterService? printer,
}) => showDialog<void>(
  context: context,
  builder: (context) => _ReceiptDialog(
    sale: sale,
    items: items,
    setting: setting,
    printer: printer,
  ),
);

class _ReceiptDialog extends StatefulWidget {
  const _ReceiptDialog({
    required this.sale,
    required this.items,
    required this.setting,
    this.printer,
  });

  final Sale sale;
  final List<SaleItem> items;
  final AppSetting setting;

  final PrinterService? printer;
  @override
  State<_ReceiptDialog> createState() => _ReceiptDialogState();
}

class _ReceiptDialogState extends State<_ReceiptDialog> {
  bool _printing = false;
  String? _error;
  String? _result;
  Sale get sale => widget.sale;
  List<SaleItem> get items => widget.items;
  AppSetting get setting => widget.setting;
  Future<void> _print() async {
    if (_printing) return;
    setState(() {
      _printing = true;
      _error = null;
      _result = null;
    });
    try {
      final job = await (widget.printer ?? receiptPrinter).printReceipt(
        sale,
        items,
        setting,
      );
      if (mounted) {
        setState(
          () => _result = job == null
              ? 'Voucher submitted to CUPS.'
              : 'Voucher submitted to CUPS · Job $job',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'Could not print voucher. Check Settings → Printer settings.\n$error',
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = useCompactLayout(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: compact ? MediaQuery.sizeOf(context).height - 20 : 720,
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 16 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  StoreLogo(width: compact ? 46 : 58),
                  SizedBox(width: compact ? 8 : 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(setting.name, style: theme.textTheme.titleLarge),
                        if (setting.address.isNotEmpty)
                          Text(
                            setting.address,
                            style: theme.textTheme.bodySmall,
                          ),
                        if (setting.phone.isNotEmpty)
                          Text(setting.phone, style: theme.textTheme.bodySmall),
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
              Divider(height: compact ? 14 : 24),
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
              SizedBox(height: compact ? 8 : 12),
              const Divider(),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final item in items)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: compact ? 4 : 7,
                          ),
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
              if (_error != null) ErrorNotice(message: _error!),
              if (_result != null) Text(_result!),
              SizedBox(height: compact ? 8 : 12),
              OutlinedButton.icon(
                key: const Key('print-receipt'),
                onPressed: _printing ? null : _print,
                icon: const Icon(Icons.print_outlined),
                label: Text(_printing ? 'Submitting…' : 'Print voucher'),
              ),
              SizedBox(height: compact ? 4 : 8),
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
        ? Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700)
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
