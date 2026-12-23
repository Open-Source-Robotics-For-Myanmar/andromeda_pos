import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

bool _fontLoaded = false;

enum ReceiptTextAlignment { left, center }

class ReceiptLine {
  const ReceiptLine(
    this.text, {
    this.trailingText,
    this.alignment = ReceiptTextAlignment.left,
    this.divider = false,
  });

  const ReceiptLine.divider()
    : text = '',
      trailingText = null,
      alignment = ReceiptTextAlignment.left,
      divider = true;

  final String text;
  final String? trailingText;
  final ReceiptTextAlignment alignment;
  final bool divider;
}

Future<void> _loadFont() async {
  final loader = FontLoader('ReceiptMyanmar')
    ..addFont(rootBundle.load('assets/fonts/NotoSansMyanmarUI-Regular.otf'));
  final latin = FontLoader('ReceiptLatin')
    ..addFont(rootBundle.load('assets/fonts/RobotoReceipt-Regular.ttf'));
  await Future.wait([loader.load(), latin.load()]);
}

/// Render with Flutter's text shaping so Myanmar does not depend on CUPS fonts.
Future<Uint8List> receiptPdf(List<String> lines, {required int paperMm}) async {
  return receiptLayoutPdf(
    lines.map((line) => ReceiptLine(line)).toList(growable: false),
    paperMm: paperMm,
  );
}

/// Render against the printable width advertised by the XPrinter PPD:
/// 80mm rolls use 72mm pages, and 58mm rolls use 48mm pages.
Future<Uint8List> receiptLayoutPdf(
  List<ReceiptLine> lines, {
  required int paperMm,
}) async {
  if (paperMm != 58 && paperMm != 80) {
    throw ArgumentError.value(paperMm, 'paperMm', 'Must be 58 or 80.');
  }
  if (!_fontLoaded) {
    await _loadFont();
    _fontLoaded = true;
  }
  final printableWidthMm = paperMm == 80 ? 72 : 48;
  final width = printableWidthMm * 72 / 25.4;
  final margin = (paperMm == 58 ? 5 : 4) * 72 / 25.4;
  final contentWidth = width - margin * 2;
  const maxHeight = 600.0;
  const scale = 3.0;
  final pages =
      <({Uint8List pixels, int width, int height, double pointsHeight})>[];
  var recorder = ui.PictureRecorder();
  var canvas = Canvas(recorder)..scale(scale);
  var y = margin;
  Future<void> finish() async {
    final h = (y + margin).clamp(80.0, maxHeight);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (width * scale).ceil(),
      (h * scale).ceil(),
    );
    try {
      final rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final stride = (image.width + 7) ~/ 8;
      final bits = Uint8List(stride * image.height)
        ..fillRange(0, stride * image.height, 255);
      for (var row = 0; row < image.height; row++) {
        for (var col = 0; col < image.width; col++) {
          final offset = (row * image.width + col) * 4;
          // Transparent canvas is white paper.
          final alpha = rgba.getUint8(offset + 3);
          final grey =
              (rgba.getUint8(offset) +
                  rgba.getUint8(offset + 1) +
                  rgba.getUint8(offset + 2)) ~/
              3;
          if (alpha > 0 && 255 - alpha + (grey * alpha ~/ 255) < 160) {
            bits[row * stride + col ~/ 8] &= ~(128 >> (col % 8));
          }
        }
      }
      pages.add((
        pixels: bits,
        width: image.width,
        height: image.height,
        pointsHeight: h,
      ));
    } finally {
      image.dispose();
      picture.dispose();
    }
    recorder = ui.PictureRecorder();
    canvas = Canvas(recorder)..scale(scale);
    y = margin;
  }

  const textStyle = TextStyle(
    fontFamily: 'ReceiptLatin',
    fontFamilyFallback: ['ReceiptMyanmar'],
    fontSize: 9,
    color: Color(0xff000000),
    height: 1.45,
  );

  TextPainter painter(String text, double maxWidth, TextAlign align) =>
      TextPainter(
        text: TextSpan(text: text, style: textStyle),
        textDirection: TextDirection.ltr,
        textAlign: align,
      )..layout(maxWidth: maxWidth);

  for (final line in lines) {
    if (line.divider) {
      if (y + 8 > maxHeight - margin) await finish();
      canvas.drawLine(
        Offset(margin, y + 3),
        Offset(width - margin, y + 3),
        Paint()
          ..color = const Color(0xff000000)
          ..strokeWidth = 0.5,
      );
      y += 8;
      continue;
    }

    final leftWidth = line.trailingText == null
        ? contentWidth
        : contentWidth * 0.58;
    final left = painter(
      line.text,
      leftWidth,
      line.alignment == ReceiptTextAlignment.center
          ? TextAlign.center
          : TextAlign.left,
    );
    final right = line.trailingText == null
        ? null
        : painter(
            line.trailingText!,
            contentWidth - leftWidth,
            TextAlign.right,
          );
    double painterHeight(TextPainter textPainter) => textPainter
        .computeLineMetrics()
        .fold<double>(0, (total, metric) => total + metric.height);
    final leftHeight = painterHeight(left);
    final rightHeight = right == null ? 0.0 : painterHeight(right);
    final height = leftHeight > rightHeight ? leftHeight : rightHeight;
    if (y + height > maxHeight - margin) await finish();

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(margin, y, contentWidth, height));
    left.paint(canvas, Offset(margin, y));
    right?.paint(canvas, Offset(margin + leftWidth, y));
    canvas.restore();
    left.dispose();
    right?.dispose();
    y += height + 4;
  }
  await finish();
  recorder.endRecording().dispose();
  final objects = <Uint8List>[];
  Uint8List ascii(String value) => Uint8List.fromList(asciiEncode(value));
  objects.add(ascii('<< /Type /Catalog /Pages 2 0 R >>'));
  objects.add(
    ascii(
      '<< /Type /Pages /Count ${pages.length} /Kids [${List.generate(pages.length, (i) => '${3 + i * 3} 0 R').join(' ')}] >>',
    ),
  );
  for (var i = 0; i < pages.length; i++) {
    final page = pages[i];
    final id = 3 + i * 3;
    objects.add(
      ascii(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $width ${page.pointsHeight}] /Resources << /XObject << /Im ${id + 1} 0 R >> >> /Contents ${id + 2} 0 R >>',
      ),
    );
    objects.add(
      (BytesBuilder()
            ..add(
              ascii(
                '<< /Type /XObject /Subtype /Image /Width ${page.width} /Height ${page.height} /ColorSpace /DeviceGray /BitsPerComponent 1 /Length ${page.pixels.length} >>\nstream\n',
              ),
            )
            ..add(page.pixels)
            ..add(ascii('\nendstream')))
          .takeBytes(),
    );
    final commands = ascii('q $width 0 0 ${page.pointsHeight} 0 0 cm /Im Do Q');
    objects.add(
      (BytesBuilder()
            ..add(ascii('<< /Length ${commands.length} >>\nstream\n'))
            ..add(commands)
            ..add(ascii('\nendstream')))
          .takeBytes(),
    );
  }
  final result = BytesBuilder()..add(ascii('%PDF-1.4\n'));
  final offsets = <int>[0];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(result.length);
    result
      ..add(ascii('${i + 1} 0 obj\n'))
      ..add(objects[i])
      ..add(ascii('\nendobj\n'));
  }
  final xref = result.length;
  result.add(ascii('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n'));
  for (final offset in offsets.skip(1)) {
    result.add(ascii('${offset.toString().padLeft(10, '0')} 00000 n \n'));
  }
  result.add(
    ascii(
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
    ),
  );
  return result.takeBytes();
}

List<int> asciiEncode(String value) => ascii.encode(value);
