import 'package:shared_preferences/shared_preferences.dart';

import 'pos_repository.dart';

class PreferencesJsonStorage implements JsonStorage {
  PreferencesJsonStorage(this._preferences);

  static const _databaseKey = 'andromeda_pos.json_database';

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(_databaseKey);

  @override
  Future<void> write(String json) async {
    await _preferences.setString(_databaseKey, json);
  }
}
