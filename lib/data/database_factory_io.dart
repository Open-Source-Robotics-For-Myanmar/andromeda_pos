import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'file_json_storage.dart';
import 'json_pos_repository.dart';

Future<JsonPosRepository> openDefaultPosRepository() async {
  final file = File('${await posDataDirectory()}/pos_data.json');
  return JsonPosRepository.open(FileJsonStorage(file));
}

Future<String> posDataDirectory() async {
  const override = String.fromEnvironment('POS_DATA_DIR');
  if (override.isNotEmpty) {
    return override;
  }

  if (Platform.isAndroid) {
    final supportDirectory = await getApplicationSupportDirectory();
    return '${supportDirectory.path}/andromeda_pos';
  }

  if (Platform.isLinux) {
    final environment = Platform.environment;
    final dataHome = environment['XDG_DATA_HOME'];
    final home = environment['HOME'];
    final base = dataHome != null && dataHome.isNotEmpty
        ? dataHome
        : '${home ?? Directory.current.path}/.local/share';
    return '$base/andromeda_pos';
  }

  throw UnsupportedError(
    'Set --dart-define=POS_DATA_DIR=<writable-directory> on this platform.',
  );
}
