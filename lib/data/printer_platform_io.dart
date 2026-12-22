import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'database_factory_io.dart';
import 'file_json_storage.dart';
import 'pos_repository.dart';

Future<JsonStorage> printerStorage() async =>
    FileJsonStorage(File('${await posDataDirectory()}/printer_settings.json'));

Future<int?> submitPrint(Uri printer, Uint8List pdf, String title) async {
  final secure = ['https', 'ipps'].contains(printer.scheme);
  final endpoint = printer.replace(
    scheme: secure ? 'https' : 'http',
    port: printer.hasPort ? printer.port : 631,
  );
  final printerUri = printer.replace(
    scheme: secure ? 'ipps' : 'ipp',
    port: printer.hasPort ? printer.port : 631,
  );
  final request = BytesBuilder()..add([1, 1, 0, 2, 0, 0, 0, 1, 1]);
  void attribute(int tag, String name, String value) {
    final n = utf8.encode(name), v = utf8.encode(value);
    request.add([
      tag,
      n.length >> 8,
      n.length & 255,
      ...n,
      v.length >> 8,
      v.length & 255,
      ...v,
    ]);
  }

  attribute(0x47, 'attributes-charset', 'utf-8');
  attribute(0x48, 'attributes-natural-language', 'en');
  attribute(0x45, 'printer-uri', printerUri.toString());
  attribute(0x42, 'requesting-user-name', 'andromeda-pos');
  attribute(0x42, 'job-name', title);
  attribute(0x49, 'document-format', 'application/pdf');
  request
    ..add([3])
    ..add(pdf);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    return await (() async {
      final call = await client.postUrl(endpoint);
      call.followRedirects = false;
      call.headers.contentType = ContentType('application', 'ipp');
      final body = request.takeBytes();
      call.contentLength = body.length;
      call.add(body);
      final response = await call.close();
      if (response.statusCode != 200) {
        await response.drain<void>();
        throw HttpException(
          'CUPS returned HTTP ${response.statusCode}. Check the printer URL and server permissions.',
        );
      }
      final bytes = BytesBuilder();
      await for (final chunk in response) {
        bytes.add(chunk);
        if (bytes.length > 1024 * 1024) {
          throw const FormatException('CUPS response is too large.');
        }
      }
      return parsePrintResponse(bytes.takeBytes());
    })().timeout(const Duration(seconds: 25));
  } on TimeoutException {
    throw const HttpException(
      'CUPS did not confirm the job. Check the queue before printing again.',
    );
  } finally {
    client.close(force: true);
  }
}

int? parsePrintResponse(Uint8List bytes) {
  if (bytes.length < 9 || bytes[0] != 1 && bytes[0] != 2) {
    throw const FormatException('Invalid CUPS response.');
  }
  final data = ByteData.sublistView(bytes);
  final status = data.getUint16(2);
  if (data.getUint32(4) != 1) {
    throw const FormatException('CUPS request ID does not match.');
  }
  var offset = 8;
  int? job;
  String message = '';
  while (offset < bytes.length) {
    final tag = bytes[offset++];
    if (tag == 3) {
      if (status > 0xff) {
        throw HttpException(
          'CUPS rejected the job (0x${status.toRadixString(16)}). $message',
        );
      }
      return job;
    }
    if (tag < 0x10) continue;
    int length() {
      if (offset + 2 > bytes.length) {
        throw const FormatException('Truncated CUPS response.');
      }
      final n = data.getUint16(offset);
      offset += 2;
      return n;
    }

    final n = length();
    if (offset + n > bytes.length) {
      throw const FormatException('Truncated CUPS attribute.');
    }
    final name = utf8.decode(
      bytes.sublist(offset, offset + n),
      allowMalformed: true,
    );
    offset += n;
    final v = length();
    if (offset + v > bytes.length) {
      throw const FormatException('Truncated CUPS value.');
    }
    if (name == 'job-id' && tag == 0x21 && v == 4) job = data.getInt32(offset);
    if (name == 'status-message') {
      message = utf8.decode(
        bytes.sublist(offset, offset + v),
        allowMalformed: true,
      );
    }
    offset += v;
  }
  throw const FormatException('Incomplete CUPS response.');
}
