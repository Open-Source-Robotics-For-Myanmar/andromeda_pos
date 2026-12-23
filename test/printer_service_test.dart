import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:andromeda_pos/data/printer_platform_io.dart';
import 'package:andromeda_pos/data/printer_service.dart';
import 'package:andromeda_pos/data/receipt_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

Uint8List response({int status = 0}) => Uint8List.fromList([
  1,
  1,
  status >> 8,
  status & 255,
  0,
  0,
  0,
  1,
  2,
  0x21,
  0,
  6,
  ...utf8.encode('job-id'),
  0,
  4,
  0,
  0,
  0,
  42,
  3,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  test('CUPS URL validation and printer settings survive reload', () async {
    final storage = MemoryJsonStorage();
    Future<int?> sender(Uri uri, Uint8List bytes, String title) async => 42;
    final service = PrinterService(Future.value(storage), sender);
    final defaults = await service.load();
    expect(defaults.url, defaultPrinterUrl);
    expect(defaults.printerUri.toString(), defaultPrinterUrl);
    for (final url in [
      '',
      'http://localhost:631',
      'file:///tmp/print',
      'http://user:pw@host/printers/queue',
      'http://host/printers/a?x=1',
    ]) {
      expect(() => PrinterConfig(url: url).printerUri, throwsFormatException);
    }
    for (final protocol in ['ipp', 'ipps', 'http', 'https']) {
      expect(
        PrinterConfig(url: '$protocol://localhost:631/printers/XP80')
            .printerUri
            .host,
        'localhost',
      );
    }
    await service.save(
      const PrinterConfig(
        url: 'ipp://localhost:631/printers/XP80',
        paperMm: 58,
      ),
    );
    final restored = await PrinterService(Future.value(storage), sender).load();
    expect(restored.paperMm, 58);
    expect(restored.url, 'ipp://localhost:631/printers/XP80');
  });

  test(
    'Myanmar PDF wraps and paginates at the selected receipt width',
    () async {
      final pdf = await receiptPdf([
        'မြန်မာစာ စမ်းသပ်ပုံနှိပ်ခြင်း',
        for (var i = 0; i < 90; i++)
          'ကုန်ပစ္စည်းအမည် $i · 12 × 1,000 = 12,000 Ks',
      ], paperMm: 58);
      final raw = latin1.decode(pdf);
      expect(raw, startsWith('%PDF-1.4'));
      expect(RegExp(r'/Type /Page ').allMatches(raw).length, greaterThan(1));
      expect(raw, contains('/MediaBox [0 0 136.062'));
      expect(raw, endsWith('%%EOF\n'));
      await File('/tmp/pos-print-preview.pdf').writeAsBytes(pdf);
    },
  );

  test('80mm XPrinter receipt matches the driver printable width', () async {
    final pdf = await receiptPdf([
      'Andromeda POS',
      'Long Island',
      '1 × 6,000',
      '6,000 Ks',
      'TOTAL',
      '53,000 Ks',
    ], paperMm: 80);
    final raw = latin1.decode(pdf);
    expect(raw, contains('/MediaBox [0 0 204.094'));
    expect(raw, contains('/Width 613 /Height'));
  });

  test(
    'IPP Print-Job submits a PDF and checks HTTP and IPP acceptance',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final bodies = <List<int>>[];
      var code = 200;
      var ippStatus = 0;
      server.listen((request) async {
        expect(request.uri.path, '/printers/XP80');
        expect(request.headers.contentType?.mimeType, 'application/ipp');
        bodies.add(await request.fold<List<int>>([], (a, b) => a..addAll(b)));
        request.response.statusCode = code;
        request.response.add(response(status: ippStatus));
        await request.response.close();
      });
      final uri = Uri.parse('ipp://127.0.0.1:${server.port}/printers/XP80');
      final pdf = Uint8List.fromList(ascii.encode('%PDF-1.4\ntest'));
      expect(await submitPrint(uri, pdf, 'Voucher 123'), 42);
      expect(bodies.single.sublist(0, 9), [1, 1, 0, 2, 0, 0, 0, 1, 1]);
      expect(bodies.single.sublist(bodies.single.length - pdf.length), pdf);
      expect(
        utf8.decode(bodies.single, allowMalformed: true),
        contains('application/pdf'),
      );
      ippStatus = 0x0406;
      await expectLater(
        submitPrint(uri, pdf, 'Voucher 123'),
        throwsA(isA<HttpException>()),
      );
      code = 403;
      await expectLater(
        submitPrint(uri, pdf, 'Voucher 123'),
        throwsA(isA<HttpException>()),
      );
      expect(bodies, hasLength(3));
      expect(() => parsePrintResponse(Uint8List(2)), throwsFormatException);
    },
  );
}
