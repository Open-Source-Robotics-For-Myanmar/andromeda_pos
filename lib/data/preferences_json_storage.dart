import 'package:shared_preferences/shared_preferences.dart';

import 'pos_repository.dart';

class PreferencesJsonStorage implements JsonStorage {
  PreferencesJsonStorage(
    this._preferences, {
    this.key = 'andromeda_pos.json_database',
  });

  final String key;

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(key);

  @override
  Future<void> write(String json) async {
    await _preferences.setString(key, json);
  }
}
