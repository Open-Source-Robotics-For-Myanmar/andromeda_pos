import 'dart:io';

import 'backup_service.dart';
import 'database_factory_io.dart';
import 'file_json_storage.dart';
import 'json_pos_repository.dart';

Future<BackupService?> openBackups(JsonPosRepository repository) async {
  if (!Platform.isLinux) return null;
  return BackupService(
    repository,
    LocalBackupFiles(),
    FileJsonStorage(File('${await posDataDirectory()}/backup_schedule.json')),
  );
}

class LocalBackupFiles implements BackupFiles {
  LocalBackupFiles({String directory = backupDirectory})
    : _dir = Directory(directory);
  final Directory _dir;

  Future<void> _prepare() async {
    await _dir.create();
    if (await FileSystemEntity.type(_dir.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FileSystemException('Invalid backup folder');
    }
  }

  @override
  Future<List<String>> list() async {
    await _prepare();
    final names = <String>[];
    await for (final file in _dir.list(followLinks: false)) {
      if (file is File && file.path.toLowerCase().endsWith('.json')) {
        names.add(file.uri.pathSegments.last);
      }
    }
    return names..sort((a, b) => b.compareTo(a));
  }

  @override
  Future<String> read(String name) async {
    await _prepare();
    if (name.contains('/') || !name.toLowerCase().endsWith('.json')) {
      throw const FormatException('Choose a JSON file from the backup folder.');
    }
    final file = File('${_dir.path}/$name');
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FileSystemException('Backup file is missing or invalid');
    }
    return file.readAsString();
  }

  @override
  Future<String> write(String json, DateTime timestamp) async {
    await _prepare();
    final stamp = timestamp
        .toLocal()
        .toIso8601String()
        .replaceAll('T', '_')
        .replaceAll(':', '-');
    final name =
        'pos_$stamp-${newDocumentId().split('-').last.substring(0, 8)}.json';
    final path = '${_dir.path}/$name';
    final temporary = await File('$path.tmp').create(exclusive: true);
    try {
      // Protect account data even when /tmp has a permissive umask.
      final permissions = await Process.run('chmod', ['600', temporary.path]);
      if (permissions.exitCode != 0) {
        throw const FileSystemException('Cannot protect the backup file');
      }
      await temporary.writeAsString(json, flush: true);
      await temporary.rename(path);
      return name;
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }
}
