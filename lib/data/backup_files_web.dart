import 'dart:js_interop';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart' as web;

import 'backup_service.dart';
import 'json_pos_repository.dart';
import 'preferences_json_storage.dart';

Future<BackupService> openBackups(JsonPosRepository repository) async {
  final preferences = SharedPreferencesAsync();
  final files = _BrowserBackups(preferences);
  return BackupService(
    repository,
    files,
    PreferencesJsonStorage(preferences, key: 'andromeda_pos.backup_schedule'),
    location: 'Browser storage',
    download: files.download,
  );
}

class _BrowserBackups implements BackupFiles {
  _BrowserBackups(this.preferences);
  final SharedPreferencesAsync preferences;
  static const _prefix = 'andromeda_pos.backup.';

  @override
  Future<List<String>> list() async {
    final keys = await preferences.getKeys();
    return keys
        .where((key) => key.startsWith(_prefix))
        .map((key) => key.substring(_prefix.length))
        .toList()
      ..sort((a, b) => b.compareTo(a));
  }

  @override
  Future<String> read(String name) async =>
      await preferences.getString('$_prefix$name') ??
      (throw StateError('Backup is no longer available.'));

  @override
  Future<String> write(String json, DateTime timestamp) async {
    final stamp = timestamp.toUtc().toIso8601String().replaceAll(':', '-');
    final name = 'pos_${stamp}_${newDocumentId()}.json';
    final previous = await list();
    await preferences.setString('$_prefix$name', json);
    // Only remove old copies after the new snapshot has been saved.
    for (final old in previous.skip(6)) {
      await preferences.remove('$_prefix$old');
    }
    return name;
  }

  Future<void> download(String name) async {
    final json = await read(name);
    final blob = web.Blob(
      [json.toJS].toJS,
      web.BlobPropertyBag(type: 'application/json'),
    );
    final url = web.URL.createObjectURL(blob);
    try {
      web.HTMLAnchorElement()
        ..href = url
        ..download = name
        ..click();
    } finally {
      web.URL.revokeObjectURL(url);
    }
  }
}
