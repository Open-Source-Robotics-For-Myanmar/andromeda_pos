import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/database_factory.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = await openDefaultPosRepository();
  runApp(AndromedaPosApp(repository: repository));
}
