import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'file_json_storage.dart';
import 'json_pos_repository.dart';

Future<JsonPosRepository> openDefaultPosRepository() async {
  final file = await _defaultDatabaseFile();
  return JsonPosRepository.open(FileJsonStorage(file));
}

Future<File> _defaultDatabaseFile() async {
  const override = String.fromEnvironment('POS_DATA_DIR');
  if (override.isNotEmpty) {
    return File('$override/pos_data.json');
  }

  if (Platform.isAndroid) {
    final supportDirectory = await getApplicationSupportDirectory();
    return File('${supportDirectory.path}/andromeda_pos/pos_data.json');
  }

  if (Platform.isLinux) {
    final environment = Platform.environment;
    final dataHome = environment['XDG_DATA_HOME'];
    final home = environment['HOME'];
    final base = dataHome != null && dataHome.isNotEmpty
        ? dataHome
        : '${home ?? Directory.current.path}/.local/share';
    return File('$base/andromeda_pos/pos_data.json');
  }

  throw UnsupportedError(
    'Set --dart-define=POS_DATA_DIR=<writable-directory> on this platform.',
  );
}
