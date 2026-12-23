import 'dart:convert';
import 'dart:typed_data';

import '../models/pos_models.dart';
import '../utils/formatters.dart';
import 'pos_repository.dart';
import 'receipt_pdf.dart';
import 'printer_platform_stub.dart'
    if (dart.library.io) 'printer_platform_io.dart'
    as platform;

const defaultPrinterUrl = 'ipp://127.0.0.1:631/printers/XPrinter80';

final receiptPrinter = PrinterService(
  platform.printerStorage(),
  platform.submitPrint,
);

typedef PrintSender = Future<int?> Function(
  Uri printer,
  Uint8List pdf,
  String title,
);

class PrinterConfig {
  const PrinterConfig({this.url = defaultPrinterUrl, this.paperMm = 80});
  final String url;
  final int paperMm;

  Uri get printerUri {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !['ipp', 'ipps', 'http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !RegExp(r'^/(printers|classes)/[^/]+/?$').hasMatch(uri.path)) {
      throw const FormatException(
        'Enter a CUPS printer URL, for example $defaultPrinterUrl.',
      );
    }
    if (paperMm != 58 && paperMm != 80) {
      throw const FormatException('Choose 58mm or 80mm paper.');
    }
    return uri;
  }
}

class PrinterService {
  PrinterService(this._storage, this._send);
  final Future<JsonStorage> _storage;
  final PrintSender _send;
  bool _printing = false;

  Future<PrinterConfig> load() async {
    final raw = await (await _storage).read();
    if (raw == null) return const PrinterConfig();
    final config = jsonDecode(raw) as Map<String, dynamic>;
    return PrinterConfig(
      url: config['url'] as String? ?? '',
      paperMm: config['paperMm'] as int? ?? 80,
    );
  }

  Future<void> save(PrinterConfig config) async {
    config.printerUri;
    await (await _storage).write(
      jsonEncode({'url': config.url.trim(), 'paperMm': config.paperMm}),
    );
  }

  Future<int?> printTest(
    PrinterConfig config,
  ) => _print(config, 'POS Print Test', [
    const ReceiptLine('Andromeda POS', alignment: ReceiptTextAlignment.center),
    const ReceiptLine('Printer test', alignment: ReceiptTextAlignment.center),
    ReceiptLine(formatDateTime(DateTime.now())),
    const ReceiptLine('မြန်မာစာ စမ်းသပ်ပုံနှိပ်ခြင်း'),
    const ReceiptLine('ကုန်ပစ္စည်း × 2', trailingText: '1,000 Ks'),
    ReceiptLine('Paper width', trailingText: '${config.paperMm} mm'),
    const ReceiptLine('0123456789'),
    const ReceiptLine('Thank you', alignment: ReceiptTextAlignment.center),
  ]);

  Future<int?> printReceipt(
    Sale sale,
    List<SaleItem> items,
    AppSetting setting,
  ) async => _print(await load(), sale.voucherNumber, [
    ReceiptLine(setting.name, alignment: ReceiptTextAlignment.center),
    if (setting.address.isNotEmpty)
      ReceiptLine(setting.address, alignment: ReceiptTextAlignment.center),
    if (setting.phone.isNotEmpty)
      ReceiptLine(setting.phone, alignment: ReceiptTextAlignment.center),
    const ReceiptLine.divider(),
    ReceiptLine('Voucher', trailingText: sale.voucherNumber),
    ReceiptLine('Date', trailingText: formatDateTime(sale.createdAt)),
    ReceiptLine('Cashier', trailingText: sale.cashierName),
    ReceiptLine('Payment', trailingText: sale.paymentType),
    const ReceiptLine.divider(),
    for (final item in items) ...[
      ReceiptLine(item.productName),
      ReceiptLine(
        '${item.quantity} × ${formatNumber(item.salePrice)}',
        trailingText: formatCurrency(item.cost),
      ),
    ],
    const ReceiptLine.divider(),
    ReceiptLine('Subtotal', trailingText: formatCurrency(sale.total)),
    ReceiptLine('Tax', trailingText: formatCurrency(sale.tax)),
    ReceiptLine('TOTAL', trailingText: formatCurrency(sale.netTotal)),
    const ReceiptLine('Thank you', alignment: ReceiptTextAlignment.center),
  ]);

  Future<int?> _print(
    PrinterConfig config,
    String title,
    List<ReceiptLine> lines,
  ) async {
    if (_printing) throw StateError('A print request is already in progress.');
    final uri = config.printerUri;
    _printing = true;
    try {
      final pdf = await receiptLayoutPdf(lines, paperMm: config.paperMm);
      return await _send(uri, pdf, title);
    } finally {
      _printing = false;
    }
  }
}
