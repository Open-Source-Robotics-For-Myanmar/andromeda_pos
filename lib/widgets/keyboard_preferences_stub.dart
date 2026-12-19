import 'package:shared_preferences/shared_preferences.dart';

import '../data/pos_repository.dart';

Future<JsonStorage> keyboardStorage() async => _BrowserKeyboardStorage();

class _BrowserKeyboardStorage implements JsonStorage {
  static const _key = 'andromeda_pos.keyboard_prefs';
  final _preferences = SharedPreferencesAsync();

  @override
  Future<String?> read() => _preferences.getString(_key);

  @override
  Future<void> write(String json) => _preferences.setString(_key, json);
}
