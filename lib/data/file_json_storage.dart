import 'dart:io';

import 'pos_repository.dart';

class FileJsonStorage implements JsonStorage {
  FileJsonStorage(this.file);

  final File file;

  @override
  Future<String?> read() async {
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String json) async {
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(json, flush: true);
    await temporary.rename(file.path);
  }
}
