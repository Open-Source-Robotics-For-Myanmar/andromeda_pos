import 'package:shared_preferences/shared_preferences.dart';

import 'json_pos_repository.dart';
import 'preferences_json_storage.dart';

Future<JsonPosRepository> openDefaultPosRepository() =>
    JsonPosRepository.open(PreferencesJsonStorage(SharedPreferencesAsync()));
