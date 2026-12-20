import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/backup_files_stub.dart'
    if (dart.library.io) 'data/backup_files_io.dart'
    if (dart.library.js_interop) 'data/backup_files_web.dart';
import 'data/database_factory.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = await openDefaultPosRepository();
  final backups = await openBackups(repository);
  runApp(AndromedaPosApp(repository: repository, backups: backups));
}
