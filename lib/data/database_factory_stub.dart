import 'json_pos_repository.dart';

Future<JsonPosRepository> openDefaultPosRepository() {
  throw UnsupportedError('No local JSON storage adapter for this platform.');
}
