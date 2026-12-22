import 'dart:typed_data';

import 'pos_repository.dart';

Future<JsonStorage> printerStorage() async => _NoPrinter();

class _NoPrinter implements JsonStorage {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String json) async =>
      throw UnsupportedError('CUPS printing requires Linux.');
}

Future<int?> submitPrint(Uri printer, Uint8List pdf, String title) async =>
    throw UnsupportedError('CUPS printing requires Linux.');
