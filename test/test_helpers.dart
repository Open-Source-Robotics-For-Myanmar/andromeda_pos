import 'package:andromeda_pos/data/json_pos_repository.dart';
import 'package:andromeda_pos/data/pos_repository.dart';

class MemoryJsonStorage implements JsonStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String json) async {
    value = json;
  }
}

Future<JsonPosRepository> createMemoryRepository() async =>
    JsonPosRepository.open(MemoryJsonStorage());
