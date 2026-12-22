import 'dart:typed_data';

import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/data/printer_service.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:andromeda_pos/widgets/printer_card.dart';
import 'package:andromeda_pos/widgets/receipt_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Future<void> finishPrinting(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    if (find.text('Submitting…').evaluate().isEmpty &&
        find.byType(LinearProgressIndicator).evaluate().isEmpty) {
      break;
    }
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'printer card saves URL and tests current settings without saving them',
    (tester) async {
      final storage = MemoryJsonStorage();
      final sent = <Uri>[];
      final service = PrinterService(Future.value(storage), (
        uri,
        pdf,
        title,
      ) async {
        expect(title, 'POS Print Test');
        expect(pdf.take(4), [37, 80, 68, 70]);
        sent.add(uri);
        return 42;
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: Scaffold(
            body: SingleChildScrollView(child: PrinterCard(service: service)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const Key('printer-url'));
      expect(
        tester.widget<TextFormField>(field).controller?.text,
        defaultPrinterUrl,
      );
      await tester.enterText(field, 'http://localhost:631');
      await tester.tap(find.byKey(const Key('save-printer')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a full CUPS printer queue URL.'), findsOneWidget);
      await tester.enterText(field, 'ipp://localhost:631/printers/XP80');
      await tester.tap(find.byKey(const Key('save-printer')));
      await tester.pumpAndSettle();
      expect((await service.load()).url, 'ipp://localhost:631/printers/XP80');
      await tester.enterText(field, 'ipp://localhost:631/printers/Other');
      await tester.tap(find.byKey(const Key('print-test')));
      await tester.pump();
      await finishPrinting(tester);
      expect(sent.single.path, '/printers/Other');
      expect((await service.load()).url, 'ipp://localhost:631/printers/XP80');
      expect(find.text('Test submitted to CUPS · Job 42'), findsOneWidget);
    },
  );

  testWidgets(
    'voucher print and reprint reuse saved sale and report failure without changing it',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = PosService(
        await createMemoryRepository(),
        userId: 'owner',
        userName: 'Owner',
      );
      final tea = await service.saveProduct(
        name: 'ကော်ဖီ',
        actualPrice: 3,
        salePrice: 5,
        unit: 'cup',
        initialStock: 10,
      );
      final sale = await service.checkout(
        lines: [CartLine(productId: tea.id, quantity: 2)],
        paymentType: 'Cash',
      );
      final items = await service.saleItems(sale.id);
      final setting = await service.setting();
      var prints = 0;
      var fail = false;
      final printer = PrinterService(Future.value(MemoryJsonStorage()), (
        uri,
        Uint8List pdf,
        title,
      ) async {
        expect(title, sale.voucherNumber);
        prints++;
        if (fail) throw StateError('Printer is offline');
        return 42;
      });
      await printer.save(
        const PrinterConfig(url: 'ipp://localhost:631/printers/XP80'),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showReceiptDialog(
                  context,
                  sale: sale,
                  items: items,
                  setting: setting,
                  printer: printer,
                ),
                child: const Text('Open voucher'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open voucher'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('print-receipt')));
      await tester.pump();
      await finishPrinting(tester);
      expect(
        find.text('Voucher submitted to CUPS · Job 42'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .join(' | '),
      );
      await tester.tap(find.byKey(const Key('print-receipt')));
      await tester.pump();
      await finishPrinting(tester);
      expect(prints, 2);
      fail = true;
      await tester.tap(find.byKey(const Key('print-receipt')));
      await tester.pump();
      await finishPrinting(tester);
      expect(find.textContaining('Printer is offline'), findsOneWidget);
      expect(await service.sales(), hasLength(1));
      expect((await service.products()).single.totalStock, 8);
      expect(tester.takeException(), isNull);
    },
  );
}
