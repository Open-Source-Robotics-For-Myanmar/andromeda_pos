import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<File?> _prefsFile() async {
  if (Platform.environment['FLUTTER_TEST'] == 'true') return null;
  const override = String.fromEnvironment('POS_DATA_DIR');
  if (override.isNotEmpty) {
    return File('$override/keyboard_prefs.json');
  }
  if (Platform.isLinux) {
    final environment = Platform.environment;
    final dataHome = environment['XDG_DATA_HOME'];
    final home = environment['HOME'];
    final base = dataHome != null && dataHome.isNotEmpty
        ? dataHome
        : '${home ?? Directory.current.path}/.local/share';
    return File('$base/andromeda_pos/keyboard_prefs.json');
  }
  try {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/andromeda_pos/keyboard_prefs.json');
  } catch (_) {
    return null;
  }
}

Future<({String? language, double? dx, double? dy})> loadKeyboardPrefs() async {
  try {
    final file = await _prefsFile();
    if (file == null || !await file.exists()) {
      return (language: null, dx: null, dy: null);
    }
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map<String, Object?>) {
      return (language: null, dx: null, dy: null);
    }
    final language = decoded['language'];
    final dx = decoded['dx'];
    final dy = decoded['dy'];
    return (
      language: language is String ? language : null,
      dx: dx is num ? dx.toDouble() : null,
      dy: dy is num ? dy.toDouble() : null,
    );
  } catch (_) {
    return (language: null, dx: null, dy: null);
  }
}

Future<void> saveKeyboardPrefs({
  String? language,
  double? dx,
  double? dy,
}) async {
  try {
    final file = await _prefsFile();
    if (file == null) return;
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode(<String, Object?>{'language': ?language, 'dx': dx, 'dy': dy}),
    );
  } catch (_) {
    // Keyboard persistence is best-effort; the keyboard still works.
  }
}
