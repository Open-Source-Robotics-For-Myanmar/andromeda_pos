import 'dart:io';

import '../data/database_factory_io.dart';
import '../data/file_json_storage.dart';
import '../data/pos_repository.dart';

Future<JsonStorage?> keyboardStorage() async {
  if (Platform.environment['FLUTTER_TEST'] == 'true') return null;
  return FileJsonStorage(
    File('${await posDataDirectory()}/keyboard_prefs.json'),
  );
}
